<template>
  <div class="container-fluid px-4">
    <div class="row">
      <div class="col-12">
        <header class="hero-section text-center my-5 py-5">
          <h1 class="display-4 fw-bold">Welcome to Atenda</h1>
          <div class="row justify-content-center">
            <div class="col-12 col-lg-10 col-xl-8">
              <p class="lead mt-4">
                Atenda is a comprehensive multi-tenant attendance management and community platform designed for organizations
                like churches, clubs, and educational centers. Our platform streamlines class management, tracks attendance
                efficiently, and fosters community engagement through integrated communication tools. With role-based access
                control, Atenda ensures that managers, teachers, and members can collaborate seamlessly while maintaining
                data security and privacy.
              </p>
            </div>
          </div>
        </header>

        <div class="row g-3 my-4 justify-content-center">
          <div class="col-12 col-md-6 col-xl-3">
            <div class="card shadow-sm h-100">
              <img
                src="https://mamateaches.com/wp-content/uploads/2021/08/Attendance-Questions-A-Fun-Way-to-Learn-About-and-Engage-Your-Students-Feature.jpg"
                class="card-img-top"
                alt="Students in classroom with teacher managing attendance"
              >
              <div class="card-body">
                <h5 class="card-title">Efficient Attendance Tracking</h5>
                <p class="card-text">
                  Simplify attendance management with our intuitive interface. Teachers can quickly mark attendance,
                  track patterns, and generate reports to monitor student participation.
                </p>
              </div>
            </div>
          </div>

          <div class="col-12 col-md-6 col-xl-3">
            <div class="card shadow-sm h-100">
              <img
                src="https://images.pexels.com/photos/3184360/pexels-photo-3184360.jpeg?auto=compress&cs=tinysrgb&w=800"
                class="card-img-top"
                alt="Community members collaborating and engaging together"
              >
              <div class="card-body">
                <h5 class="card-title">Community Engagement</h5>
                <p class="card-text">
                  Build stronger communities with our integrated announcement board. Share updates, create polls,
                  and encourage interaction through social features like likes and voting.
                </p>
              </div>
            </div>
          </div>

          <div class="col-12 col-md-6 col-xl-3">
            <div class="card shadow-sm h-100">
              <img
                src="https://vietnamteachingjobs.com/wp-content/uploads/2024/06/classroom-management-1-min.jpeg"
                class="card-img-top"
                alt="Teacher managing classroom with organized schedule"
              >
              <div class="card-body">
                <h5 class="card-title">Class Management</h5>
                <p class="card-text">
                  Organize classes efficiently with our comprehensive management tools. Schedule sessions, assign teachers,
                  and track progress all in one centralized platform.
                </p>
              </div>
            </div>
          </div>

          <div class="col-12 col-md-6 col-xl-3">
            <div class="card shadow-sm h-100">
              <img
                src="https://images.pexels.com/photos/3184639/pexels-photo-3184639.jpeg?auto=compress&cs=tinysrgb&w=800"
                class="card-img-top"
                alt="Role-based access control and security"
              >
              <div class="card-body">
                <h5 class="card-title">Role-Based Access</h5>
                <p class="card-text">
                  Secure your organization with hierarchical permission levels. Control who can view, edit, and manage
                  different aspects of your organization with flexible role assignments.
                </p>
              </div>
            </div>
          </div>
        </div>

        <div class="text-center my-5">
          <router-link to="/about" class="btn btn-primary btn-lg me-3">Learn More</router-link>
          <router-link to="/news" class="btn btn-outline-primary btn-lg">Latest News</router-link>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
</script>

<style scoped>
.hero-section {
  background-color: #4E1F00;
  color: #FFFFFF;
  border-radius: 12px;
  margin: 2rem 0;
  padding: 3rem 1rem;
}

.hero-section h1 {
  color: #FFFFFF;
}

.hero-section .lead {
  color: #FFFFFF;
  opacity: 0.95;
}

.card-img-top {
  height: 320px;
  object-fit: cover;
  width: 100%;
}

.card {
  transition: transform 0.3s ease;
  border-radius: 12px;
  overflow: hidden;
}

.card-body {
  padding: 1.5rem;
}

.card:hover {
  transform: translateY(-5px);
}

@media (min-width: 1200px) {
  .card-img-top {
    height: 340px;
  }
}

@media (max-width: 767px) {
  .card-img-top {
    height: 220px;
  }

  .hero-section {
    padding: 2rem 1rem;
  }
}
</style>
