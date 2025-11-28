<template>
  <div class="container-fluid px-4">
    <div class="d-flex justify-content-between align-items-center mb-4">
      <div>
        <h2 class="mb-1">Role Management</h2>
        <p class="text-muted mb-0">Define and manage roles for {{ currentOrg?.name }}</p>
      </div>
      <button
        @click="showCreateRoleModal"
        class="btn btn-primary"
        :disabled="!canManageOrg"
      >
        <i class="bi bi-plus-circle me-2"></i>
        Create Role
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

      <div v-if="roles.length === 0" class="alert alert-info">
        <i class="bi bi-info-circle me-2"></i>
        No roles found. Create your first role to get started.
      </div>

      <div v-else class="row">
        <div
          v-for="role in sortedRoles"
          :key="role.id"
          class="col-12 col-md-6 col-lg-4 mb-4"
        >
          <div class="card role-card h-100">
            <div class="card-header d-flex justify-content-between align-items-center">
              <h5 class="mb-0">{{ role.name }}</h5>
              <span class="badge" :class="getRoleBadgeClass(role.level)">
                Level {{ role.level }}
              </span>
            </div>
            <div class="card-body">
              <p class="card-text text-muted mb-3">{{ role.description || 'No description provided' }}</p>

              <div class="role-permissions mb-3">
                <h6 class="mb-2">Permissions:</h6>
                <ul class="list-unstyled small">
                  <li v-if="role.level >= 2000">
                    <i class="bi bi-check-circle-fill text-success me-1"></i>
                    Full organization control (Owner)
                  </li>
                  <li v-if="role.level >= 1000">
                    <i class="bi bi-check-circle-fill text-success me-1"></i>
                    Manage classes and members (Admin)
                  </li>
                  <li v-if="role.level >= 500">
                    <i class="bi bi-check-circle-fill text-success me-1"></i>
                    Manage specific classes (Leader)
                  </li>
                  <li v-if="role.level >= 100">
                    <i class="bi bi-check-circle-fill text-success me-1"></i>
                    View classes and mark attendance
                  </li>
                </ul>
              </div>

              <div class="role-stats">
                <small class="text-muted">
                  <i class="bi bi-people me-1"></i>
                  {{ getMemberCount(role.id) }} members
                </small>
              </div>
            </div>
            <div class="card-footer bg-transparent" v-if="canManageOrg && role.level < 2000">
              <div class="btn-group w-100" role="group">
                <button
                  @click="showEditRoleModal(role)"
                  class="btn btn-sm btn-outline-secondary"
                >
                  <i class="bi bi-pencil me-1"></i>
                  Edit
                </button>
                <button
                  @click="confirmDeleteRole(role)"
                  class="btn btn-sm btn-outline-danger"
                  :disabled="getMemberCount(role.id) > 0"
                >
                  <i class="bi bi-trash me-1"></i>
                  Delete
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="card mt-4 mb-5">
        <div class="card-body">
          <h5 class="card-title mb-3">
            <i class="bi bi-info-circle me-2"></i>
            Permission Level Guide
          </h5>
          <div class="row">
            <div class="col-md-3 mb-3">
              <div class="permission-guide-card p-3 border rounded">
                <span class="badge bg-danger mb-2">2000</span>
                <h6>Owner</h6>
                <small class="text-muted">Full control, cannot be deleted</small>
              </div>
            </div>
            <div class="col-md-3 mb-3">
              <div class="permission-guide-card p-3 border rounded">
                <span class="badge bg-warning mb-2">1000</span>
                <h6>Admin</h6>
                <small class="text-muted">Manage all classes and members</small>
              </div>
            </div>
            <div class="col-md-3 mb-3">
              <div class="permission-guide-card p-3 border rounded">
                <span class="badge bg-info mb-2">500</span>
                <h6>Leader</h6>
                <small class="text-muted">Manage assigned classes</small>
              </div>
            </div>
            <div class="col-md-3 mb-3">
              <div class="permission-guide-card p-3 border rounded">
                <span class="badge bg-secondary mb-2">100</span>
                <h6>Member</h6>
                <small class="text-muted">View and mark attendance</small>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <div
      class="modal fade"
      id="createRoleModal"
      tabindex="-1"
      aria-labelledby="createRoleModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="createRoleModalLabel">
              <i class="bi bi-plus-circle me-2"></i>
              Create New Role
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleCreateRole">
            <div class="modal-body">
              <div v-if="createError" class="alert alert-danger" role="alert">
                {{ createError }}
              </div>

              <div class="mb-3">
                <label for="roleName" class="form-label">Role Name</label>
                <input
                  type="text"
                  id="roleName"
                  v-model="createForm.name"
                  class="form-control"
                  placeholder="e.g., Senior Leader, Assistant"
                  required
                >
              </div>

              <div class="mb-3">
                <label for="roleDescription" class="form-label">Description (Optional)</label>
                <textarea
                  id="roleDescription"
                  v-model="createForm.description"
                  class="form-control"
                  rows="3"
                  placeholder="Describe the role's responsibilities"
                ></textarea>
              </div>

              <div class="mb-3">
                <label for="roleLevel" class="form-label">Permission Level</label>
                <select
                  id="roleLevel"
                  v-model="createForm.level"
                  class="form-select"
                  required
                >
                  <option value="">Select permission level...</option>
                  <option value="1000">Admin (1000) - Manage Classes/Members</option>
                  <option value="500">Leader (500) - Manage Specific Classes</option>
                  <option value="100">Member (100) - View & Attendance Only</option>
                </select>
                <div class="form-text">
                  Choose the appropriate permission level for this role
                </div>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button type="submit" class="btn btn-primary" :disabled="creating">
                <span v-if="creating" class="spinner-border spinner-border-sm me-2"></span>
                {{ creating ? 'Creating...' : 'Create Role' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>

    <div
      class="modal fade"
      id="editRoleModal"
      tabindex="-1"
      aria-labelledby="editRoleModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="editRoleModalLabel">
              <i class="bi bi-pencil me-2"></i>
              Edit Role
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleUpdateRole">
            <div class="modal-body">
              <div v-if="editError" class="alert alert-danger" role="alert">
                {{ editError }}
              </div>

              <div class="mb-3">
                <label for="editRoleName" class="form-label">Role Name</label>
                <input
                  type="text"
                  id="editRoleName"
                  v-model="editForm.name"
                  class="form-control"
                  required
                >
              </div>

              <div class="mb-3">
                <label for="editRoleDescription" class="form-label">Description (Optional)</label>
                <textarea
                  id="editRoleDescription"
                  v-model="editForm.description"
                  class="form-control"
                  rows="3"
                ></textarea>
              </div>

              <div class="mb-3">
                <label class="form-label">Permission Level</label>
                <div class="p-3 bg-light rounded">
                  <span class="badge" :class="getRoleBadgeClass(editForm.level)">
                    Level {{ editForm.level }}
                  </span>
                  <div class="form-text mt-2">
                    Permission level cannot be changed after creation. Create a new role if needed.
                  </div>
                </div>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button type="submit" class="btn btn-primary" :disabled="updating">
                <span v-if="updating" class="spinner-border spinner-border-sm me-2"></span>
                {{ updating ? 'Updating...' : 'Update Role' }}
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
import { useOrganization } from '../../composables/useOrganization'
import { useAuth } from '../../composables/useAuth'
import { supabase } from '../../lib/supabase'

const route = useRoute()
const router = useRouter()
const { user } = useAuth()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentMember = computed(() => orgComposable.currentMember.value)
const canManageOrg = computed(() => orgComposable.canManageOrg.value)

const roles = ref([])
const members = ref([])
const loading = ref(true)
const errorMessage = ref('')

const createForm = ref({
  name: '',
  description: '',
  level: ''
})
const creating = ref(false)
const createError = ref('')

const editingRole = ref(null)
const editForm = ref({
  name: '',
  description: '',
  level: 0
})
const updating = ref(false)
const editError = ref('')

let createModal = null
let editModal = null

const sortedRoles = computed(() => {
  return [...roles.value].sort((a, b) => b.level - a.level)
})

// Watch for currentOrg changes and reload data
watch(() => currentOrg.value, async (newOrg) => {
  if (newOrg) {
    await Promise.all([loadRoles(), loadMembers()])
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
  createModal = new bootstrap.Modal(document.getElementById('createRoleModal'))
  editModal = new bootstrap.Modal(document.getElementById('editRoleModal'))

  if (currentOrg.value) {
    await Promise.all([loadRoles(), loadMembers()])
  }
})

async function loadRoles() {
  if (!currentOrg.value) {
    console.warn('⚠️ Roles - Cannot load roles: currentOrg is null')
    return
  }

  loading.value = true
  errorMessage.value = ''

  try {
    console.log('🔄 Roles - Loading roles for org:', currentOrg.value.id)
    
    const { data, error } = await supabase
      .from('roles')
      .select('*')
      .eq('org_id', currentOrg.value.id)
      .order('level', { ascending: false })

    if (error) {
      console.error('❌ Roles - Supabase error:', error)
      throw error
    }
    
    roles.value = data || []
    console.log('✅ Roles - Loaded roles:', roles.value)
  } catch (error) {
    console.error('💥 Roles - Error loading roles:', error)
    errorMessage.value = 'Failed to load roles. Please refresh the page.'
  } finally {
    loading.value = false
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

function getMemberCount(roleId) {
  return members.value.filter(m => m.role_id === roleId).length
}

function getRoleBadgeClass(level) {
  if (level >= 2000) return 'bg-danger'
  if (level >= 1000) return 'bg-warning'
  if (level >= 500) return 'bg-info'
  return 'bg-secondary'
}

function showCreateRoleModal() {
  createForm.value = {
    name: '',
    description: '',
    level: ''
  }
  createError.value = ''
  createModal.show()
}

async function handleCreateRole() {
  createError.value = ''
  creating.value = true

  try {
    const { error } = await supabase
      .from('roles')
      .insert({
        org_id: currentOrg.value.id,
        name: createForm.value.name,
        description: createForm.value.description || null,
        level: parseInt(createForm.value.level)
      })

    if (error) throw error

    createModal.hide()
    await loadRoles()

    createForm.value = {
      name: '',
      description: '',
      level: ''
    }
  } catch (error) {
    console.error('Error creating role:', error)
    createError.value = error.message || 'Failed to create role. Please try again.'
  } finally {
    creating.value = false
  }
}

function showEditRoleModal(role) {
  editingRole.value = role
  editForm.value = {
    name: role.name,
    description: role.description || '',
    level: role.level
  }
  editError.value = ''
  editModal.show()
}

async function handleUpdateRole() {
  editError.value = ''
  updating.value = true

  try {
    const { error } = await supabase
      .from('roles')
      .update({
        name: editForm.value.name,
        description: editForm.value.description || null
      })
      .eq('id', editingRole.value.id)

    if (error) throw error

    editModal.hide()
    await loadRoles()
  } catch (error) {
    console.error('Error updating role:', error)
    editError.value = error.message || 'Failed to update role. Please try again.'
  } finally {
    updating.value = false
  }
}

async function confirmDeleteRole(role) {
  const memberCount = getMemberCount(role.id)

  if (memberCount > 0) {
    alert(`Cannot delete this role. It is assigned to ${memberCount} member(s). Please reassign them first.`)
    return
  }

  if (!confirm(`Are you sure you want to delete the role "${role.name}"? This action cannot be undone.`)) {
    return
  }

  try {
    const { error } = await supabase
      .from('roles')
      .delete()
      .eq('id', role.id)

    if (error) throw error

    await loadRoles()
  } catch (error) {
    console.error('Error deleting role:', error)
    errorMessage.value = 'Failed to delete role. Please try again.'
  }
}
</script>

<style scoped>
.role-card {
  transition: transform 0.3s ease, box-shadow 0.3s ease;
}

.role-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 24px rgba(78, 31, 0, 0.15);
}

.role-permissions li {
  padding: 0.25rem 0;
}

.permission-guide-card {
  background-color: var(--bg-primary);
  transition: transform 0.2s ease;
}

.permission-guide-card:hover {
  transform: translateY(-2px);
}
</style>
