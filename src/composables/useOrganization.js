import { ref, computed } from 'vue'
import { supabase } from '../lib/supabase'
import { useAuth } from './useAuth.js'

const currentOrg = ref(null)                 
const currentMember = ref(null)
const userOrganizations = ref([])
const loading = ref(false)


// Organization management
export function useOrganization() {
  const { user } = useAuth()
  const currentRole = computed(() => currentMember.value?.role)
  const roleLevel = computed(() => currentRole.value?.level || 0)

  const canCreateClass = computed(() => roleLevel.value >= 1000) // Only Admin/Owner
  const canManageOrg = computed(() => roleLevel.value >= 1000)
  const canCreatePost = computed(() => roleLevel.value >= 1000) // Only Admin/Owner




  async function fetchUserOrganizations(userId) {
    try {
      loading.value = true
      const { data, error } = await supabase
        .from('members')
        .select('org_id, organizations(*)')
        .eq('user_id', userId)

      if (error) throw error

      userOrganizations.value = data?.map((m) => m.organizations) || []

      if (userOrganizations.value.length > 0 && !currentOrg.value) {
        await setCurrentOrganization(userOrganizations.value[0].id, userId)
      }

      return { data: userOrganizations.value, error: null }
    } catch (error) {
      console.error('Error fetching organizations:', error)
      return { data: null, error }
    } finally {
      loading.value = false
    }
  }

  async function setCurrentOrganization(orgId, userId) { // Set active org and fetch member data
    try {
      loading.value = true

      const { data: orgData } = await supabase
        .from('organizations')
        .select('*')
        .eq('id', orgId)
        .single()

      currentOrg.value = orgData

      const { data: memberData } = await supabase
        .from('members')
        .select('*, role:roles(*)')
        .eq('user_id', userId)
        .eq('org_id', orgId)
        .single()

      currentMember.value = memberData

      return { success: true }
    } catch (error) {
      console.error('Error setting current organization:', error)
      return { success: false }
    } finally {
      loading.value = false
    }
  }

  async function createOrganization(name) {
  try {
    loading.value = true

    // Get the current user
    const { data: { user: supabaseUser }, error: authError } = await supabase.auth.getUser()
    
    if (authError || !supabaseUser) {
      console.error('Supabase auth error:', authError)
      throw new Error("User not authenticated. Please log in again.")
    }

    const currentUserId = supabaseUser.id
    
    console.log('Creating organization via RPC:', { name, userId: currentUserId })

    // Call database function to bypass RLS
    const { data, error: rpcError } = await supabase.rpc(
      'create_organization_with_owner',
      { 
        p_org_name: name, 
        p_owner_user_id: currentUserId 
      }
    )

    if (rpcError) {
      console.error('RPC function failed:', rpcError)
      throw new Error(`[RPC_FAILED] Code: ${rpcError.code}, Message: ${rpcError.message}`)
    }

    // Get first element if data is array
    const orgData = Array.isArray(data) ? data[0] : data

    console.log('Organization created:', orgData)

    // Reload user orgs and set current
    await fetchUserOrganizations(currentUserId)
    await setCurrentOrganization(orgData.org_id, currentUserId)

    return { data: { id: orgData.org_id, name: orgData.org_name }, error: null }
  } catch (error) {
    console.error('Error creating organization:', error)
    return { data: null, error }
  } finally {
    loading.value = false
  }
}

  function clearOrganization() {
    currentOrg.value = null
    currentMember.value = null
    userOrganizations.value = []
  }

  return {
    currentOrg,
    currentMember,
    currentRole,
    userOrganizations,
    loading,
    roleLevel,
    canCreateClass,
    canManageOrg,
    canCreatePost,
    fetchUserOrganizations,
    setCurrentOrganization,
    createOrganization,
    clearOrganization
  }
}
