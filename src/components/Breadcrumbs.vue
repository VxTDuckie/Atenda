<template>
  <nav aria-label="breadcrumb" v-if="breadcrumbs.length > 0" class="breadcrumb-container">
    <div class="container-fluid px-4">
      <ol class="breadcrumb mb-0">
        <li
          v-for="(crumb, index) in breadcrumbs"
          :key="index"
          class="breadcrumb-item"
          :class="{ active: index === breadcrumbs.length - 1 }"
        >
          <router-link
            v-if="crumb.to && index !== breadcrumbs.length - 1"
            :to="crumb.to"
          >
            {{ crumb.label }}
          </router-link>
          <span v-else>{{ crumb.label }}</span>
        </li>
      </ol>
    </div>
  </nav>
</template>

<script setup>
import { computed, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useOrganization } from '../composables/useOrganization'

const route = useRoute()
const orgComposable = useOrganization()

const currentOrg = computed(() => orgComposable.currentOrg.value)

// Watch currentOrg to trigger breadcrumb update
watch(currentOrg, (newOrg) => {
  console.log('🍞 Breadcrumbs - Organization updated:', newOrg)
}, { deep: true })

const breadcrumbs = computed(() => {
  const crumbs = []
  const path = route.path
  const params = route.params

  console.log('🍞 Breadcrumbs - path:', path)
  console.log('🍞 Breadcrumbs - currentOrg:', currentOrg.value)

  crumbs.push({
    label: 'Home',
    to: '/'
  })

  if (path.includes('/organization/')) {
    // Extract org ID from path
    const orgId = params.id || path.split('/organization/')[1]?.split('/')[0]
    
    // Only proceed if we have currentOrg loaded
    if (!currentOrg.value || currentOrg.value.id !== orgId) {
      // Return early with just Home breadcrumb if org not loaded
      return crumbs
    }

    // Add organization breadcrumb
    crumbs.push({
      label: currentOrg.value.name,
      to: `/organization/${currentOrg.value.id}/dashboard`
    })
      
    if (path.includes('/dashboard')) {
      // Only add "Dashboard" breadcrumb if we're not already on a specific dashboard page
      if (path === `/organization/${currentOrg.value.id}/dashboard`) {
        crumbs.push({
          label: 'Dashboard',
          to: null
        })
      } else if (path.includes('/classes') && !path.includes('/students') && !path.includes('/attendance')) {
        crumbs.push({
          label: 'Classes',
          to: `/organization/${currentOrg.value.id}/dashboard/classes`
        })
      } else if (path.includes('/members')) {
        crumbs.push({
          label: 'Members',
          to: `/organization/${currentOrg.value.id}/dashboard/members`
        })
      } else if (path.includes('/announcements')) {
        crumbs.push({
          label: 'Announcements',
          to: `/organization/${currentOrg.value.id}/dashboard/announcements`
        })
      } else if (path.includes('/roles')) {
        crumbs.push({
          label: 'Roles',
          to: `/organization/${currentOrg.value.id}/dashboard/roles`
        })
      } else if (path.includes('/students')) {
        crumbs.push({
          label: 'Classes',
          to: `/organization/${currentOrg.value.id}/dashboard/classes`
        })
        if (params.classId) {
          crumbs.push({
            label: `Class ${params.classId}`,
            to: `/organization/${currentOrg.value.id}/dashboard/classes/${params.classId}/students`
          })
        }
        crumbs.push({
          label: 'Students',
          to: null
        })
      } else if (path.includes('/attendance')) {
        crumbs.push({
          label: 'Classes',
          to: `/organization/${currentOrg.value.id}/dashboard/classes`
        })
        if (params.classId) {
          crumbs.push({
            label: `Class ${params.classId}`,
            to: `/organization/${currentOrg.value.id}/dashboard/classes/${params.classId}/students`
          })
        }
        crumbs.push({
          label: 'Attendance',
          to: null
        })
      }
    } else if (path.includes('/settings')) {
      crumbs.push({
        label: 'Settings',
        to: null
      })
    }
  } else if (path.includes('/select-organization')) {
    crumbs.push({
      label: 'Select Organization',
      to: null
    })
  } else if (path.includes('/news')) {
    crumbs.push({
      label: 'News',
      to: null
    })
  } else if (path.includes('/about')) {
    crumbs.push({
      label: 'About',
      to: null
    })
  } else if (path.includes('/test-supabase')) {
    crumbs.push({
      label: 'Database Test',
      to: null
    })
  }

  return crumbs
})
</script>

<style scoped>
.breadcrumb-container {
  background-color: var(--bg-primary);
  border-bottom: 1px solid rgba(254, 186, 23, 0.2);
  padding: 0.75rem 0;
}
</style>
