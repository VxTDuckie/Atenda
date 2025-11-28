<template>
  <div class="container-fluid px-4">
    <div class="d-flex justify-content-between align-items-center mb-4">
      <div>
        <h2 class="mb-1">Member Management</h2>
        <p class="text-muted mb-0">Manage members and assign roles in {{ currentOrg?.name }}</p>
      </div>
      <button
        @click="showInviteMemberModal"
        class="btn btn-primary"
        :disabled="!canManageOrg"
      >
        <i class="bi bi-person-plus me-2"></i>
        Invite Member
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

      <div v-if="members.length === 0" class="alert alert-info">
        <i class="bi bi-info-circle me-2"></i>
        No members found. Invite your first member to get started.
      </div>

      <div v-else class="card shadow-sm rounded-3 overflow-hidden">
        <div class="card-body p-0">
          <div class="table-responsive">
            <table class="table table-hover mb-0">
              <thead class="table-light">
                <tr>
                  <th>Member</th>
                  <th>Email</th>
                  <th>Role</th>
                  <th>Permission Level</th>
                  <th>Joined</th>
                  <th v-if="canManageOrg">Actions</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="member in members" :key="member.id">
                  <td>
                    <div class="d-flex align-items-center">
                      <div class="avatar-circle me-2">
                        <i class="bi bi-person-fill"></i>
                      </div>
                      <div>
                        <strong>{{ member.profile?.full_name || 'Unknown' }}</strong>
                        <br>
                        <small v-if="isOwner(member)" class="badge bg-danger">Owner</small>
                        <small v-if="isCurrentUser(member)" class="badge bg-info ms-1">You</small>
                      </div>
                    </div>
                  </td>
                  <td>
                    <span class="text-muted">{{ member.profile?.email || 'N/A' }}</span>
                  </td>
                  <td>
                    <span class="badge" :class="getRoleBadgeClass(member.role?.level)">
                      {{ member.role?.name || 'No Role' }}
                    </span>
                  </td>
                  <td>
                    <span class="text-muted">Level {{ member.role?.level || 0 }}</span>
                  </td>
                  <td>
                    <small class="text-muted">{{ formatDate(member.joined_at) }}</small>
                  </td>
                  <td v-if="canManageOrg">
                    <div class="d-flex gap-2 align-items-center">
                      <button
                        v-if="canManageMemberRole(member)"
                        @click="showEditMemberModal(member)"
                        class="btn btn-warning action-btn-square"
                        data-bs-toggle="tooltip"
                        data-bs-placement="top"
                        title="Change Role"
                      >
                        <i class="bi bi-pencil-fill text-white"></i>
                      </button>
                      <span v-else class="badge bg-secondary d-inline-flex align-items-center">
                        <i class="bi bi-lock-fill me-1"></i>
                        {{ isCurrentUser(member) ? 'Your Role' : 'Protected' }}
                      </span>
                      <button
                        @click="confirmRemoveMember(member)"
                        class="btn btn-danger action-btn-square"
                        :disabled="isOwner(member) || isCurrentUser(member)"
                        data-bs-toggle="tooltip"
                        data-bs-placement="top"
                        :title="isOwner(member) ? 'Cannot remove owner' : isCurrentUser(member) ? 'Cannot remove yourself' : 'Remove Member'"
                      >
                        <i class="bi bi-trash-fill text-white"></i>
                      </button>
                    </div>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>

    <div
      class="modal fade"
      id="inviteMemberModal"
      tabindex="-1"
      aria-labelledby="inviteMemberModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="inviteMemberModalLabel">
              <i class="bi bi-person-plus me-2"></i>
              Invite New Member
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleInviteMember">
            <div class="modal-body">
              <div v-if="inviteError" class="alert alert-danger" role="alert">
                {{ inviteError }}
              </div>

              <div class="alert alert-info">
                <i class="bi bi-info-circle me-2"></i>
                <strong>Note:</strong> The user must already have an account. Enter their registered email address.
              </div>

              <div class="mb-3">
                <label for="memberEmail" class="form-label">User Email Address</label>
                <input
                  type="email"
                  id="memberEmail"
                  v-model="inviteForm.email"
                  class="form-control"
                  placeholder="user@example.com"
                  required
                >
                <div class="form-text">Enter the email of an existing user to add them to your organization</div>
              </div>

              <div class="mb-3">
                <label for="memberRole" class="form-label">Assign Role</label>
                <select
                  id="memberRole"
                  v-model="inviteForm.roleId"
                  class="form-select"
                  required
                >
                  <option value="">Select a role...</option>
                  <option
                    v-for="role in availableRoles"
                    :key="role.id"
                    :value="role.id"
                  >
                    {{ role.name }} (Level {{ role.level }})
                  </option>
                </select>
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button type="submit" class="btn btn-primary" :disabled="inviting">
                <span v-if="inviting" class="spinner-border spinner-border-sm me-2"></span>
                {{ inviting ? 'Adding...' : 'Add Member' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>

    <div
      class="modal fade"
      id="editMemberModal"
      tabindex="-1"
      aria-labelledby="editMemberModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title" id="editMemberModalLabel">
              <i class="bi bi-pencil me-2"></i>
              Change Member Role
            </h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleUpdateMemberRole">
            <div class="modal-body">
              <div v-if="editError" class="alert alert-danger" role="alert">
                {{ editError }}
              </div>

              <div v-if="editingMember" class="mb-3">
                <label class="form-label">Member</label>
                <div class="p-3 bg-light rounded">
                  <strong>{{ editingMember.profile?.full_name || 'Unknown' }}</strong>
                  <br>
                  <small class="text-muted">{{ editingMember.profile?.email || 'N/A' }}</small>
                </div>
              </div>

              <div class="mb-3">
                <label for="editMemberRole" class="form-label">New Role</label>
                <select
                  id="editMemberRole"
                  v-model="editForm.roleId"
                  class="form-select"
                  required
                >
                  <option value="">Select a role...</option>
                  <option
                    v-for="role in availableRoles"
                    :key="role.id"
                    :value="role.id"
                  >
                    {{ role.name }} (Level {{ role.level }})
                  </option>
                </select>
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
const orgComposable = useOrganization()
const { user } = useAuth()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentMember = computed(() => orgComposable.currentMember.value)
const canManageOrg = computed(() => orgComposable.canManageOrg.value)

const members = ref([])
const availableRoles = ref([])
const loading = ref(true)
const errorMessage = ref('')

const inviteForm = ref({
  email: '',
  roleId: ''
})
const inviting = ref(false)
const inviteError = ref('')

const editingMember = ref(null)
const editForm = ref({
  roleId: ''
})
const updating = ref(false)
const editError = ref('')

let inviteModal = null
let editModal = null

// Watch for currentOrg changes
watch(() => currentOrg.value, async (newOrg) => {
  if (newOrg) {
    await Promise.all([loadMembers(), loadRoles()])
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
  inviteModal = new bootstrap.Modal(document.getElementById('inviteMemberModal'))
  editModal = new bootstrap.Modal(document.getElementById('editMemberModal'))
  
  // Initialize tooltips for action buttons
  const tooltipTriggerList = [].slice.call(document.querySelectorAll('[data-bs-toggle="tooltip"]'))
  tooltipTriggerList.map(function (tooltipTriggerEl) {
    return new bootstrap.Tooltip(tooltipTriggerEl)
  })

  if (currentOrg.value) {
    await Promise.all([loadMembers(), loadRoles()])
  }
})

async function loadMembers() {
  if (!currentOrg.value) {
    console.warn('⚠️ Members - Cannot load members: currentOrg is null')
    return
  }

  loading.value = true
  errorMessage.value = ''

  try {
    console.log('Members - Loading members for org:', currentOrg.value.id)
    
    // Nested select with FK relationships
    const { data, error } = await supabase
      .from('members')
      .select(`
        *,
        role:roles(*),
        profile:profiles(user_id, email, username, full_name)
      `)
      .eq('org_id', currentOrg.value.id)
      .order('joined_at', { ascending: true })

    if (error) {
      console.error('Members - Query error:', error)
      throw error
    }

    console.log('Members - Loaded members:', data)
    members.value = data || []
  } catch (error) {
    console.error('💥 Members - Error loading members:', error)
    errorMessage.value = `Failed to load members: ${error.message}`
  } finally {
    loading.value = false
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

function isOwner(member) {
  return currentOrg.value && member.user_id === currentOrg.value.owner_id
}

function isCurrentUser(member) {
  return user.value && member.user_id === user.value.id
}

// Check if current user can manage this member's role
function canManageMemberRole(member) {
  // Cannot manage own role
  if (isCurrentUser(member)) {
    return false
  }

  // Cannot manage owner
  if (isOwner(member)) {
    return false
  }

  // Current user role level
  const myLevel = currentMember.value?.role?.level || 0
  
  // Target member role level
  const targetLevel = member.role?.level || 0

  // Can only manage members with lower role level
  return myLevel > targetLevel
}

function getRoleBadgeClass(level) {
  if (!level) return 'bg-secondary'
  if (level >= 1000) return 'bg-danger'
  if (level >= 500) return 'bg-warning'
  return 'bg-info'
}

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric'
  })
}

function showInviteMemberModal() {
  inviteForm.value = {
    email: '',
    roleId: ''
  }
  inviteError.value = ''
  inviteModal.show()
}

async function handleInviteMember() {
  inviteError.value = ''
  inviting.value = true

  try {
    const emailToSearch = inviteForm.value.email.trim().toLowerCase()
    console.log('Members - Searching for user with email:', emailToSearch)
    console.log('Members - Original email input:', inviteForm.value.email)

    // Find user in profiles table (case-insensitive)
    const { data: userData, error: userError, status, statusText } = await supabase
      .from('profiles')
      .select('user_id, email, username')
      .ilike('email', emailToSearch)
      .maybeSingle()

    console.log('Members - Profiles query result:', { 
      userData, 
      userError,
      status,
      statusText,
      hasData: !!userData,
      hasError: !!userError
    })

    if (userError && userError.code !== 'PGRST116') {
      console.error('❌ Members - Error searching profiles:', userError)
      inviteError.value = `Database error: ${userError.message}`
      return
    }

    if (!userData) {
      console.warn('⚠️ Members - User not found in profiles')
      console.warn('⚠️ Members - Email searched:', emailToSearch)
      
      // Test query trực tiếp
      console.log('🧪 Testing direct query...')
      const { data: testData, error: testError } = await supabase
        .from('profiles')
        .select('*')
        .limit(5)
      
      console.log('🧪 Test query result (first 5 profiles):', testData)
      console.log('🧪 Test query error:', testError)
      
      inviteError.value = `User with email "${inviteForm.value.email}" not found. They must register first.`
      return
    }

    console.log('Members - Found user:', userData)

    const userId = userData.user_id

    // Check if already a member
    const { data: existingMember } = await supabase
      .from('members')
      .select('id')
      .eq('user_id', userId)
      .eq('org_id', currentOrg.value.id)
      .maybeSingle()

    if (existingMember) {
      console.warn('Members - User already a member')
      inviteError.value = `${userData.email} is already a member of this organization.`
      return
    }

    console.log('Members - Adding user as member...')

    // Insert into members table
    const { error: insertError } = await supabase
      .from('members')
      .insert({
        user_id: userId,
        org_id: currentOrg.value.id,
        role_id: inviteForm.value.roleId
      })

    if (insertError) {
      console.error('Members - Insert error:', insertError)
      inviteError.value = `Failed to add member: ${insertError.message}`
      return
    }

    console.log('✅ Members - Member added successfully')

    inviteModal.hide()
    await loadMembers()

    inviteForm.value = {
      email: '',
      roleId: ''
    }
  } catch (error) {
    console.error('Error inviting member:', error)
    inviteError.value = error.message || 'Failed to add member. Please try again.'
  } finally {
    inviting.value = false
  }
}

function showEditMemberModal(member) {
  editingMember.value = member
  editForm.value = {
    roleId: member.role_id
  }
  editError.value = ''
  editModal.show()
}

async function handleUpdateMemberRole() {
  editError.value = ''
  updating.value = true

  try {
    const member = editingMember.value
    
    // Validation 1: Cannot change own role
    if (isCurrentUser(member)) {
      editError.value = 'You cannot change your own role.'
      updating.value = false
      return
    }

    // Validation 2: Cannot manage owner role
    if (isOwner(member)) {
      editError.value = 'Cannot change the owner\'s role.'
      updating.value = false
      return
    }

    // Validation 3: Cannot manage higher or equal level members
    const myLevel = currentMember.value?.role?.level || 0
    const targetLevel = member.role?.level || 0
    
    if (myLevel <= targetLevel) {
      editError.value = 'You cannot manage this member\'s role (insufficient permissions).'
      updating.value = false
      return
    }

    // Validation 4: Cannot escalate to higher or equal level
    const newRole = availableRoles.value.find(r => r.id === editForm.value.roleId)
    if (newRole && newRole.level >= myLevel) {
      editError.value = `You cannot assign a role of level ${newRole.level} or higher.`
      updating.value = false
      return
    }

    console.log('✅ Valid role change:', {
      member: member.user_id,
      from: member.role?.level,
      to: newRole?.level,
      changedBy: user.value.id,
      changedByLevel: myLevel
    })

    const { error } = await supabase
      .from('members')
      .update({ role_id: editForm.value.roleId })
      .eq('id', editingMember.value.id)

    if (error) throw error

    editModal.hide()
    await loadMembers()
  } catch (error) {
    console.error('Error updating member role:', error)
    editError.value = error.message || 'Failed to update role. Please try again.'
  } finally {
    updating.value = false
  }
}

async function confirmRemoveMember(member) {
  if (isOwner(member)) {
    alert('Cannot remove the organization owner.')
    return
  }

  const memberName = member.profile?.full_name || member.profile?.email || 'this member'
  if (!confirm(`Are you sure you want to remove ${memberName} from the organization?`)) {
    return
  }

  try {
    const { error } = await supabase
      .from('members')
      .delete()
      .eq('id', member.id)

    if (error) throw error

    await loadMembers()
  } catch (error) {
    console.error('Error removing member:', error)
    errorMessage.value = 'Failed to remove member. Please try again.'
  }
}
</script>

<style scoped>
.avatar-circle {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  font-size: 1.2rem;
}

.permission-card {
  background: #f8f9fa;
  transition: transform 0.2s ease;
}

.permission-card:hover {
  transform: translateY(-2px);
}

.table th {
  font-weight: 600;
  text-transform: uppercase;
  font-size: 0.75rem;
  letter-spacing: 0.5px;
  color: #6c757d;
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

/* Bo góc cho bảng */
.rounded-3 {
  border-radius: 0.5rem !important;
}
</style>
