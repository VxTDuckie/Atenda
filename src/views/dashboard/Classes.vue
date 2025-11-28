<template>
  <div class="container-fluid px-4">
    <div class="d-flex justify-content-between align-items-center mb-4">
      <div class="flex-grow-1 me-3">
        <input
          type="text"
          v-model="searchQuery"
          class="form-control"
          placeholder="Search classes by name..."
        >
      </div>
      <button
        v-if="canCreateClasses"
        @click="showCreateModal"
        class="btn btn-primary"
      >
        <i class="bi bi-plus-circle me-2"></i>
        Create Class
      </button>
    </div>

    <div v-if="loading" class="text-center py-5">
      <div class="spinner-border text-primary" role="status">
        <span class="visually-hidden">Loading...</span>
      </div>
    </div>

    <div v-else>
      <div v-if="filteredClasses.length === 0" class="alert alert-info">
        <i class="bi bi-info-circle me-2"></i>
        No classes found. {{ canCreateClasses ? 'Create your first class to get started!' : 'No classes are assigned to you yet.' }}
      </div>

      <div v-else class="row g-4">
        <div
          v-for="classItem in paginatedClasses"
          :key="classItem.id"
          class="col-12 col-md-6 col-lg-4"
        >
          <div class="card class-card h-100">
            <div class="card-header">
              <h5 class="mb-0">{{ classItem.name }}</h5>
            </div>
            <div class="card-body">
              <div class="class-info mb-3">
                <p class="text-muted mb-2">
                  <i class="bi bi-calendar-event me-2"></i>
                  <strong>Schedule:</strong>
                </p>
                <p class="ms-4">{{ classItem.schedule_info || 'No schedule set' }}</p>
              </div>

              <div class="class-stats">
                <div class="d-flex align-items-center">
                  <i class="bi bi-people-fill me-2 text-primary"></i>
                  <span class="fw-bold">{{ classItem.student_count || 0 }}</span>
                  <span class="text-muted ms-2">students</span>
                </div>
              </div>
            </div>
            <div class="card-footer bg-transparent">
              <div class="d-flex gap-2 flex-wrap">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/classes/${classItem.id}/students`"
                  class="btn btn-sm btn-primary flex-fill"
                >
                  <i class="bi bi-person-lines-fill me-1"></i>
                  Students
                </router-link>
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/classes/${classItem.id}/attendance`"
                  class="btn btn-sm btn-success flex-fill"
                >
                  <i class="bi bi-check2-square me-1"></i>
                  Attendance
                </router-link>
                <button
                  v-if="canEditClasses"
                  @click="editClass(classItem)"
                  class="btn btn-sm btn-secondary flex-fill"
                >
                  <i class="bi bi-pencil me-1"></i>
                  Edit
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <nav v-if="totalPages > 1" class="mt-4">
        <ul class="pagination justify-content-center">
          <li class="page-item" :class="{ disabled: currentPage === 1 }">
            <a class="page-link" @click.prevent="changePage(currentPage - 1)">Previous</a>
          </li>
          <li
            v-for="page in displayedPages"
            :key="page"
            class="page-item"
            :class="{ active: currentPage === page }"
          >
            <a class="page-link" @click.prevent="changePage(page)">{{ page }}</a>
          </li>
          <li class="page-item" :class="{ disabled: currentPage === totalPages }">
            <a class="page-link" @click.prevent="changePage(currentPage + 1)">Next</a>
          </li>
        </ul>
      </nav>
    </div>

    <div
      class="modal fade"
      id="classModal"
      tabindex="-1"
      aria-labelledby="classModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="classModalLabel">
              <i class="bi bi-book me-2"></i>
              {{ editingClass ? 'Edit Class' : 'Create New Class' }}
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleSubmit">
            <div class="modal-body">
              <div class="mb-3">
                <label for="className" class="form-label">Class Name</label>
                <input
                  type="text"
                  id="className"
                  v-model="form.name"
                  class="form-control"
                  placeholder="e.g., Sunday Morning Service"
                  required
                >
              </div>
              <div class="mb-3">
                <label for="schedule" class="form-label">Schedule / Notes</label>
                <textarea
                  id="schedule"
                  v-model="form.schedule_info"
                  class="form-control"
                  rows="3"
                  placeholder="e.g., Every Sunday 8:00 AM - 10:00 AM"
                ></textarea>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button type="submit" class="btn btn-primary" :disabled="submitting">
                <span v-if="submitting" class="spinner-border spinner-border-sm me-2"></span>
                {{ submitting ? 'Saving...' : (editingClass ? 'Update' : 'Create') }}
              </button>
              <button
                v-if="editingClass"
                type="button"
                class="btn btn-danger"
                @click="handleDelete"
                :disabled="submitting"
              >
                <i class="bi bi-trash me-1"></i>
                Delete
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { supabase } from '../../lib/supabase'
import { useOrganization } from '../../composables/useOrganization'
import { useAuth } from '../../composables/useAuth'

const route = useRoute()
const router = useRouter()
const { user } = useAuth()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentMember = computed(() => orgComposable.currentMember.value)
const currentRole = computed(() => currentMember.value?.role)

// Can CREATE new classes - Admin/Owner only
const canCreateClasses = computed(() => {
  const roleLevel = currentRole.value?.level || 0
  return roleLevel >= 1000 // Only Admin/Owner
})

// Can EDIT assigned classes - Leader+ (level >= 500)
const canEditClasses = computed(() => {
  const roleLevel = currentRole.value?.level || 0
  return roleLevel >= 500 // Leader, Admin, Owner
})

const classes = ref([])
const loading = ref(false)
const searchQuery = ref('')
const currentPage = ref(1)
const itemsPerPage = 6

const editingClass = ref(null)
const submitting = ref(false)

const form = ref({
  name: '',
  schedule_info: ''
})

let modal = null

const filteredClasses = computed(() => {
  return classes.value.filter(c =>
    c.name.toLowerCase().includes(searchQuery.value.toLowerCase())
  )
})

const totalPages = computed(() => {
  return Math.ceil(filteredClasses.value.length / itemsPerPage)
})

const paginatedClasses = computed(() => {
  const start = (currentPage.value - 1) * itemsPerPage
  const end = start + itemsPerPage
  return filteredClasses.value.slice(start, end)
})

const displayedPages = computed(() => {
  const pages = []
  const maxDisplayed = 5
  const total = totalPages.value

  if (total <= maxDisplayed) {
    for (let i = 1; i <= total; i++) {
      pages.push(i)
    }
  } else {
    if (currentPage.value <= 3) {
      for (let i = 1; i <= 4; i++) pages.push(i)
      pages.push(total)
    } else if (currentPage.value >= total - 2) {
      pages.push(1)
      for (let i = total - 3; i <= total; i++) pages.push(i)
    } else {
      pages.push(1)
      pages.push(currentPage.value - 1)
      pages.push(currentPage.value)
      pages.push(currentPage.value + 1)
      pages.push(total)
    }
  }

  return pages
})

function changePage(page) {
  if (page >= 1 && page <= totalPages.value) {
    currentPage.value = page
  }
}

async function fetchClasses() {
  if (!currentOrg.value) return

  loading.value = true

  try {
    // Fetch classes first
    const { data: classesData, error: classesError } = await supabase
      .from('classes')
      .select('*')
      .eq('org_id', currentOrg.value.id)
      .order('created_at', { ascending: false })

    if (classesError) throw classesError

    console.log('📚 Classes fetched:', classesData?.length || 0)

    // Then fetch student counts for each class
    if (classesData && classesData.length > 0) {
      const classIds = classesData.map(c => c.id)
      
      console.log('🔍 Fetching students for class IDs:', classIds)
      
      const { data: studentCounts, error: countError } = await supabase
        .from('students')
        .select('class_id')
        .in('class_id', classIds)

      console.log('👥 Students fetched:', studentCounts?.length || 0, 'Error:', countError)

      if (!countError && studentCounts) {
        // Count students per class
        const countMap = {}
        studentCounts.forEach(s => {
          countMap[s.class_id] = (countMap[s.class_id] || 0) + 1
        })

        console.log('📊 Student count map:', countMap)

        // Add student_count to each class
        classes.value = classesData.map(classItem => ({
          ...classItem,
          student_count: countMap[classItem.id] || 0
        }))
      } else {
        console.warn('⚠️ No students or error:', countError)
        classes.value = classesData.map(c => ({ ...c, student_count: 0 }))
      }
    } else {
      classes.value = []
    }

    console.log('✅ Classes loaded with student counts:', classes.value.map(c => ({
      name: c.name,
      student_count: c.student_count
    })))
  } catch (error) {
    console.error('❌ Error fetching classes:', error)
  } finally {
    loading.value = false
  }
}

function showCreateModal() {
  editingClass.value = null
  form.value = {
    name: '',
    schedule_info: ''
  }
  modal.show()
}

function editClass(classItem) {
  editingClass.value = classItem
  form.value = {
    name: classItem.name,
    schedule_info: classItem.schedule_info || ''
  }
  modal.show()
}

async function handleSubmit() {
  if (!currentOrg.value) return

  submitting.value = true

  try {
    if (editingClass.value) {
      const { error } = await supabase
        .from('classes')
        .update({
          name: form.value.name,
          schedule_info: form.value.schedule_info
        })
        .eq('id', editingClass.value.id)

      if (error) throw error
    } else {
      const { error } = await supabase
        .from('classes')
        .insert({
          org_id: currentOrg.value.id,
          name: form.value.name,
          schedule_info: form.value.schedule_info
        })

      if (error) throw error
    }

    modal.hide()
    await fetchClasses()
  } catch (error) {
    console.error('Error saving class:', error)
    alert('Failed to save class. Please try again.')
  } finally {
    submitting.value = false
  }
}

async function handleDelete() {
  if (!editingClass.value) return

  if (!confirm(`Are you sure you want to delete "${editingClass.value.name}"? This will also delete all students and attendance records for this class.`)) {
    return
  }

  submitting.value = true

  try {
    const { error } = await supabase
      .from('classes')
      .delete()
      .eq('id', editingClass.value.id)

    if (error) throw error

    modal.hide()
    await fetchClasses()
  } catch (error) {
    console.error('Error deleting class:', error)
    alert('Failed to delete class. Please try again.')
  } finally {
    submitting.value = false
  }
}

// Watch for currentOrg changes
watch(() => currentOrg.value, async (newOrg) => {
  if (newOrg) {
    await fetchClasses()
  }
}, { immediate: true })

onMounted(async () => {
  // Ensure organization is loaded
  const orgId = route.params.id
  if (orgId && orgId !== 'undefined' && user.value) {
    if (!currentOrg.value || currentOrg.value.id !== orgId) {
      await orgComposable.setCurrentOrganization(orgId, user.value.id)
    }
  }

  const bootstrap = await import('bootstrap')
  modal = new bootstrap.Modal(document.getElementById('classModal'))

  if (currentOrg.value) {
    await fetchClasses()
  }
})
</script>

<style scoped>
.class-card {
  transition: transform 0.3s ease, box-shadow 0.3s ease;
  border: none;
  border-radius: 12px;
}

.class-card:hover {
  transform: translateY(-6px);
  box-shadow: 0 12px 32px rgba(78, 31, 0, 0.2);
}

.class-card .card-header {
  background: linear-gradient(135deg, var(--accent-primary) 0%, #e5a815 100%);
  color: var(--text-primary);
  font-weight: 700;
  border-radius: 12px 12px 0 0;
  padding: 1rem;
}

.class-info {
  border-left: 3px solid var(--accent-primary);
  padding-left: 0.5rem;
}

.class-stats {
  padding: 0.75rem;
  background-color: var(--bg-primary);
  border-radius: 8px;
}

.btn-sm {
  font-weight: 600;
  padding: 0.5rem 0.75rem;
}

.btn-success {
  background-color: #28a745;
  border-color: #28a745;
  color: white;
}

.btn-success:hover {
  background-color: #218838;
  border-color: #1e7e34;
}

.pagination .page-link {
  color: var(--accent-secondary);
  border-color: var(--accent-primary);
}

.pagination .page-item.active .page-link {
  background-color: var(--accent-primary);
  border-color: var(--accent-primary);
  color: var(--text-primary);
}

.pagination .page-link:hover {
  background-color: var(--bg-primary);
  border-color: var(--accent-secondary);
}
</style>
