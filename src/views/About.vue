<template>
  <div class="container-fluid px-4">
    <div class="row justify-content-center">
      <div class="col-12 col-lg-8 col-xl-6">
        <h1 class="text-center my-4">About Atenda</h1>

        <!-- Success Message -->
        <transition name="fade">
          <div v-if="showSuccessMessage" class="alert alert-success alert-dismissible fade show" role="alert">
            <div class="d-flex align-items-center">
              <i class="bi bi-check-circle-fill me-3" style="font-size: 1.5rem;"></i>
              <div>
                <h5 class="alert-heading mb-1">Thank you!</h5>
                <p class="mb-0">We have recorded your response.</p>
              </div>
            </div>
            <button type="button" class="btn-close" @click="showSuccessMessage = false" aria-label="Close"></button>
          </div>
        </transition>

        <div class="card shadow-sm mb-4">
          <div class="card-body">
            <p class="lead">
              Atenda is a cutting-edge multi-tenant attendance management and community platform designed to
              empower organizations such as churches, clubs, language centers, and educational institutions.
              Our platform combines powerful attendance tracking capabilities with integrated community features,
              enabling organizations to manage classes, monitor student participation, and foster engagement
              through announcements, polls, and social interactions. With hierarchical role-based access control,
              Atenda ensures that every user has the right level of access while maintaining data security and
              organizational privacy.
            </p>
          </div>
        </div>

        <div class="card shadow-sm mb-4">
          <div class="card-body">
            <h5 class="card-title mb-3">Personalization</h5>
            <div class="mb-3">
              <label for="firstName" class="form-label">First Name</label>
              <input
                type="text"
                id="firstName"
                v-model="firstName"
                class="form-control"
                placeholder="Enter your first name"
              >
            </div>
            <div class="mb-3">
              <label for="lastName" class="form-label">Last Name</label>
              <input
                type="text"
                id="lastName"
                v-model="lastName"
                class="form-control"
                placeholder="Enter your last name"
              >
            </div>

            <div v-if="firstName || lastName" class="alert alert-success mt-3" role="alert">
              <strong>Welcome, {{ displayName }}!</strong>
            </div>
          </div>
        </div>

        <div class="card shadow-sm mb-4">
          <div class="card-body">
            <h5 class="card-title mb-3">Choose Your Preference</h5>
            <div class="form-check mb-2">
              <input
                class="form-check-input"
                type="radio"
                name="sceneryChoice"
                id="mountainRadio"
                value="mountain"
                v-model="sceneryChoice"
              >
              <label class="form-check-label" for="mountainRadio">
                Mountain
              </label>
            </div>
            <div class="form-check mb-3">
              <input
                class="form-check-input"
                type="radio"
                name="sceneryChoice"
                id="oceanRadio"
                value="ocean"
                v-model="sceneryChoice"
              >
              <label class="form-check-label" for="oceanRadio">
                Ocean
              </label>
            </div>

            <div v-if="sceneryChoice" class="mt-4">
              <img
                :src="sceneryImage"
                :alt="sceneryChoice"
                class="img-fluid rounded shadow"
              >
              <p class="text-center mt-2 text-muted">
                You selected: <strong>{{ sceneryChoice.charAt(0).toUpperCase() + sceneryChoice.slice(1) }}</strong>
              </p>
            </div>
          </div>
        </div>

        <div class="text-center my-4">
          <button @click="handleSubmit" class="btn btn-primary">Submit</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed } from 'vue'

const firstName = ref('')
const lastName = ref('')
const sceneryChoice = ref('')
const showSuccessMessage = ref(false)

const displayName = computed(() => {
  if (firstName.value && lastName.value) {
    return `${firstName.value} ${lastName.value}`
  } else if (firstName.value) {
    return firstName.value
  } else if (lastName.value) {
    return lastName.value
  }
  return 'Guest'
})

const sceneryImage = computed(() => {
  if (sceneryChoice.value === 'mountain') {
    return 'https://images.pexels.com/photos/933054/pexels-photo-933054.jpeg?auto=compress&cs=tinysrgb&w=800'
  } else if (sceneryChoice.value === 'ocean') {
    return 'https://images.pexels.com/photos/1533720/pexels-photo-1533720.jpeg?auto=compress&cs=tinysrgb&w=800'
  }
  return ''
})

function handleSubmit() {
  showSuccessMessage.value = true
  
  // Auto-hide after 5 seconds
  setTimeout(() => {
    showSuccessMessage.value = false
  }, 5000)
  
  // Scroll to top to see the message
  window.scrollTo({ top: 0, behavior: 'smooth' })
}
</script>

<style scoped>
img {
  max-height: 400px;
  object-fit: cover;
  width: 100%;
}

@media (max-width: 767px) {
  img {
    max-height: 250px;
  }
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.5s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

.alert-success {
  border-left: 4px solid #198754;
  background-color: #d1e7dd;
  border-color: #badbcc;
}

.alert-success .bi-check-circle-fill {
  color: #198754;
}
</style>
