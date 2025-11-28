<template>
  <div class="attendance">
    <div class="mb-3">
      <router-link to="/dashboard/classes" class="btn btn-sm btn-outline-secondary">
        &larr; Back to Classes
      </router-link>
    </div>

    <div class="card mb-4">
      <div class="card-body">
        <div class="d-flex justify-content-between align-items-center">
          <div>
            <h3 class="mb-0">{{ className }} - Attendance</h3>
          </div>
          <div>
            <label for="attendanceDate" class="form-label me-2 mb-0">Date:</label>
            <input
              type="date"
              id="attendanceDate"
              v-model="selectedDate"
              class="form-control d-inline-block"
              style="width: auto"
              @change="fetchAttendance"
            >
          </div>
        </div>
      </div>
    </div>

    <div v-if="loading" class="text-center py-5">
      <div class="spinner-border"></div>
    </div>

    <div v-else-if="students.length === 0" class="alert alert-info">
      No students in this class. Please add students first.
    </div>

    <div v-else>
      <div class="table-responsive">
        <table class="table table-striped">
          <thead>
            <tr>
              <th>Student Name</th>
              <th>Status</th>
              <th>Notes</th>
              <th>Commend</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="student in students" :key="student.id">
              <td>{{ student.full_name }}</td>
              <td>
                <select
                  v-model="attendanceData[student.id].status"
                  class="form-select form-select-sm"
                  :class="getStatusClass(attendanceData[student.id].status)"
                >
                  <option value="Present">Present</option>
                  <option value="Absent">Absent</option>
                  <option value="Late">Late</option>
                  <option value="Excused">Excused</option>
                </select>
              </td>
              <td>
                <input
                  type="text"
                  v-model="attendanceData[student.id].notes"
                  class="form-control form-control-sm"
                  placeholder="Optional notes"
                >
              </td>
              <td>
                <div class="form-check">
                  <input
                    type="checkbox"
                    :id="`commend-${student.id}`"
                    v-model="attendanceData[student.id].is_commended"
                    class="form-check-input"
                  >
                  <label :for="`commend-${student.id}`" class="form-check-label">
                    👍
                  </label>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="mt-4">
        <button
          @click="saveAttendance"
          class="btn btn-success me-2"
          :disabled="saving"
        >
          <span v-if="saving" class="spinner-border spinner-border-sm me-2"></span>
          {{ saving ? 'Saving...' : 'Save Attendance' }}
        </button>
        <button
          @click="markAllPresent"
          class="btn btn-outline-primary"
        >
          Mark All Present
        </button>
      </div>

      <div class="mt-4">
        <h5>Attendance History</h5>
        <div class="mb-3">
          <label for="filterMonth" class="form-label me-2">Filter by Month:</label>
          <input
            type="month"
            id="filterMonth"
            v-model="filterMonth"
            class="form-control d-inline-block"
            style="width: auto"
            @change="fetchAttendanceHistory"
          >
        </div>

        <div v-if="loadingHistory" class="text-center py-3">
          <div class="spinner-border spinner-border-sm"></div>
        </div>

        <div v-else-if="attendanceHistory.length === 0" class="alert alert-info">
          No attendance history for selected month
        </div>

        <div v-else class="table-responsive">
          <table class="table table-sm">
            <thead>
              <tr>
                <th>Date</th>
                <th>Student</th>
                <th>Status</th>
                <th>Notes</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="record in paginatedHistory" :key="record.id">
                <td>{{ formatDate(record.session_date) }}</td>
                <td>{{ getStudentName(record.student_id) }}</td>
                <td>
                  <span class="badge" :class="getStatusBadgeClass(record.status)">
                    {{ record.status }}
                  </span>
                  <span v-if="record.is_commended"> 👍</span>
                </td>
                <td>{{ record.notes || '-' }}</td>
              </tr>
            </tbody>
          </table>

          <nav v-if="historyTotalPages > 1">
            <ul class="pagination pagination-sm">
              <li v-for="page in historyTotalPages" :key="page" class="page-item" :class="{ active: historyPage === page }">
                <a class="page-link" @click.prevent="historyPage = page">{{ page }}</a>
              </li>
            </ul>
          </nav>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, reactive, computed, onMounted } from 'vue'
import { useRoute } from 'vue-router'
import { supabase } from '../../lib/supabase'
import { useOrganization } from '../../composables/useOrganization'

const route = useRoute()
const orgStore = useOrganization()
const classId = route.params.classId

const students = ref([])
const className = ref('')
const loading = ref(false)
const saving = ref(false)
const selectedDate = ref(new Date().toISOString().split('T')[0])

const attendanceData = reactive({})

const attendanceHistory = ref([])
const loadingHistory = ref(false)
const filterMonth = ref(new Date().toISOString().slice(0, 7))
const historyPage = ref(1)
const historyPerPage = 10

const historyTotalPages = computed(() => {
  return Math.ceil(attendanceHistory.value.length / historyPerPage)
})

const paginatedHistory = computed(() => {
  const start = (historyPage.value - 1) * historyPerPage
  return attendanceHistory.value.slice(start, start + historyPerPage)
})

function getStatusClass(status) {
  const classes = {
    'Present': 'border-success',
    'Absent': 'border-danger',
    'Late': 'border-warning',
    'Excused': 'border-info'
  }
  return classes[status] || ''
}

function getStatusBadgeClass(status) {
  const classes = {
    'Present': 'bg-success',
    'Absent': 'bg-danger',
    'Late': 'bg-warning',
    'Excused': 'bg-info'
  }
  return classes[status] || 'bg-secondary'
}

function getStudentName(studentId) {
  const student = students.value.find(s => s.id === studentId)
  return student?.full_name || 'Unknown'
}

function formatDate(dateString) {
  const date = new Date(dateString)
  return date.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' })
}

async function fetchClass() {
  const { data } = await supabase
    .from('classes')
    .select('name')
    .eq('id', classId)
    .single()

  if (data) {
    className.value = data.name
  }
}

async function fetchStudents() {
  loading.value = true

  const { data } = await supabase
    .from('students')
    .select('*')
    .eq('class_id', classId)
    .order('full_name')

  students.value = data || []

  students.value.forEach(student => {
    if (!attendanceData[student.id]) {
      attendanceData[student.id] = {
        status: 'Present',
        notes: '',
        is_commended: false
      }
    }
  })

  loading.value = false
}

async function fetchAttendance() {
  if (students.value.length === 0) return

  const { data } = await supabase
    .from('attendance_records')
    .select('*')
    .in('student_id', students.value.map(s => s.id))
    .eq('session_date', selectedDate.value)

  if (data && data.length > 0) {
    data.forEach(record => {
      attendanceData[record.student_id] = {
        status: record.status,
        notes: record.notes || '',
        is_commended: record.is_commended
      }
    })
  } else {
    students.value.forEach(student => {
      attendanceData[student.id] = {
        status: 'Present',
        notes: '',
        is_commended: false
      }
    })
  }
}

async function saveAttendance() {
  if (!orgStore.currentMember.value) {
    alert('Unable to determine your member ID')
    return
  }

  saving.value = true

  const records = students.value.map(student => ({
    student_id: student.id,
    session_date: selectedDate.value,
    status: attendanceData[student.id].status,
    notes: attendanceData[student.id].notes || null,
    is_commended: attendanceData[student.id].is_commended,
    marked_by_member_id: orgStore.currentMember.value.id
  }))

  const { error } = await supabase
    .from('attendance_records')
    .upsert(records, { onConflict: 'student_id,session_date' })

  saving.value = false

  if (error) {
    console.error('Error saving attendance:', error)
    alert('Failed to save attendance')
  } else {
    alert('Attendance saved successfully!')
    fetchAttendanceHistory()
  }
}

function markAllPresent() {
  students.value.forEach(student => {
    attendanceData[student.id].status = 'Present'
  })
}

async function fetchAttendanceHistory() {
  if (students.value.length === 0) return

  loadingHistory.value = true

  const [year, month] = filterMonth.value.split('-')
  const startDate = `${year}-${month}-01`
  const endDate = `${year}-${month}-31`

  const { data } = await supabase
    .from('attendance_records')
    .select('*')
    .in('student_id', students.value.map(s => s.id))
    .gte('session_date', startDate)
    .lte('session_date', endDate)
    .order('session_date', { ascending: false })

  attendanceHistory.value = data || []
  loadingHistory.value = false
}

onMounted(async () => {
  await fetchClass()
  await fetchStudents()
  await fetchAttendance()
  await fetchAttendanceHistory()
})
</script>

<style scoped>
.form-select-sm {
  width: auto;
  min-width: 120px;
}
</style>
