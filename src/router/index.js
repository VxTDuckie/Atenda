import { createRouter, createWebHistory } from 'vue-router'
import { useAuth } from '../composables/useAuth' // For route protection
import Home from '../views/Home.vue'
import News from '../views/News.vue'
import About from '../views/About.vue'
import Register from '../views/auth/Register.vue'
import Login from '../views/auth/Login.vue'
import CreateOrganization from '../views/auth/CreateOrganization.vue'
import OrganizationSelector from '../views/OrganizationSelector.vue'
import OrganizationSettings from '../views/OrganizationSettings.vue'
import Dashboard from '../views/Dashboard.vue'
import Overview from '../views/dashboard/Overview.vue'
import Roles from '../views/dashboard/Roles.vue'
import Classes from '../views/dashboard/Classes.vue'
import Members from '../views/dashboard/Members.vue'
import Students from '../views/dashboard/Students.vue'
import Attendance from '../views/dashboard/Attendance.vue'
import Announcements from '../views/dashboard/Announcements.vue'
import ClassAssignments from '../views/dashboard/ClassAssignments.vue'

const routes = [
  {
    path: '/',
    name: 'Home',
    component: Home
  },
  {
    path: '/news',
    name: 'News',
    component: News
  },
  {
    path: '/about',
    name: 'About',
    component: About
  },
  {
    path: '/register',
    name: 'Register',
    component: Register,
    meta: { requiresGuest: true }
  },
  {
    path: '/login',
    name: 'Login',
    component: Login,
    meta: { requiresGuest: true }
  },
  {
    path: '/create-organization',
    name: 'CreateOrganization',
    component: CreateOrganization,
    meta: { requiresAuth: true }
  },
  {
    path: '/select-organization',
    name: 'OrganizationSelector',
    component: OrganizationSelector,
    meta: { requiresAuth: true }
  },
  {
    path: '/organization/:id/dashboard',
    component: Dashboard,
    meta: { requiresAuth: true, requiresOrg: true },
    children: [
      {
        path: '',
        name: 'OrganizationDashboard',
        component: Overview
      },
      {
        path: 'roles',
        name: 'OrganizationRoles',
        component: Roles
      },
      {
        path: 'classes',
        name: 'OrganizationClasses',
        component: Classes
      },
      {
        path: 'members',
        name: 'OrganizationMembers',
        component: Members
      },
      {
        path: 'class-assignments',
        name: 'OrganizationClassAssignments',
        component: ClassAssignments
      },
      {
        path: 'classes/:classId/students',
        name: 'OrganizationStudents',
        component: Students
      },
      {
        path: 'classes/:classId/attendance',
        name: 'OrganizationAttendance',
        component: Attendance
      },
      {
        path: 'announcements',
        name: 'OrganizationAnnouncements',
        component: Announcements
      },
      {
        path: 'settings',
        name: 'OrganizationSettings',
        component: OrganizationSettings
      }
    ]
  },
  {
    path: '/dashboard',
    redirect: '/select-organization'
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

// Route guards
router.beforeEach(async (to, _from, next) => {
  const { user, loading, getSession } = useAuth()

  if (loading.value) {
    await getSession()
  }

  const requiresAuth = to.matched.some(record => record.meta.requiresAuth)
  const requiresGuest = to.matched.some(record => record.meta.requiresGuest)

  if (requiresAuth && !user.value) {
    next('/login') // Redirect to login if not authenticated
  } else if (requiresGuest && user.value) {
    next('/select-organization')
  } else {
    next()
  }
})


export default router
