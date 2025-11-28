<template>
  <div class="container-fluid px-4">
    <div class="row justify-content-center">
      <div class="col-12 col-sm-10 col-md-8 col-lg-6 col-xl-5">
        <div class="card shadow-sm mt-5">
          <div class="card-body p-4">
            <h2 class="card-title text-center mb-4">Sign In</h2>

            <form @submit.prevent="handleLogin">
              <div class="mb-3">
                <label for="email" class="form-label">Email Address</label>
                <input
                  type="email"
                  id="email"
                  v-model="email"
                  class="form-control"
                  :class="{ 'is-invalid': errors.email }"
                  placeholder="Enter your email"
                  required
                >
                <div v-if="errors.email" class="invalid-feedback">
                  {{ errors.email }}
                </div>
              </div>

              <div class="mb-3">
                <label for="password" class="form-label">Password</label>
                <input
                  type="password"
                  id="password"
                  v-model="password"
                  class="form-control"
                  :class="{ 'is-invalid': errors.password }"
                  placeholder="Enter your password"
                  required
                >
                <div v-if="errors.password" class="invalid-feedback">
                  {{ errors.password }}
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
                {{ loading ? 'Signing In...' : 'Sign In' }}
              </button>

              <p class="text-center mb-0">
                Don't have an account?
                <router-link to="/register">Create Account</router-link>
              </p>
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
const { signIn } = useAuth()
const orgStore = useOrganization()

const email = ref('')
const password = ref('')
const loading = ref(false)
const errorMessage = ref('')

const errors = ref({
  email: '',
  password: ''
})

function validateForm() {
  errors.value = {
    email: '',
    password: ''
  }

  let isValid = true

  if (!email.value.trim()) {
    errors.value.email = 'Email is required'
    isValid = false
  }

  if (!password.value) {
    errors.value.password = 'Password is required'
    isValid = false
  }

  return isValid
}

async function handleLogin() {
  errorMessage.value = ''

  if (!validateForm()) {
    return
  }

  loading.value = true

  const { data, error } = await signIn(email.value, password.value)

  if (error) {
    loading.value = false
    errorMessage.value = error.message
    return
  }

  if (data.user) {
    const { data: orgs } = await orgStore.fetchUserOrganizations(data.user.id)

    if (orgs && orgs.length > 0) {
      router.push('/dashboard')
    } else {
      router.push('/create-organization')
    }
  }

  loading.value = false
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
