<template>
  <div class="container-fluid px-4">
    <div class="row">
      <div class="col-12">
        <h1 class="text-center my-4">Latest News</h1>

        <div class="card mb-4">
          <div class="card-body">
            <div class="row g-3">
              <div class="col-12 col-md-6 col-lg-3">
                <label for="searchDate" class="form-label">Search by Date</label>
                <input
                  type="text"
                  id="searchDate"
                  v-model="searchDate"
                  class="form-control"
                  placeholder="YYYY-MM-DD"
                >
              </div>
              <div class="col-12 col-md-6 col-lg-3">
                <label for="searchTitle" class="form-label">Search by Title</label>
                <input
                  type="text"
                  id="searchTitle"
                  v-model="searchTitle"
                  class="form-control"
                  placeholder="Enter title..."
                >
              </div>
              <div class="col-12 col-md-6 col-lg-3">
                <label for="searchContent" class="form-label">Search by Content</label>
                <input
                  type="text"
                  id="searchContent"
                  v-model="searchContent"
                  class="form-control"
                  placeholder="Enter content..."
                >
              </div>
              <div class="col-12 col-md-6 col-lg-3">
                <label for="searchCategory" class="form-label">Search by Category</label>
                <input
                  type="text"
                  id="searchCategory"
                  v-model="searchCategory"
                  class="form-control"
                  placeholder="Enter category..."
                >
              </div>
            </div>
            <div class="mt-3 text-end">
              <button @click="clearFilters" class="btn btn-secondary">Clear Filters</button>
            </div>
          </div>
        </div>

        <div class="row">
          <div v-if="paginatedNews.length === 0" class="col-12">
            <div class="alert alert-info text-center">
              No news items found matching your search criteria.
            </div>
          </div>
          <div
            v-for="newsItem in paginatedNews"
            :key="newsItem.id"
            class="col-12 col-md-6 col-lg-4 mb-4"
          >
            <div class="card h-100 shadow-sm">
              <div class="card-body">
                <div class="d-flex justify-content-between align-items-start mb-2">
                  <span class="badge bg-primary">{{ newsItem.category }}</span>
                  <small class="text-muted">{{ newsItem.date }}</small>
                </div>
                <h5 class="card-title">{{ newsItem.title }}</h5>
                <p class="card-text">{{ newsItem.content }}</p>
              </div>
            </div>
          </div>
        </div>

        <nav aria-label="News pagination" v-if="totalPages > 1">
          <ul class="pagination justify-content-center">
            <li class="page-item" :class="{ disabled: currentPage === 1 }">
              <a class="page-link" href="#" @click.prevent="currentPage = currentPage - 1" aria-label="Previous">
                <span aria-hidden="true">&laquo;</span>
              </a>
            </li>
            <li
              v-for="page in totalPages"
              :key="page"
              class="page-item"
              :class="{ active: currentPage === page }"
            >
              <a class="page-link" href="#" @click.prevent="currentPage = page">
                {{ page }}
              </a>
            </li>
            <li class="page-item" :class="{ disabled: currentPage === totalPages }">
              <a class="page-link" href="#" @click.prevent="currentPage = currentPage + 1" aria-label="Next">
                <span aria-hidden="true">&raquo;</span>
              </a>
            </li>
          </ul>
        </nav>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'


const newsItems = ref([])
const searchDate = ref('')
const searchTitle = ref('')
const searchContent = ref('')
const searchCategory = ref('')
const currentPage = ref(1)
const itemsPerPage = 10

const filteredNews = computed(() => {
  return newsItems.value.filter(item => {
    const matchesDate = !searchDate.value || item.date.includes(searchDate.value)
    const matchesTitle = !searchTitle.value || item.title.toLowerCase().includes(searchTitle.value.toLowerCase())
    const matchesContent = !searchContent.value || item.content.toLowerCase().includes(searchContent.value.toLowerCase())
    const matchesCategory = !searchCategory.value || item.category.toLowerCase().includes(searchCategory.value.toLowerCase())

    return matchesDate && matchesTitle && matchesContent && matchesCategory
  })
})

const totalPages = computed(() => {
  return Math.ceil(filteredNews.value.length / itemsPerPage)
})

const paginatedNews = computed(() => {
  const start = (currentPage.value - 1) * itemsPerPage
  const end = start + itemsPerPage
  return filteredNews.value.slice(start, end)
})

const clearFilters = () => {
  searchDate.value = ''
  searchTitle.value = ''
  searchContent.value = ''
  searchCategory.value = ''
  currentPage.value = 1
}

onMounted(async () => {
  try {
    const response = await fetch('/news.json')
    newsItems.value = await response.json()
  } catch (error) {
    console.error('Error loading news:', error)
  }
})
</script>

<style scoped>
.card {
  transition: transform 0.2s;
}

.card:hover {
  transform: translateY(-5px);
}

.pagination {
  margin-top: 2rem;
  margin-bottom: 2rem;
}

.badge.bg-primary {
  background-color: #FEBA17 !important;
  color: #4E1F00 !important;
  font-weight: 600;
}

/* Brown pagination buttons */
.page-link {
  color: #4E1F00 !important;
  background-color: #fff;
  border-color: #4E1F00;
}

.page-link:hover {
  color: #fff !important;
  background-color: #FEBA17 !important;
  border-color: #FEBA17;
}

.page-item.active .page-link {
  background-color: #4E1F00 !important;
  border-color: #4E1F00 !important;
  color: #fff !important;
}

.page-item.disabled .page-link {
  color: #6c757d;
  background-color: #fff;
  border-color: #dee2e6;
}
</style>
