<template>
  <div class="overview">
    <div class="row g-4 mb-4">
      <div class="col-12 col-sm-6 col-lg-3">
        <div class="card text-center">
          <div class="card-body">
            <h5 class="card-title text-muted">Classes</h5>
            <h2 class="card-text">{{ stats.classCount }}</h2>
          </div>
        </div>
      </div>
      <div class="col-12 col-sm-6 col-lg-3">
        <div class="card text-center">
          <div class="card-body">
            <h5 class="card-title text-muted">Students</h5>
            <h2 class="card-text">{{ stats.studentCount }}</h2>
          </div>
        </div>
      </div>
      <div class="col-12 col-sm-6 col-lg-3">
        <div class="card text-center">
          <div class="card-body">
            <h5 class="card-title text-muted">Members</h5>
            <h2 class="card-text">{{ stats.memberCount }}</h2>
          </div>
        </div>
      </div>
      <div class="col-12 col-sm-6 col-lg-3">
        <div class="card text-center">
          <div class="card-body">
            <h5 class="card-title text-muted">Announcements</h5>
            <h2 class="card-text">{{ stats.postCount }}</h2>
          </div>
        </div>
      </div>
    </div>

    <div class="row">
      <div class="col-12 col-lg-6 mb-4">
        <div class="card">
          <div class="card-body">
            <h5 class="card-title">Quick Actions</h5>
            <div v-if="hasNoRole" class="alert alert-info mb-0">
              <i class="bi bi-info-circle me-2"></i>
              You currently have no assigned role. Contact an administrator to get access to more features.
            </div>
            <div v-else class="d-grid gap-2">
              <router-link
                v-if="canCreateClass"
                :to="`/organization/${orgStore.currentOrg.value?.id}/dashboard/classes`"
                class="btn btn-primary"
              >
                <i class="bi bi-plus-circle me-2"></i>
                Manage Classes
              </router-link>
              <router-link
                :to="`/organization/${orgStore.currentOrg.value?.id}/dashboard/announcements`"
                class="btn btn-outline-primary"
              >
                <i class="bi bi-megaphone me-2"></i>
                View Announcements
              </router-link>
              <router-link
                :to="`/organization/${orgStore.currentOrg.value?.id}/dashboard/members`"
                class="btn btn-outline-secondary"
              >
                <i class="bi bi-people me-2"></i>
                View Members
              </router-link>
            </div>
          </div>
        </div>
      </div>

      <div class="col-12 col-lg-6 mb-4">
        <div class="card">
          <div class="card-body">
            <h5 class="card-title">Recent Activity</h5>
            <div v-if="recentPosts.length === 0" class="text-muted">
              No recent announcements
            </div>
            <ul v-else class="list-group list-group-flush">
              <li
                v-for="post in recentPosts"
                :key="post.id"
                class="list-group-item px-0"
              >
                <small class="text-muted">{{ formatDate(post.created_at) }}</small>
                <p class="mb-0">{{ truncate(post.content, 100) }}</p>
              </li>
            </ul>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch } from 'vue'
import { supabase } from '../../lib/supabase'
import { useOrganization } from '../../composables/useOrganization'

const orgStore = useOrganization()     //note


const canCreateClass = computed(() => {
  const value = orgStore.canCreateClass.value
  console.log('🔍 Overview - canCreateClass:', {
    value,
    roleLevel: orgStore.roleLevel.value,
    currentRole: orgStore.currentRole.value,
    currentMember: orgStore.currentMember.value
  })
  return value
})

// Check if user has "No Role" (level = 0)
const hasNoRole = computed(() => {
  const roleLevel = orgStore.roleLevel.value || 0
  return roleLevel === 0
})

const stats = ref({
  classCount: 0,
  studentCount: 0,
  memberCount: 0,
  postCount: 0
})

const recentPosts = ref([])

async function fetchStats() {
  if (!orgStore.currentOrg.value) {
    console.log('⏳ Overview - Waiting for org to load...')
    return
  }

  const orgId = orgStore.currentOrg.value.id
  console.log('📊 Overview - Fetching stats for org:', orgId)

  const { data: classData } = await supabase
    .from('classes')
    .select('id')
    .eq('org_id', orgId)

  const classIds = classData?.map(c => c.id) || []

  const [classes, students, members, posts] = await Promise.all([
    supabase.from('classes').select('id', { count: 'exact', head: true }).eq('org_id', orgId),
    classIds.length > 0
      ? supabase.from('students').select('id', { count: 'exact', head: true }).in('class_id', classIds)
      : Promise.resolve({ count: 0 }),
    supabase.from('members').select('id', { count: 'exact', head: true }).eq('org_id', orgId),
    supabase.from('posts').select('id', { count: 'exact', head: true }).eq('org_id', orgId)
  ])

  stats.value = {
    classCount: classes.count || 0,
    studentCount: students.count || 0,
    memberCount: members.count || 0,
    postCount: posts.count || 0
  }
  
  console.log('✅ Overview - Stats loaded:', stats.value)
}

async function fetchRecentPosts() {
  if (!orgStore.currentOrg.value) {
    console.log('⏳ Overview - Waiting for org to load for posts...')
    return
  }

  const { data } = await supabase
    .from('posts')
    .select('*')
    .eq('org_id', orgStore.currentOrg.value.id)
    .order('created_at', { ascending: false })
    .limit(5)

  recentPosts.value = data || []
  console.log('✅ Overview - Posts loaded:', recentPosts.value.length)
}

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })
}

function truncate(text, length) {
  if (text.length <= length) return text
  return text.substring(0, length) + '...'
}

// Watch for org changes (important for refresh)
watch(() => orgStore.currentOrg.value, (newOrg) => {
  console.log('👀 Overview - Org changed:', newOrg?.id)
  if (newOrg) {
    fetchStats()
    fetchRecentPosts()
  }
}, { immediate: true })

onMounted(() => {
  console.log('🎬 Overview - Mounted, current org:', orgStore.currentOrg.value?.id)
  // If org already loaded, fetch immediately
  if (orgStore.currentOrg.value) {
    fetchStats()
    fetchRecentPosts()
  }
})
</script>

<style scoped>
.card {
  height: 100%;
}

.card-text {
  font-size: 2rem;
  font-weight: bold;
  color: #4E1F00;
}

.overview .card-title {
  color: var(--text-primary);
  font-weight: 600;
}
</style>
