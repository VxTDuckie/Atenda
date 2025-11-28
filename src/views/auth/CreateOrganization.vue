<template>
  <div class="container-fluid px-4">
    <div class="row justify-content-center">
      <div class="col-12 col-sm-10 col-md-8 col-lg-6 col-xl-5">
        <div class="card shadow-sm mt-5">
          <div class="card-body p-4">
            <h2 class="card-title text-center mb-4">Create Your Organization</h2>
            <p class="text-muted text-center mb-4">
              Set up your organization to start managing classes and attendance
            </p>

            <form @submit.prevent="handleCreateOrganization">
              <div class="mb-3">
                <label for="orgName" class="form-label">Organization Name</label>
                <input
                  type="text"
                  id="orgName"
                  v-model="orgName"
                  class="form-control"
                  :class="{ 'is-invalid': errors.orgName }"
                  placeholder="e.g., St. Mary Church, ABC Language Center"
                  required
                >
                <div v-if="errors.orgName" class="invalid-feedback">
                  {{ errors.orgName }}
                </div>
                <div class="form-text">
                  This will be the name displayed to all members of your organization
                </div>
              </div>

              <div v-if="errorMessage" class="alert alert-danger" role="alert">
                {{ errorMessage }}
              </div>

              <button
                type="submit"
                class="btn btn-primary w-100 mb-3"
                :disabled="loading"
              >
                <span v-if="loading" class="spinner-border spinner-border-sm me-2"></span>
                {{ loading ? 'Creating...' : 'Create Organization' }}
              </button>
            </form>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from '../../composables/useAuth'
import { useOrganization } from '../../composables/useOrganization'

const router = useRouter()
const { user } = useAuth()
const orgStore = useOrganization()

const orgName = ref('')
const loading = ref(false)
const errorMessage = ref('')

const errors = ref({
  orgName: ''
})

function validateForm() {
  errors.value = {
    orgName: ''
  }

  if (!orgName.value.trim()) {
    errors.value.orgName = 'Organization name is required'
    return false
  }

  if (orgName.value.trim().length < 3) {
    errors.value.orgName = 'Organization name must be at least 3 characters'
    return false
  }

  return true
}

async function handleCreateOrganization() {
  errorMessage.value = ''

  if (!validateForm()) {
    return
  }

  if (!user.value) {
    errorMessage.value = 'You must be logged in to create an organization'
    return
  }

  loading.value = true

  const { data, error } = await orgStore.createOrganization(
    orgName.value.trim(),
    user.value.id
  )

  loading.value = false

  if (error) {
    errorMessage.value = 'Failed to create organization. Please try again.'
    console.error(error)
  } else if (data) {
    router.push('/dashboard')
  }
}
</script>

<style scoped>
.card {
  margin-top: 2rem;
}

@media (max-width: 576px) {
  .card {
    margin-top: 1rem;
  }
}
</style>
