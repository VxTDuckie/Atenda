<template>
  <div class="announcements">
    <div class="card mb-4">
      <div class="card-body">
        <div class="d-flex justify-content-between align-items-center">
          <div class="flex-grow-1 me-3">
            <input
              type="text"
              v-model="searchQuery"
              class="form-control"
              placeholder="Search announcements..."
            >
          </div>
          <button 
            v-if="canCreatePost"
            @click="showCreateModal = true" 
            class="btn btn-primary"
          >
            Create Post
          </button>
        </div>
      </div>
    </div>

    <div v-if="loading" class="text-center py-5">
      <div class="spinner-border"></div>
    </div>

    <div v-else-if="filteredPosts.length === 0" class="alert alert-info">
      No announcements found. Create your first post to get started!
    </div>

    <div v-else>
      <div
        v-for="post in paginatedPosts"
        :key="post.id"
        class="card mb-3"
      >
        <div class="card-body">
          <div class="d-flex justify-content-between align-items-start mb-2">
            <div>
              <span v-if="post.post_type === 'Poll'" class="badge bg-primary me-2">Poll</span>
              <span v-else class="badge bg-info me-2">Announcement</span>
              <small class="text-muted">
                {{ formatDate(post.created_at) }}
              </small>
            </div>
            <button
              v-if="isAuthor(post) && canCreatePost"
              @click="deletePost(post)"
              class="btn btn-sm btn-outline-danger"
            >
              Delete
            </button>
          </div>

          <p class="card-text">{{ post.content }}</p>

          <div v-if="post.post_type === 'Poll' && post.poll_options" class="poll-options mb-3">
            <div
              v-for="option in post.poll_options"
              :key="option.id"
              class="form-check mb-2"
            >
              <input
                type="radio"
                :name="`poll-${post.id}`"
                :id="`option-${option.id}`"
                :checked="hasVoted(post.id, option.id)"
                @change="voteOnPoll(post.id, option.id)"
                class="form-check-input"
              >
              <label :for="`option-${option.id}`" class="form-check-label">
                {{ option.option_text }}
                <span class="badge bg-secondary ms-2">
                  {{ getVoteCount(option.id) }} votes
                </span>
                <div class="progress mt-1" style="height: 5px">
                  <div
                    class="progress-bar"
                    :style="{ width: getVotePercentage(post.id, option.id) + '%' }"
                  ></div>
                </div>
              </label>
            </div>
          </div>

          <div class="d-flex align-items-center">
            <button
              @click="toggleLike(post)"
              class="btn btn-sm"
              :class="hasLiked(post.id) ? 'btn-primary' : 'btn-outline-primary'"
            >
              👍 {{ getLikeCount(post.id) }} Likes
            </button>
          </div>
        </div>
      </div>

      <nav v-if="totalPages > 1">
        <ul class="pagination justify-content-center">
          <li v-for="page in totalPages" :key="page" class="page-item" :class="{ active: currentPage === page }">
            <a class="page-link" @click.prevent="currentPage = page">{{ page }}</a>
          </li>
        </ul>
      </nav>
    </div>

    <div
      class="modal fade"
      :class="{ show: showCreateModal }"
      :style="{ display: showCreateModal ? 'block' : 'none' }"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">Create Post</h5>
            <button type="button" class="btn-close" @click="closeModal"></button>
          </div>
          <form @submit.prevent="handleSubmit">
            <div class="modal-body">
              <div class="mb-3">
                <label class="form-label">Post Type</label>
                <select v-model="form.post_type" class="form-select">
                  <option value="Announcement">Announcement</option>
                  <option value="Poll">Poll</option>
                </select>
              </div>

              <div class="mb-3">
                <label for="content" class="form-label">Content</label>
                <textarea
                  id="content"
                  v-model="form.content"
                  class="form-control"
                  rows="4"
                  required
                ></textarea>
              </div>

              <div v-if="form.post_type === 'Poll'" class="mb-3">
                <label class="form-label">Poll Options</label>
                <div
                  v-for="(_option, index) in form.poll_options"
                  :key="index"
                  class="input-group mb-2"
                >
                  <input
                    type="text"
                    v-model="form.poll_options[index]"
                    class="form-control"
                    :placeholder="`Option ${index + 1}`"
                    required
                  >
                  <button
                    v-if="form.poll_options.length > 2"
                    type="button"
                    class="btn btn-outline-danger"
                    @click="removePollOption(index)"
                  >
                    Remove
                  </button>
                </div>
                <button
                  type="button"
                  class="btn btn-sm btn-outline-primary"
                  @click="addPollOption"
                >
                  Add Option
                </button>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" @click="closeModal">Cancel</button>
              <button type="submit" class="btn btn-primary" :disabled="submitting">
                {{ submitting ? 'Creating...' : 'Create Post' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>
    <div v-if="showCreateModal" class="modal-backdrop fade show" @click="closeModal"></div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch } from 'vue'
import { supabase } from '../../lib/supabase'
import { useOrganization } from '../../composables/useOrganization'

const orgStore = useOrganization()

const posts = ref([])
const likes = ref([])
const votes = ref([])
const loading = ref(false)
const searchQuery = ref('')
const currentPage = ref(1)
const postsPerPage = 10

const showCreateModal = ref(false)
const submitting = ref(false)

// Permission check: Only Admin/Owner can create posts (level >= 1000)
const canCreatePost = computed(() => {
  const roleLevel = orgStore.currentMember.value?.role?.level || 0
  return roleLevel >= 1000
})

const form = ref({
  content: '',
  post_type: 'Announcement',
  poll_options: ['', '']
})

const filteredPosts = computed(() => {
  return posts.value.filter(p =>
    p.content.toLowerCase().includes(searchQuery.value.toLowerCase())
  )
})

const totalPages = computed(() => {
  return Math.ceil(filteredPosts.value.length / postsPerPage)
})

const paginatedPosts = computed(() => {
  const start = (currentPage.value - 1) * postsPerPage
  return filteredPosts.value.slice(start, start + postsPerPage)
})

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })
}

function isAuthor(post) {
  return post.author_member_id === orgStore.currentMember.value?.id
}

function getLikeCount(postId) {
  return likes.value.filter(l => l.post_id === postId).length
}

function hasLiked(postId) {
  return likes.value.some(
    l => l.post_id === postId && l.member_id === orgStore.currentMember.value?.id
  )
}

function getVoteCount(optionId) {
  return votes.value.filter(v => v.poll_option_id === optionId).length
}

function hasVoted(postId, optionId) {
  const post = posts.value.find(p => p.id === postId)
  if (!post?.poll_options) return false

  return votes.value.some(v =>
    post.poll_options.some((o) => o.id === v.poll_option_id) &&
    v.member_id === orgStore.currentMember.value?.id &&
    v.poll_option_id === optionId
  )
}

function getVotePercentage(postId, optionId) {
  const post = posts.value.find(p => p.id === postId)
  if (!post?.poll_options) return 0

  const totalVotes = post.poll_options.reduce(
    (sum, o) => sum + getVoteCount(o.id),
    0
  )

  if (totalVotes === 0) return 0

  return (getVoteCount(optionId) / totalVotes) * 100
}

async function fetchPosts() {
  if (!orgStore.currentOrg.value) return

  loading.value = true

  const { data } = await supabase
    .from('posts')
    .select('*, poll_options(*)')
    .eq('org_id', orgStore.currentOrg.value.id)
    .order('created_at', { ascending: false })

  posts.value = data || []

  await fetchLikes()
  await fetchVotes()

  loading.value = false
}

async function fetchLikes() {
  const { data } = await supabase
    .from('post_likes')
    .select('*')
    .in('post_id', posts.value.map(p => p.id))

  likes.value = data || []
}

async function fetchVotes() {
  const optionIds = posts.value
    .filter(p => p.poll_options)
    .flatMap(p => p.poll_options.map((o) => o.id))

  if (optionIds.length === 0) return

  const { data } = await supabase
    .from('poll_votes')
    .select('*')
    .in('poll_option_id', optionIds)

  votes.value = data || []
}

async function toggleLike(post) {
  if (!orgStore.currentMember.value) return

  const existingLike = likes.value.find(
    l => l.post_id === post.id && l.member_id === orgStore.currentMember.value.id
  )

  if (existingLike) {
    await supabase.from('post_likes').delete().eq('id', existingLike.id)
  } else {
    await supabase.from('post_likes').insert({
      post_id: post.id,
      member_id: orgStore.currentMember.value.id
    })
  }

  await fetchLikes()
}

async function voteOnPoll(postId, optionId) {
  if (!orgStore.currentMember.value) return

  const post = posts.value.find(p => p.id === postId)
  if (!post?.poll_options) return

  const existingVote = votes.value.find(v =>
    post.poll_options.some((o) => o.id === v.poll_option_id) &&
    v.member_id === orgStore.currentMember.value.id
  )

  if (existingVote) {
    await supabase.from('poll_votes').delete().eq('id', existingVote.id)
  }

  await supabase.from('poll_votes').insert({
    poll_option_id: optionId,
    member_id: orgStore.currentMember.value.id
  })

  await fetchVotes()
}

async function handleSubmit() {
  if (!orgStore.currentOrg.value || !orgStore.currentMember.value) return

  submitting.value = true

  const { data: post, error: postError } = await supabase
    .from('posts')
    .insert({
      org_id: orgStore.currentOrg.value.id,
      author_member_id: orgStore.currentMember.value.id,
      content: form.value.content,
      post_type: form.value.post_type
    })
    .select()
    .single()

  if (postError) {
    console.error('Error creating post:', postError)
    alert('Failed to create post')
    submitting.value = false
    return
  }

  if (form.value.post_type === 'Poll' && post) {
    const options = form.value.poll_options
      .filter(o => o.trim())
      .map(o => ({
        post_id: post.id,
        option_text: o
      }))

    await supabase.from('poll_options').insert(options)
  }

  submitting.value = false
  closeModal()
  fetchPosts()
}

async function deletePost(post) {
  if (!confirm('Delete this post?')) return

  const { error } = await supabase.from('posts').delete().eq('id', post.id)

  if (error) {
    console.error('Error deleting post:', error)
    alert('Failed to delete post')
  } else {
    fetchPosts()
  }
}

function addPollOption() {
  form.value.poll_options.push('')
}

function removePollOption(index) {
  form.value.poll_options.splice(index, 1)
}

function closeModal() {
  showCreateModal.value = false
  form.value = {
    content: '',
    post_type: 'Announcement',
    poll_options: ['', '']
  }
}

// Watch for org changes and reload posts
watch(() => orgStore.currentOrg.value, async (newOrg) => {
  if (newOrg?.id) {
    console.log('🔄 Announcements - Org loaded, fetching posts')
    await fetchPosts()
  }
}, { immediate: true })

onMounted(() => {
  console.log('📢 Announcements mounted')
})
</script>

<style scoped>
.modal.show {
  display: block;
}

.poll-options {
  background-color: #f8f9fa;
  padding: 1rem;
  border-radius: 0.375rem;
}
</style>
