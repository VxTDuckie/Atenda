<template>
  <div id="app">
    <nav class="navbar navbar-expand-lg">
      <div class="container-fluid px-4">
        <router-link to="/" class="navbar-brand">Atenda</router-link>
        <button
          class="navbar-toggler"
          type="button"
          data-bs-toggle="collapse"
          data-bs-target="#navbarNav"
          aria-controls="navbarNav"
          aria-expanded="false"
          aria-label="Toggle navigation"
        >
          <span class="navbar-toggler-icon"></span>
        </button>
        <div class="collapse navbar-collapse" id="navbarNav">
          <ul class="navbar-nav ms-auto align-items-center">
            <li class="nav-item">
              <router-link to="/" class="nav-link" :class="{ active: $route.path === '/' }">
                Home
              </router-link>
            </li>
            <li class="nav-item">
              <router-link to="/news" class="nav-link" :class="{ active: $route.path === '/news' }">
                News
              </router-link>
            </li>
            <li class="nav-item">
              <router-link to="/about" class="nav-link" :class="{ active: $route.path === '/about' }">
                About
              </router-link>
            </li>
            <li v-if="isAuthenticated" class="nav-item">
              <router-link
                to="/select-organization"
                class="nav-link"
                :class="{ active: $route.path.includes('/organization') || $route.path.includes('/select-organization') }"
              >
                Organization
              </router-link>
            </li>
            <li v-if="!isAuthenticated" class="nav-item">
              <router-link to="/login" class="nav-link" :class="{ active: $route.path === '/login' }">
                Login
              </router-link>
            </li>
            <li v-if="!isAuthenticated" class="nav-item">
              <router-link to="/register" class="btn btn-primary ms-2">
                Get Started
              </router-link>
            </li>
            <li v-if="isAuthenticated" class="nav-item dropdown user-dropdown-container">
              <a
                class="nav-link p-0"
                href="#"
                role="button"
                @click.prevent="toggleUserDropdown"
                aria-expanded="false"
              >
                <div class="user-icon">
                  <i class="bi bi-person-fill"></i>
                </div>
              </a>
              <ul class="dropdown-menu dropdown-menu-end" :class="{ show: showUserDropdown }">
                <li class="px-3 py-2 border-bottom">
                  <small class="text-muted">Signed in as</small>
                  <div class="fw-bold">{{ user?.email }}</div>
                </li>
                <li>
                  <a class="dropdown-item" href="#" @click.prevent="handleLogout">
                    <i class="bi bi-box-arrow-right me-2"></i>
                    Logout
                  </a>
                </li>
              </ul>
            </li>
          </ul>
        </div>
      </div>
    </nav>

    <Breadcrumbs />

    <main>
      <router-view></router-view>
    </main>

    <footer>
      <div class="container-fluid px-4">
        <div class="row align-items-center">
          <div class="col-12 col-md-6 mb-3 mb-md-0">
            <h5>About Atenda</h5>
            <p class="mb-0">
              Atenda is a comprehensive attendance management and community platform designed to help
              organizations manage classes, track student attendance, and foster community engagement
              through announcements and interactive features.
            </p>
          </div>
          <div class="col-12 col-md-6 text-center text-md-end">
            <div class="footer-logo">
              <h2 class="mb-2">Atenda</h2>
              <small>&copy; 2025 Atenda. All rights reserved.</small>
            </div>
          </div>
        </div>
      </div>
    </footer>
  </div>
</template>

<script setup>
import { onMounted, computed, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from './composables/useAuth'
import { useOrganization } from './composables/useOrganization'
import Breadcrumbs from './components/Breadcrumbs.vue'

const router = useRouter()
const { user, isAuthenticated, getSession, signOut } = useAuth()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg)
const showUserDropdown = ref(false)

function toggleUserDropdown() {
  showUserDropdown.value = !showUserDropdown.value
}

function closeDropdown() {
  showUserDropdown.value = false
}

async function handleLogout() {
  await signOut()
  orgComposable.clearOrganization()
  closeDropdown()
  router.push('/login')
}

onMounted(() => {
  getSession()
  
  // Close dropdown when clicking outside
  document.addEventListener('click', (e) => {
    const dropdown = document.querySelector('.user-dropdown-container')
    if (dropdown && !dropdown.contains(e.target)) {
      closeDropdown()
    }
  })
})
</script>

<style>
main {
  flex: 1;
  padding: 0;
  min-height: calc(100vh - 400px);
}

.footer-logo h2 {
  color: var(--accent-primary);
  font-weight: 700;
  letter-spacing: 1px;
}

.footer-logo p,
.footer-logo small {
  color: var(--text-light);
  opacity: 0.9;
}

/* User dropdown styles */
.user-dropdown-container {
  position: relative;
}

.user-dropdown-container .nav-link {
  cursor: pointer;
  transition: opacity 0.2s;
  display: flex;
  justify-content: center;
  align-items: center;
}

.user-dropdown-container .nav-link:hover {
  opacity: 0.8;
}

.user-dropdown-container .dropdown-menu {
  position: absolute;
  right: 0;
  margin-top: 0.5rem;
}

.user-dropdown-container .dropdown-menu.show {
  display: block;
}

/* Fix user icon alignment in mobile */
@media (max-width: 991px) {
  .navbar-collapse {
    border-bottom: 1px solid rgba(255, 255, 255, 0.1);
  }
  
  .user-dropdown-container {
    display: flex;
    justify-content: center;
    width: 100%;
    margin-top: 0.5rem;
  }
  
  .user-dropdown-container .nav-link {
    display: inline-flex;
    margin: 0 auto;
  }
  
  .user-dropdown-container .dropdown-menu {
    left: 50%;
    right: auto;
    transform: translateX(-50%);
  }
}
</style>
