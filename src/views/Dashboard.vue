<template>
  <div class="dashboard">
    <div class="container-fluid">
      <div class="row">
        <nav class="col-md-3 col-lg-2 d-md-block sidebar">
          <div class="position-sticky pt-3">
            <ul class="nav flex-column">
              <li class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard`"
                  class="nav-link"
                  :class="{ active: isOverviewActive }"
                >
                  <i class="bi bi-speedometer2 me-2"></i>
                  Overview
                </router-link>
              </li>
              <li v-if="canManageOrg" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/roles`"
                  class="nav-link"
                  :class="{ active: isRolesActive }"
                >
                  <i class="bi bi-shield-check me-2"></i>
                  Roles
                </router-link>
              </li>
              <li v-if="!hasNoRole" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/classes`"
                  class="nav-link"
                  :class="{ active: isClassesActive }"
                >
                  <i class="bi bi-book me-2"></i>
                  Classes
                </router-link>
              </li>
              <li v-if="!hasNoRole" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/announcements`"
                  class="nav-link"
                  :class="{ active: isAnnouncementsActive }"
                >
                  <i class="bi bi-megaphone me-2"></i>
                  Announcements
                </router-link>
              </li>
              <li v-if="!hasNoRole" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/members`"
                  class="nav-link"
                  :class="{ active: isMembersActive }"
                >
                  <i class="bi bi-people me-2"></i>
                  Members
                </router-link>
              </li>
              <li v-if="canManageOrg" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/class-assignments`"
                  class="nav-link"
                  :class="{ active: isClassAssignmentsActive }"
                >
                  <i class="bi bi-person-lines-fill me-2"></i>
                  Class Assignments
                </router-link>
              </li>
              <li v-if="canManageOrg" class="nav-item">
                <router-link
                  :to="`/organization/${currentOrg?.id}/dashboard/settings`"
                  class="nav-link"
                  :class="{ active: isSettingsActive }"
                >
                  <i class="bi bi-gear me-2"></i>
                  Settings
                </router-link>
              </li>
            </ul>
          </div>
        </nav>

        <main class="col-md-9 ms-sm-auto col-lg-10 px-md-4">
          <div class="pt-3 pb-2 mb-3 border-bottom">
            <h1 class="h2">{{ pageTitle }}</h1>
            <p v-if="currentRole" class="text-muted">
              Role: {{ currentRole.name }} (Level {{ currentRole.level }})
            </p>
          </div>
          <router-view></router-view>
        </main>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { useOrganization } from '../composables/useOrganization'
import { supabase } from '../lib/supabase'

const route = useRoute()
const router = useRouter()
const { user } = useAuth()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg.value)
const currentMember = computed(() => orgComposable.currentMember.value)
const currentRole = computed(() => currentMember.value?.role)
const canManageOrg = computed(() => orgComposable.canManageOrg.value)

// Check if user has "No Role" (level = 0 or no role)
const hasNoRole = computed(() => {
  const roleLevel = currentRole.value?.level ?? 0
  return roleLevel === 0
})

// Computed properties for sidebar active states
const isOverviewActive = computed(() => {
  const path = route.path
  // Only active if it's exactly the dashboard route
  return path === `/organization/${route.params.id}/dashboard`
})

const isRolesActive = computed(() => route.path.includes('/dashboard/roles'))
const isClassesActive = computed(() => route.path.includes('/dashboard/classes'))
const isAnnouncementsActive = computed(() => route.path.includes('/dashboard/announcements'))
const isMembersActive = computed(() => route.path.includes('/dashboard/members'))
const isClassAssignmentsActive = computed(() => route.path.includes('/dashboard/class-assignments'))
const isSettingsActive = computed(() => route.path.includes('/settings'))

const pageTitle = computed(() => {
  const path = route.path
  if (path.includes('/roles')) return 'Roles'
  if (path.includes('/classes')) return 'Classes'
  if (path.includes('/members')) return 'Members'
  if (path.includes('/class-assignments')) return 'Class Assignments'
  if (path.includes('/announcements')) return 'Announcements'
  if (path.includes('/settings')) return 'Settings'
  return 'Dashboard Overview'
})

// Watch for route changes to ensure org is loaded
watch(() => route.params.id, async (newOrgId) => {
  if (newOrgId && newOrgId !== 'undefined' && user.value) {
    // If org not loaded or different org, load it
    if (!currentOrg.value || currentOrg.value.id !== newOrgId) {
      await orgComposable.setCurrentOrganization(newOrgId, user.value.id)
    }
  }
}, { immediate: true })

// Watch for route changes and redirect if user tries to access restricted pages
watch(() => route.path, () => {
  // Only check if org and role data are loaded
  if (currentOrg.value && currentRole.value) {
    checkRoutePermissions()
  }
})

// Watch for role changes
watch(() => currentRole.value, (newRole) => {
  if (newRole) {
    console.log('Role data loaded, checking permissions')
    checkRoutePermissions()
  }
})

onMounted(async () => {
  const orgId = route.params.id
  
  // Check if org ID is valid
  if (!orgId || orgId === 'undefined') {
    console.error('Invalid organization ID:', orgId)
    router.push('/select-organization')
    return
  }

  // Check if user is still a member of this organization
  if (user.value) {
    const { data: memberData, error: memberError } = await supabase
      .from('members')
      .select('id, role_id')
      .eq('org_id', orgId)
      .eq('user_id', user.value.id)
      .single()

    // If user is not a member anymore, redirect to select organization
    if (memberError || !memberData) {
      console.warn('You are no longer a member of this organization')
      alert('You are no longer a member of this organization.')
      orgComposable.clearOrganization()
      router.push('/select-organization')
      return
    }
  }

  // Load organization if not already loaded
  if (user.value && !currentOrg.value) {
    await orgComposable.setCurrentOrganization(orgId, user.value.id)
  }
  
  // Debug log
  console.log('Dashboard mounted:', {
    orgId,
    currentOrg: currentOrg.value,
    currentMember: currentMember.value,
    currentRole: currentRole.value
  })

  // Check route permissions if role is loaded
  if (currentRole.value) {
    checkRoutePermissions()
  }
})

// Check if current route is allowed for user's role
function checkRoutePermissions() {
  // Don't check if role not loaded yet
  if (!currentRole.value) {
    console.log('Waiting for role data before checking permissions')
    return
  }

  const currentPath = route.path
  const roleLevel = currentRole.value.level

  console.log('🔒 Checking route permissions:', {
    path: currentPath,
    roleLevel,
    roleName: currentRole.value.name
  })

  // No Role (level 0) - Only Overview
  if (roleLevel === 0) {
    const restrictedPaths = ['/classes', '/announcements', '/members', '/roles', '/settings', '/class-assignments']
    if (restrictedPaths.some(path => currentPath.includes(path))) {
      console.warn('⛔ No Role trying to access restricted page')
      router.push(`/organization/${route.params.id}/dashboard`)
      return
    }
  }

  // Member/Leader (level < 1000) - Cannot access admin pages
  if (roleLevel > 0 && roleLevel < 1000) {
    const adminOnlyPaths = ['/roles', '/settings', '/class-assignments']
    if (adminOnlyPaths.some(path => currentPath.includes(path))) {
      console.warn('⛔ Non-admin trying to access admin page')
      router.push(`/organization/${route.params.id}/dashboard`)
      return
    }
  }
}

</script>

<style scoped>
.dashboard {
  min-height: 100vh;
}

.sidebar {
  position: sticky;
  top: 0;
  height: 100vh;
  padding-top: 0;
  overflow-x: hidden;
  overflow-y: auto;
  background-color: #f8f9fa;
}

.sidebar .nav-link {
  color: #495057;
  font-weight: 500;
  padding: 0.75rem 1rem;
  margin-bottom: 0.25rem;
  border-radius: 0.375rem;
  border-left: 3px solid transparent;
  transition: all 0.2s ease-in-out;
}

.sidebar .nav-link:hover:not(.active) {
  background-color: rgba(255, 193, 7, 0.1);
  border-left-color: #ffc107;
  padding-left: calc(1rem - 3px);
}

.sidebar .nav-link.active {
  background-color: rgba(78, 31, 0, 0.1); /* Nâu nhạt thay vì xanh */
  color: #4E1F00 !important; /* Text màu nâu đậm */
  font-weight: 600;
  border-left-color: #74512D; 
  padding-left: calc(1rem - 3px);
}

.sidebar .nav-link i {
  width: 20px;
}

/* Override router-link default active class */
.sidebar .nav-link.router-link-active:not(.active) {
  background-color: transparent;
  color: #495057;
}

@media (max-width: 767px) {
  .sidebar {
    position: relative;
    height: auto;
  }
}
</style>
