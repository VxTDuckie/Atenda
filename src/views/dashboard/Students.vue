<template>
  <div class="students">
    <div class="mb-3">
      <button @click="$router.back()" class="btn btn-sm btn-outline-secondary">
        &larr; Back to Classes
      </button>
    </div>

    <div class="card mb-4">
      <div class="card-body">
        <div class="d-flex justify-content-between align-items-center">
          <div class="flex-grow-1 me-3">
            <h3>{{ className }}</h3>
            <input
              type="text"
              v-model="searchQuery"
              class="form-control mt-2"
              placeholder="Search students..."
            >
          </div>
          <button 
            v-if="canManageStudents"
            @click="showAddModal = true" 
            class="btn btn-primary"
          >
            Add Student
          </button>
        </div>
      </div>
    </div>

    <div v-if="loading" class="text-center py-5">
      <div class="spinner-border"></div>
    </div>

    <div v-else-if="filteredStudents.length === 0" class="alert alert-info">
      No students found. Add your first student to get started!
    </div>

    <div v-else class="table-responsive">
      <table class="table table-hover">
        <thead>
          <tr>
            <th>Name</th>
            <th>Actions</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="student in paginatedStudents" :key="student.id">
            <td>{{ student.full_name }}</td>
            <td>
              <button
                v-if="canManageStudents"
                @click="editStudent(student)"
                class="btn btn-sm btn-outline-primary me-2"
              >
                Edit
              </button>
              <button
                v-if="canManageStudents"
                @click="deleteStudent(student)"
                class="btn btn-sm btn-outline-danger"
              >
                Delete
              </button>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <nav v-if="totalPages > 1" class="mt-4">
      <ul class="pagination">
        <li v-for="page in totalPages" :key="page" class="page-item" :class="{ active: currentPage === page }">
          <a class="page-link" @click.prevent="currentPage = page">{{ page }}</a>
        </li>
      </ul>
    </nav>

    <div
      class="modal fade"
      :class="{ show: showAddModal }"
      :style="{ display: showAddModal ? 'block' : 'none' }"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">{{ editingStudent ? 'Edit Student' : 'Add Student' }}</h5>
            <button type="button" class="btn-close" @click="closeModal"></button>
          </div>
          <form @submit.prevent="handleSubmit">
            <div class="modal-body">
              <div class="mb-3">
                <label for="studentName" class="form-label">Full Name</label>
                <input
                  type="text"
                  id="studentName"
                  v-model="form.full_name"
                  class="form-control"
                  required
                >
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" @click="closeModal">Cancel</button>
              <button type="submit" class="btn btn-primary" :disabled="submitting">
                {{ submitting ? 'Saving...' : 'Save' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>
    <div v-if="showAddModal" class="modal-backdrop fade show" @click="closeModal"></div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRoute } from 'vue-router'
import { supabase } from '../../lib/supabase'
import { useOrganization } from '../../composables/useOrganization'

const route = useRoute()
const classId = route.params.classId // FIX: Changed from route.params.id to route.params.classId
const orgStore = useOrganization()

const students = ref([])
const className = ref('')
const loading = ref(false)
const searchQuery = ref('')
const currentPage = ref(1)
const itemsPerPage = 10

const showAddModal = ref(false)
const editingStudent = ref(null)
const submitting = ref(false)

const form = ref({
  full_name: ''
})

// Permission check: Leader (assigned to this class), Admin, or Owner can manage students
const canManageStudents = computed(() => {
  const roleLevel = orgStore.currentMember.value?.role?.level || 0
  // Admin/Owner (level >= 1000) can always manage
  if (roleLevel >= 1000) return true
  
  // Leader (level >= 500) - need to check if assigned to this class
  // For now, we'll check this via RLS policy when they try to add
  return roleLevel >= 500
})

const filteredStudents = computed(() => {
  return students.value.filter(s =>
    s.full_name.toLowerCase().includes(searchQuery.value.toLowerCase())
  )
})

const totalPages = computed(() => {
  return Math.ceil(filteredStudents.value.length / itemsPerPage)
})

const paginatedStudents = computed(() => {
  const start = (currentPage.value - 1) * itemsPerPage
  return filteredStudents.value.slice(start, start + itemsPerPage)
})

async function fetchClass() {
  const { data } = await supabase
    .from('classes')
    .select('name')
    .eq('id', classId)
    .single()

  if (data) {
    className.value = data.name
  }
}

async function fetchStudents() {
  loading.value = true

  const { data, error } = await supabase
    .from('students')
    .select('*')
    .eq('class_id', classId)
    .order('full_name')

  if (error) {
    console.error('Error fetching students:', error)
  } else {
    students.value = data || []
  }

  loading.value = false
}

function editStudent(student) {
  editingStudent.value = student
  form.value = { full_name: student.full_name }
  showAddModal.value = true
}

async function handleSubmit() {
  submitting.value = true

  if (editingStudent.value) {
    const { error } = await supabase
      .from('students')
      .update({ full_name: form.value.full_name })
      .eq('id', editingStudent.value.id)

    if (error) {
      console.error('Error updating student:', error)
      alert('Failed to update student')
    }
  } else {
    const { error } = await supabase
      .from('students')
      .insert({
        class_id: classId,
        full_name: form.value.full_name
      })

    if (error) {
      console.error('Error adding student:', error)
      alert('Failed to add student')
    }
  }

  submitting.value = false
  closeModal()
  fetchStudents()
}

async function deleteStudent(student) {
  if (!confirm(`Delete ${student.full_name}?`)) return

  const { error } = await supabase
    .from('students')
    .delete()
    .eq('id', student.id)

  if (error) {
    console.error('Error deleting student:', error)
    alert('Failed to delete student')
  } else {
    fetchStudents()
  }
}

function closeModal() {
  showAddModal.value = false
  editingStudent.value = null
  form.value = { full_name: '' }
}

onMounted(() => {
  fetchClass()
  fetchStudents()
})
</script>

<style scoped>
.modal.show {
  display: block;
}
</style>
