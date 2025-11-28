<template>
  <div class="container-fluid px-4">
    <div class="d-flex justify-content-between align-items-center mb-4">
      <div>
        <h2 class="mb-1">Class Access Control</h2>
        <p class="text-muted mb-0">Assign roles to classes - members with those roles can view the class</p>
      </div>
      <button
        @click="showAssignModal"
        class="btn btn-primary"
        :disabled="!canManage"
      >
        <i class="bi bi-key-fill me-2"></i>
        Assign Role to Class
      </button>
    </div>

    <div v-if="loading" class="text-center py-5">
      <div class="spinner-border text-primary" role="status">
        <span class="visually-hidden">Loading...</span>
      </div>
    </div>

    <div v-else>
      <div v-if="errorMessage" class="alert alert-danger alert-dismissible fade show" role="alert">
        {{ errorMessage }}
        <button type="button" class="btn-close" @click="errorMessage = ''" aria-label="Close"></button>
      </div>

      <!-- ✅ Filter by Class -->
      <div class="card shadow-sm mb-4 rounded-3">
        <div class="card-body">
          <div class="row align-items-end">
            <div class="col-md-6">
              <label class="form-label">Filter by Class</label>
              <select v-model="selectedClassId" class="form-select">
                <option value="">All Classes</option>
                <option v-for="cls in classes" :key="cls.id" :value="cls.id">
                  {{ cls.name }}
                </option>
              </select>
            </div>
            <div class="col-md-6">
              <div class="text-muted">
                <small>
                  <i class="bi bi-info-circle me-1"></i>
                  Showing {{ filteredAssignments.length }} assignment(s)
                </small>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- ✅ Assignments Table -->
      <div v-if="filteredAssignments.length === 0" class="alert alert-info">
        <i class="bi bi-info-circle me-2"></i>
        No role assignments found. Assign roles to classes to control access.
      </div>

      <div v-else class="card shadow-sm rounded-3 overflow-hidden">
        <div class="card-body p-0">
          <div class="table-responsive">
            <table class="table table-hover mb-0">
              <thead class="table-light">
                <tr>
                  <th>Class</th>
                  <th>Assigned Role</th>
                  <th>Permission Level</th>
                  <th>Members with this Role</th>
                  <th>Assigned Date</th>
                  <th v-if="canManage">Actions</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="assignment in filteredAssignments" :key="assignment.id">
                  <td>
                    <strong class="text-brown">{{ assignment.class?.name || 'Unknown' }}</strong>
                  </td>
                  <td>
                    <span class="badge" :class="getRoleBadgeClass(assignment.role?.level)">
                      {{ assignment.role?.name || 'No Role' }}
                    </span>
                  </td>
                  <td>
                    <span class="text-muted">Level {{ assignment.role?.level || 0 }}</span>
                  </td>
                  <td>
                    <span class="text-muted">{{ getMemberCountForRole(assignment.role_id) }} member(s)</span>
                  </td>
                  <td>
                    <small class="text-muted">{{ formatDate(assignment.assigned_at) }}</small>
                  </td>
                  <td v-if="canManage">
                    <button
                      @click="confirmRemoveAssignment(assignment)"
                      class="btn btn-danger action-btn-square"
                      data-bs-toggle="tooltip"
                      data-bs-placement="top"
                      title="Remove Assignment"
                    >
                      <i class="bi bi-trash-fill text-white"></i>
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>

    <!-- ✅ Assign Modal -->
    <div
      class="modal fade"
      id="assignModal"
      tabindex="-1"
      aria-labelledby="assignModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="assignModalLabel">
              <i class="bi bi-key-fill me-2"></i>
              Assign Role to Class
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleAssign">
            <div class="modal-body">
              <div v-if="assignError" class="alert alert-danger" role="alert">
                {{ assignError }}
              </div>

              <div class="alert alert-info">
                <i class="bi bi-info-circle me-2"></i>
                <strong>How it works:</strong> All members with the selected role will automatically see and access this class.
              </div>

              <div class="mb-3">
                <label for="assignClass" class="form-label">Select Class</label>
                <select
                  id="assignClass"
                  v-model="assignForm.classId"
                  class="form-select"
                  required
                >
                  <option value="">Choose a class...</option>
                  <option v-for="cls in classes" :key="cls.id" :value="cls.id">
                    {{ cls.name }}
                  </option>
                </select>
              </div>

              <div class="mb-3">
                <label for="assignRole" class="form-label">Select Role to Assign</label>
                <select
                  id="assignRole"
                  v-model="assignForm.roleId"
                  class="form-select"
                  required
                >
                  <option value="">Choose a role...</option>
                  <option v-for="role in availableRoles" :key="role.id" :value="role.id">
                    {{ role.name }} (Level {{ role.level }}) - {{ getMemberCountForRole(role.id) }} member(s)
                  </option>
                </select>
                <div class="form-text">
                  All members with this role will be able to view and manage this class.
                </div>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button type="submit" class="btn btn-primary" :disabled="assigning">
                <span v-if="assigning" class="spinner-border spinner-border-sm me-2"></span>
                {{ assigning ? 'Assigning...' : 'Assign Role' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>

    <!-- ✅ Removed Edit Modal - No need to edit, just remove and reassign -->
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useOrganization } from '../../composables/useOrganization'
import { useAuth } from '../../composables/useAuth'
import { supabase } from '../../lib/supabase'

const route = useRoute()
const orgComposable = useOrganization()
const { user } = useAuth()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentRole = computed(() => orgComposable.currentRole.value)
const canManage = computed(() => currentRole.value?.level >= 500) // Leader+

const assignments = ref([])
const classes = ref([])
const availableRoles = ref([])
const members = ref([])
const loading = ref(true)
const errorMessage = ref('')
const selectedClassId = ref('')

const assignForm = ref({
  classId: '',
  roleId: ''
})
const assigning = ref(false)
const assignError = ref('')

let assignModal = null

const filteredAssignments = computed(() => {
  if (!selectedClassId.value) return assignments.value
  return assignments.value.filter(a => a.class_id === selectedClassId.value)
})

watch(() => currentOrg.value, async (newOrg) => {
  if (newOrg) {
    await loadData()
  }
}, { immediate: true })

onMounted(async () => {
  const orgId = route.params.id
  if (orgId && orgId !== 'undefined' && user.value) {
    if (!currentOrg.value || currentOrg.value.id !== orgId) {
      await orgComposable.setCurrentOrganization(orgId, user.value.id)
    }
  }

  const bootstrap = await import('bootstrap')
  assignModal = new bootstrap.Modal(document.getElementById('assignModal'))

  // Initialize tooltips
  const tooltipTriggerList = [].slice.call(document.querySelectorAll('[data-bs-toggle="tooltip"]'))
  tooltipTriggerList.map(function (tooltipTriggerEl) {
    return new bootstrap.Tooltip(tooltipTriggerEl)
  })

  if (currentOrg.value) {
    await loadData()
  }
})

async function loadData() {
  await Promise.all([
    loadAssignments(),
    loadClasses(),
    loadRoles(),
    loadMembers()
  ])
}

async function loadAssignments() {
  if (!currentOrg.value) return

  loading.value = true
  errorMessage.value = ''

  try {
    console.log('ClassAssignments - Loading assignments for org:', currentOrg.value.id)

    // Step 1: Get class IDs for this org
    const { data: orgClasses, error: classError } = await supabase
      .from('classes')
      .select('id')
      .eq('org_id', currentOrg.value.id)

    if (classError) throw classError

    const classIds = orgClasses?.map(c => c.id) || []

    console.log('ClassAssignments - Class IDs:', classIds)

    // If no classes, return empty
    if (classIds.length === 0) {
      console.warn('ClassAssignments - No classes found in org')
      assignments.value = []
      loading.value = false
      return
    }

    // Step 2: Query assignments for these classes
    const { data, error } = await supabase
      .from('class_assignments')
      .select(`
        *,
        class:classes(id, name),
        role:roles(id, name, level)
      `)
      .in('class_id', classIds)  // Filter by class IDs
      .order('assigned_at', { ascending: false })

    if (error) throw error

    console.log('ClassAssignments - Loaded:', data)
    assignments.value = data || []
  } catch (error) {
    console.error('💥 ClassAssignments - Error:', error)
    errorMessage.value = `Failed to load assignments: ${error.message}`
  } finally {
    loading.value = false
  }
}

async function loadClasses() {
  if (!currentOrg.value) return

  try {
    const { data, error } = await supabase
      .from('classes')
      .select('id, name')
      .eq('org_id', currentOrg.value.id)
      .order('name')

    if (error) throw error
    classes.value = data || []
  } catch (error) {
    console.error('Error loading classes:', error)
  }
}

async function loadMembers() {
  if (!currentOrg.value) return

  try {
    const { data, error } = await supabase
      .from('members')
      .select('id, role_id')
      .eq('org_id', currentOrg.value.id)

    if (error) throw error
    members.value = data || []
  } catch (error) {
    console.error('Error loading members:', error)
  }
}

async function loadRoles() {
  if (!currentOrg.value) return

  try {
    const { data, error } = await supabase
      .from('roles')
      .select('*')
      .eq('org_id', currentOrg.value.id)
      .order('level', { ascending: false })

    if (error) throw error
    availableRoles.value = data || []
  } catch (error) {
    console.error('Error loading roles:', error)
  }
}

// Helper: Count members with specific role
function getMemberCountForRole(roleId) {
  if (!roleId) return 0
  return members.value.filter(m => m.role_id === roleId).length
}

function getRoleBadgeClass(level) {
  if (!level) return 'bg-secondary'
  if (level >= 2000) return 'bg-danger'
  if (level >= 1000) return 'bg-warning'
  if (level >= 500) return 'bg-info'
  return 'bg-success'
}

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric'
  })
}

function showAssignModal() {
  assignForm.value = {
    classId: '',
    roleId: ''
  }
  assignError.value = ''
  assignModal.show()
}

async function handleAssign() {
  assignError.value = ''
  assigning.value = true

  try {
    // Check if role already assigned to this class
    const { data: existing } = await supabase
      .from('class_assignments')
      .select('id')
      .eq('class_id', assignForm.value.classId)
      .eq('role_id', assignForm.value.roleId)
      .maybeSingle()

    if (existing) {
      assignError.value = 'This role is already assigned to this class.'
      return
    }

    const { error } = await supabase
      .from('class_assignments')
      .insert({
        class_id: assignForm.value.classId,
        role_id: assignForm.value.roleId,
        assigned_by: user.value.id
      })

    if (error) throw error

    assignModal.hide()
    await loadAssignments()

    assignForm.value = {
      classId: '',
      roleId: ''
    }
  } catch (error) {
    console.error('Error assigning role:', error)
    assignError.value = error.message || 'Failed to assign role. Please try again.'
  } finally {
    assigning.value = false
  }
}

// Removed showEditAssignmentModal and handleUpdateAssignment - không cần nữa

async function confirmRemoveAssignment(assignment) {
  const roleName = assignment.role?.name || 'this role'
  const className = assignment.class?.name || 'this class'
  
  if (!confirm(`Remove role "${roleName}" from class "${className}"?\n\nMembers with this role will lose access to this class.`)) {
    return
  }

  try {
    const { error } = await supabase
      .from('class_assignments')
      .delete()
      .eq('id', assignment.id)

    if (error) throw error

    await loadAssignments()
  } catch (error) {
    console.error('Error removing assignment:', error)
    errorMessage.value = 'Failed to remove assignment. Please try again.'
  }
}
</script>

<style scoped>
.avatar-circle {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  font-size: 1rem;
}

/* ✅ Action buttons styles - Square buttons */
.action-btn-square {
  width: 32px;
  height: 32px;
  padding: 0;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: none;
  transition: all 0.2s ease;
}

.action-btn-square:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 4px 8px rgba(0, 0, 0, 0.15);
}

.action-btn-square:disabled {
  cursor: not-allowed;
  opacity: 0.3;
}

/* ✅ FORCE màu trắng cho icons */
.action-btn-square i {
  font-size: 14px;
  color: #ffffff !important;
}

.rounded-3 {
  border-radius: 0.5rem !important;
}

.table th {
  font-weight: 600;
  text-transform: uppercase;
  font-size: 0.75rem;
  letter-spacing: 0.5px;
  color: #6c757d;
}

/* Brown text for class names */
.text-brown {
  color: #4E1F00 !important;
}
</style>
