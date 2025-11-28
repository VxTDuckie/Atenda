<template>
  <div class="container-fluid px-4 py-4">
    <!-- Loading State -->
    <div v-if="!currentOrg" class="text-center py-5">
      <div class="spinner-border text-primary" role="status">
        <span class="visually-hidden">Loading...</span>
      </div>
      <p class="mt-3 text-muted">Loading organization settings...</p>
    </div>

    <!-- Main Content -->
    <div v-else class="row">
      <div class="col-12">
        <div class="d-flex justify-content-between align-items-center mb-4">
          <div>
            <h2 class="mb-1">Organization Settings</h2>
            <p class="text-muted mb-0">{{ currentOrg.name }}</p>
          </div>
          <button @click="goBack" class="btn btn-outline-secondary">
            <i class="bi bi-arrow-left me-2"></i>
            Back to Dashboard
          </button>
        </div>

        <ul class="nav nav-tabs mb-4" role="tablist">
          <li class="nav-item" role="presentation">
            <button
              class="nav-link active"
              data-bs-toggle="tab"
              data-bs-target="#general-tab"
              type="button"
              role="tab"
            >
              <i class="bi bi-gear me-2"></i>
              General
            </button>
          </li>
          <li v-if="isOwner" class="nav-item" role="presentation">
            <button
              class="nav-link"
              data-bs-toggle="tab"
              data-bs-target="#danger-tab"
              type="button"
              role="tab"
            >
              <i class="bi bi-exclamation-triangle me-2"></i>
              Danger Zone
            </button>
          </li>
        </ul>

        <div class="tab-content">
          <div class="tab-pane fade show active" id="general-tab" role="tabpanel">
            <div class="card shadow-sm">
              <div class="card-body">
                <h4 class="card-title mb-4">
                  <i class="bi bi-building me-2"></i>
                  Organization Information
                </h4>

                <form @submit.prevent="handleRenameOrganization">
                  <div class="mb-4">
                    <label for="orgName" class="form-label">Organization Name</label>
                    <input
                      type="text"
                      id="orgName"
                      v-model="orgNameForm"
                      class="form-control"
                      placeholder="Enter organization name"
                      required
                    >
                    <div class="form-text">
                      This is how your organization will appear to all members
                    </div>
                  </div>

                  <div v-if="renameError" class="alert alert-danger" role="alert">
                    {{ renameError }}
                  </div>

                  <div v-if="renameSuccess" class="alert alert-success" role="alert">
                    Organization name updated successfully!
                  </div>

                  <button
                    type="submit"
                    class="btn btn-primary"
                    :disabled="!canSaveOrgName || renamingOrg"
                  >
                    <span v-if="renamingOrg" class="spinner-border spinner-border-sm me-2"></span>
                    {{ renamingOrg ? 'Saving...' : 'Save Changes' }}
                  </button>
                </form>

                <hr class="my-4">

                <div>
                  <h5 class="mb-3">
                    <i class="bi bi-info-circle me-2"></i>
                    Organization Details
                  </h5>
                  <div class="row">
                    <div class="col-md-6 mb-3">
                      <label class="text-muted small">Owner</label>
                      <div class="fw-bold">{{ ownerEmail || 'Loading...' }}</div>
                    </div>
                    <div class="col-md-6 mb-3">
                      <label class="text-muted small">Created</label>
                      <div class="fw-bold">{{ formatDate(currentOrg.created_at) }}</div>
                    </div>
                    <div class="col-md-6 mb-3">
                      <label class="text-muted small">Organization ID</label>
                      <div class="fw-bold">
                        <code>{{ currentOrg.id }}</code>
                      </div>
                    </div>
                    <div class="col-md-6 mb-3">
                      <label class="text-muted small">Your Role</label>
                      <div>
                        <span class="badge" :class="getRoleBadgeClass(currentRole?.level)">
                          {{ currentRole?.name }} (Level {{ currentRole?.level }})
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <div v-if="isOwner" class="tab-pane fade" id="danger-tab" role="tabpanel">
            <div class="card shadow-sm border-danger">
              <div class="card-body">
                <h4 class="card-title text-danger">
                  <i class="bi bi-exclamation-triangle me-2"></i>
                  Danger Zone
                </h4>
                <p class="text-muted mb-4">
                  Irreversible and destructive actions. Proceed with extreme caution.
                </p>

                <div class="alert alert-warning mb-4">
                  <strong>Warning:</strong> Deleting your organization will permanently remove
                  all associated data including roles, classes, members, students, attendance records, and announcements.
                  This action cannot be undone.
                </div>

                <div class="p-4 bg-light border border-danger rounded">
                  <h5 class="text-danger mb-3">Delete Organization</h5>
                  <p class="mb-3">
                    Once you delete your organization, there is no going back. Please be certain.
                  </p>
                  <button
                    @click="showDeleteOrgModal"
                    class="btn btn-danger"
                  >
                    <i class="bi bi-trash me-2"></i>
                    Delete Organization
                  </button>
                  <div class="text-muted small mt-2">
                    <i class="bi bi-shield-lock me-1"></i>
                    Only the organization owner (Level 2000) can delete the organization
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <div
      class="modal fade"
      id="deleteOrgModal"
      tabindex="-1"
      aria-labelledby="deleteOrgModalLabel"
      aria-hidden="true"
    >
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header bg-danger text-white">
            <h5 class="modal-title" id="deleteOrgModalLabel">
              <i class="bi bi-exclamation-triangle me-2"></i>
              Delete Organization
            </h5>
            <button type="button" class="btn-close btn-close-white" data-bs-dismiss="modal" aria-label="Close"></button>
          </div>
          <form @submit.prevent="handleDeleteOrganization">
            <div class="modal-body">
              <div v-if="deleteOrgError" class="alert alert-danger" role="alert">
                {{ deleteOrgError }}
              </div>

              <p class="mb-3">
                This action will permanently delete <strong>{{ currentOrg.name }}</strong>
                and all its data. This cannot be undone.
              </p>

              <div class="alert alert-danger mb-3">
                <strong>This will delete:</strong>
                <ul class="mb-0 mt-2">
                  <li>All roles and member assignments</li>
                  <li>All classes and schedules</li>
                  <li>All students and attendance records</li>
                  <li>All announcements and content</li>
                </ul>
              </div>

              <div class="mb-3">
                <label for="confirmOrgName" class="form-label">
                  Type <code>{{ currentOrg.name }}</code> to confirm:
                </label>
                <input
                  type="text"
                  id="confirmOrgName"
                  v-model="deleteOrgConfirmation"
                  class="form-control"
                  placeholder="Organization name"
                  required
                >
              </div>
            </div>
            <div class="modal-footer">
              <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">
                Cancel
              </button>
              <button
                type="submit"
                class="btn btn-danger"
                :disabled="deleteOrgConfirmation !== currentOrg.name || deletingOrg"
              >
                <span v-if="deletingOrg" class="spinner-border spinner-border-sm me-2"></span>
                {{ deletingOrg ? 'Deleting...' : 'I understand, delete this organization' }}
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
import { useRouter, useRoute } from 'vue-router'
import { useOrganization } from '../composables/useOrganization'
import { useAuth } from '../composables/useAuth'
import { supabase } from '../lib/supabase'

const router = useRouter()
const route = useRoute()
const { user } = useAuth()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentMember = computed(() => orgComposable.currentMember.value)
const currentRole = computed(() => currentMember.value?.role)

const isOwner = computed(() => {
  console.log('🔍 Settings - isOwner check:', {
    currentRole: currentRole.value,
    level: currentRole.value?.level,
    isOwner: currentRole.value?.level >= 2000
  })
  return currentRole.value && currentRole.value.level >= 2000
})

const orgNameForm = ref('')
const renamingOrg = ref(false)
const renameError = ref('')
const renameSuccess = ref(false)

const canSaveOrgName = computed(() => {
  if (!orgNameForm.value || !currentOrg.value) return false
  return orgNameForm.value.trim() !== '' && orgNameForm.value !== currentOrg.value?.name
})

const ownerEmail = ref('')

const deleteOrgConfirmation = ref('')
const deletingOrg = ref(false)
const deleteOrgError = ref('')

let deleteOrgModal = null

watch(() => currentOrg.value, (newOrg) => {
  if (newOrg) {
    orgNameForm.value = newOrg.name
    loadOwnerEmail()
  }
}, { immediate: true })

onMounted(async () => {
  // Get org ID from route
  const orgId = route.params.id
  
  console.log('Settings - Route params:', route.params)
  console.log('Settings - Org ID:', orgId)
  console.log('Settings - Current org:', currentOrg.value)
  
  // Validate org ID
  if (!orgId || orgId === 'undefined') {
    console.error('Invalid organization ID:', orgId)
    router.push('/select-organization')
    return
  }

  // Load organization if not already loaded
  if (user.value && (!currentOrg.value || currentOrg.value.id !== orgId)) {
    console.log('Loading organization...')
    await orgComposable.setCurrentOrganization(orgId, user.value.id)
    console.log('Organization loaded:', currentOrg.value)
  }

  // Initialize Bootstrap modal
  const bootstrap = await import('bootstrap')
  deleteOrgModal = new bootstrap.Modal(document.getElementById('deleteOrgModal'))

  // Set initial form value
  if (currentOrg.value) {
    orgNameForm.value = currentOrg.value.name
    await loadOwnerEmail()
  }
})

async function loadOwnerEmail() {
  if (!currentOrg.value || !currentOrg.value.owner_id) {
    console.log('⚠️ Settings - Cannot load owner email: no org or owner_id')
    return
  }

  try {
    console.log('Settings - Loading owner email for user_id:', currentOrg.value.owner_id)
    
    // Query profiles table for owner info
    const { data: profileData, error } = await supabase
      .from('profiles')
      .select('email, username')
      .eq('user_id', currentOrg.value.owner_id)
      .single()

    if (error) {
      console.error('❌ Settings - Error fetching owner profile:', error)
      ownerEmail.value = 'Unknown'
      return
    }

    if (profileData) {
      ownerEmail.value = profileData.email || profileData.username || 'No email'
      console.log('✅ Settings - Owner email loaded:', ownerEmail.value)
    }
  } catch (error) {
    console.error('💥 Settings - Error loading owner email:', error)
    ownerEmail.value = 'Error loading email'
  }
}

async function handleRenameOrganization() {
  renameError.value = ''
  renameSuccess.value = false
  renamingOrg.value = true

  try {
    const newName = orgNameForm.value.trim()

    if (newName === currentOrg.value.name) {
      renameError.value = 'New name is the same as the current name'
      return
    }

    if (newName.length < 3) {
      renameError.value = 'Organization name must be at least 3 characters'
      return
    }

    const { error } = await supabase
      .from('organizations')
      .update({ name: newName })
      .eq('id', currentOrg.value.id)

    if (error) throw error

    await orgComposable.setCurrentOrganization(currentOrg.value.id, currentMember.value.user_id)

    renameSuccess.value = true
    setTimeout(() => {
      renameSuccess.value = false
    }, 3000)
  } catch (error) {
    console.error('Error renaming organization:', error)
    renameError.value = error.message || 'Failed to rename organization. Please try again.'
  } finally {
    renamingOrg.value = false
  }
}

function showDeleteOrgModal() {
  deleteOrgConfirmation.value = ''
  deleteOrgError.value = ''
  deleteOrgModal.show()
}

async function handleDeleteOrganization() {
  if (deleteOrgConfirmation.value !== currentOrg.value.name) {
    deleteOrgError.value = 'Organization name does not match'
    return
  }

  deletingOrg.value = true
  deleteOrgError.value = ''

  try {
    const orgIdToDelete = currentOrg.value.id

    console.log('🗑️ Deleting organization:', orgIdToDelete)

    const { error } = await supabase
      .from('organizations')
      .delete()
      .eq('id', orgIdToDelete)

    if (error) {
      console.error('❌ Delete error:', error)
      throw error
    }

    console.log('Organization deleted successfully')

    // Hide modal before clearing state
    deleteOrgModal.hide()
    
    // Navigate before clearing org (avoid null rendering)
    await router.push('/select-organization')
    
    // Clear organization after navigation
    setTimeout(() => {
      orgComposable.clearOrganization()
    }, 100)

  } catch (error) {
    console.error('💥 Error deleting organization:', error)
    deleteOrgError.value = error.message || 'Failed to delete organization. Please try again.'
  } finally {
    deletingOrg.value = false
  }
}

function getRoleBadgeClass(level) {
  if (!level) return 'bg-secondary'
  if (level >= 2000) return 'bg-danger'
  if (level >= 1000) return 'bg-warning'
  if (level >= 500) return 'bg-info'
  return 'bg-secondary'
}

function formatDate(dateString) {
  if (!dateString) return 'N/A'
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  })
}

function goBack() {
  router.push(`/organization/${currentOrg.value?.id}/dashboard`)
}
</script>

<style scoped>
.nav-tabs .nav-link {
  color: var(--text-primary);
  border: none;
  border-bottom: 3px solid transparent;
  font-weight: 500;
  transition: all 0.3s ease;
}

.nav-tabs .nav-link:hover {
  border-bottom-color: var(--accent-primary);
}

.nav-tabs .nav-link.active {
  color: var(--accent-secondary);
  border-bottom-color: var(--accent-secondary);
  background: none;
  font-weight: 600;
}
</style>
