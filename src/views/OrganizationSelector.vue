<template>
  <div class="container py-5">
    <div class="row justify-content-center">
      <div class="col-12 col-lg-10">
        <div class="text-center mb-5">
          <h1 class="display-5 fw-bold mb-3">Select Organization</h1>
          <p class="text-muted">Choose an organization to manage or create a new one</p>
        </div>

        <div v-if="loading" class="text-center py-5">
          <div class="spinner-border text-primary" role="status">
            <span class="visually-hidden">Loading...</span>
          </div>
        </div>

        <div v-else>
          <div v-if="errorMessage" class="alert alert-danger" role="alert">
            {{ errorMessage }}
          </div>

          <div v-if="userOrganizations.length > 0" class="mb-5">
            <h3 class="mb-4">Your Organizations</h3>
            <div class="row g-4">
              <div
                v-for="org in userOrganizations"
                :key="org.id"
                class="col-12 col-md-6 col-lg-4"
              >
                <div
                  class="card h-100 shadow-sm org-card"
                  @click="selectOrganization(org.id)"
                  role="button"
                  tabindex="0"
                  @keypress.enter="selectOrganization(org.id)"
                >
                  <div class="card-body d-flex flex-column">
                    <div class="d-flex align-items-start mb-3">
                      <div class="org-icon me-3">
                        <i class="bi bi-building"></i>
                      </div>
                      <div class="flex-grow-1">
                        <h5 class="card-title mb-1">{{ org.name }}</h5>
                        <small class="text-muted">
                          Created {{ formatDate(org.created_at) }}
                        </small>
                      </div>
                    </div>
                    <div class="mt-auto">
                      <button class="btn btn-primary w-100">
                        <i class="bi bi-arrow-right-circle me-2"></i>
                        Open Dashboard
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <div v-else class="alert alert-info text-center py-5">
            <i class="bi bi-info-circle fs-1 mb-3 d-block"></i>
            <h4>No Organizations Yet</h4>
            <p class="mb-0">Create your first organization to get started</p>
          </div>

          <div class="card shadow-sm">
            <div class="card-body">
              <h4 class="card-title mb-3">
                <i class="bi bi-plus-circle me-2"></i>
                Create New Organization
              </h4>
              <form @submit.prevent="handleCreateOrganization">
                <div class="mb-3">
                  <label for="orgName" class="form-label">Organization Name</label>
                  <input
                    type="text"
                    id="orgName"
                    v-model="newOrgName"
                    class="form-control"
                    :class="{ 'is-invalid': errors.orgName }"
                    placeholder="e.g., St. Mary Church, ABC Language Center"
                    required
                  >
                  <div v-if="errors.orgName" class="invalid-feedback">
                    {{ errors.orgName }}
                  </div>
                </div>

                <div v-if="createErrorMessage" class="alert alert-danger" role="alert">
                  <strong>⚠️ Debug Information:</strong>
                  <pre style="white-space: pre-wrap; font-family: 'Courier New', monospace; font-size: 13px; margin-top: 10px; background-color: #f8f9fa; padding: 15px; border-radius: 5px; border-left: 4px solid #dc3545;">{{ createErrorMessage }}</pre>
                </div>

                <button
                  type="submit"
                  class="btn btn-success btn-lg w-100"
                  :disabled="creatingOrg"
                >
                  <span v-if="creatingOrg" class="spinner-border spinner-border-sm me-2"></span>
                  <i v-else class="bi bi-plus-lg me-2"></i>
                  {{ creatingOrg ? 'Creating...' : 'Create Organization' }}
                </button>
              </form>
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { useOrganization } from '../composables/useOrganization'

const router = useRouter()
const { user } = useAuth()
const orgComposable = useOrganization()

const userOrganizations = ref([])
const loading = ref(true)
const errorMessage = ref('')
const newOrgName = ref('')
const creatingOrg = ref(false)
const createErrorMessage = ref('')
const errors = ref({
  orgName: ''
})

onMounted(async () => {
  if (user.value) {
    await loadOrganizations()
  }
})

async function loadOrganizations() {
  loading.value = true
  errorMessage.value = ''

  const { data, error } = await orgComposable.fetchUserOrganizations(user.value.id)

  if (error) {
    errorMessage.value = 'Failed to load organizations. Please try again.'
    console.error('Error loading organizations:', error)
  } else {
    userOrganizations.value = data || []
  }

  loading.value = false
}

async function selectOrganization(orgId) {
  loading.value = true
  const result = await orgComposable.setCurrentOrganization(orgId, user.value.id)

  if (result.success) {
    router.push(`/organization/${orgId}/dashboard`)
  } else {
    errorMessage.value = 'Failed to select organization. Please try again.'
  }

  loading.value = false
}

function validateForm() {
  errors.value = {
    orgName: ''
  }

  if (!newOrgName.value.trim()) {
    errors.value.orgName = 'Organization name is required'
    return false
  }

  if (newOrgName.value.trim().length < 3) {
    errors.value.orgName = 'Organization name must be at least 3 characters'
    return false
  }

  return true
}

async function handleCreateOrganization() {
  createErrorMessage.value = ''

  if (!validateForm()) {
    return
  }

  creatingOrg.value = true

  const { data, error } = await orgComposable.createOrganization(
    newOrgName.value.trim(),
    user.value.id
  )

  creatingOrg.value = false

  if (error) {
    // 🐛 DEBUG MODE: Show detailed error
    createErrorMessage.value = `
🔴 DEBUG ERROR - Organization Creation Failed:

${error.message}

Timestamp: ${error.timestamp}

Check browser console for full error details.
    `.trim()
    
    console.error('💥 Full error object:', error.fullError)
    console.error('📋 Error details:', {
      message: error.message,
      timestamp: error.timestamp,
      fullError: error.fullError
    })
  } else if (data) {
    console.log('✅ Organization created successfully:', data)
    newOrgName.value = ''
    router.push(`/organization/${data.id}/dashboard`)
  }
}

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric'
  })
}
</script>

<style scoped>
.org-card {
  transition: transform 0.2s ease, box-shadow 0.2s ease;
  cursor: pointer;
}

.org-card:hover {
  transform: translateY(-5px);
  box-shadow: 0 0.5rem 1rem rgba(0, 0, 0, 0.15) !important;
}

.org-icon {
  width: 50px;
  height: 50px;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border-radius: 12px;
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  font-size: 1.5rem;
}

.card {
  border: 1px solid #e0e0e0;
  border-radius: 12px;
}

.btn-primary {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border: none;
  color: #FFFFFF !important;
}

.btn-primary:hover {
  background: linear-gradient(135deg, #5568d3 0%, #653a8b 100%);
  color: #FFFFFF !important;
}

.btn-primary i {
  color: #FFFFFF !important;
}

.btn-success {
  background: linear-gradient(135deg, #11998e 0%, #38ef7d 100%);
  border: none;
}

.btn-success:hover {
  background: linear-gradient(135deg, #0e8074 0%, #2dd46a 100%);
}
</style>
