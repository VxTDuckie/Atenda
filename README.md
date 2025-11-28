# Atenda

A multi-tenant attendance management and community platform built with Vue 3, JavaScript, and Supabase. Atenda enables organizations to manage classes, track student attendance, share announcements, and conduct polls with role-based access control.

## Features

- **Multi-tenant Architecture**: Support for multiple organizations with isolated data
- **Organization-First UI**: Select your organization before accessing features
- **Role-Based Access Control**: Hierarchical permission system (Owner, Leader, Teacher)
- **Role Management**: Create, edit, and manage custom roles per organization
- **Class Management**: Create and manage classes with schedules
- **Student Management**: Add, edit, and track students per class
- **Attendance Tracking**: Mark attendance with multiple status options (Present, Absent, Late, Excused)
- **Announcements Board**: Share updates and important information
- **Polling System**: Create and vote on polls with real-time results
- **Social Features**: Like posts and engage with community content
- **Organization Settings**: Manage roles and organization configuration
- **Responsive Design**: Mobile-friendly interface using Bootstrap 5

## Technology Stack

- **Frontend**: Vue 3 (Composition API), JavaScript, Vue Router
- **State Management**: Pinia + Composables
- **UI Framework**: Bootstrap 5
- **Build Tool**: Vite
- **Database**: Supabase (PostgreSQL)
- **Authentication**: Supabase Auth (Email/Password)

## Getting Started

### Prerequisites

- Node.js (v16 or higher)
- npm or yarn
- A Supabase account and project

### Installation

1. **Clone the repository**

```bash
git clone <repository-url>
cd atenda
```

2. **Install dependencies**

```bash
npm install
```

## Database Setup

Atenda uses Supabase as its database backend. The application has been pre-configured with migration files to set up the complete database schema.

### Step 1: Create a Supabase Project

1. Go to [https://supabase.com](https://supabase.com) and sign up/login
2. Create a new project
3. Wait for the project to be provisioned (this may take a few minutes)

### Step 2: Configure Environment Variables

Create a `.env` file in the project root and add your Supabase credentials:

```env
VITE_SUPABASE_URL=your_supabase_url_here
VITE_SUPABASE_ANON_KEY=your_supabase_anon_key_here
```

**Finding your credentials**:
- `VITE_SUPABASE_URL`: Found in Project Settings > API > Project URL
- `VITE_SUPABASE_ANON_KEY`: Found in Project Settings > API > Project API keys > anon public

### Step 3: Run Database Migrations

The project includes migration files in `supabase/migrations/`:

1. `20251111190739_create_base_tables.sql` - Creates all database tables
2. `20251114000001_create_rls_helper_functions.sql` - Creates security helper functions
3. `20251114000002_enable_rls_policies_fixed.sql` - Enables Row Level Security policies

**To apply migrations**:

1. Go to your Supabase project dashboard
2. Navigate to **SQL Editor**
3. Copy and execute each migration file in order:
   - First: `create_base_tables.sql`
   - Second: `create_rls_helper_functions.sql`
   - Third: `enable_rls_policies_fixed.sql`

### Step 4: Seed Test Data (Optional)

To populate your database with test data for development:

1. **Get your user ID**:
   - Register an account in your application
   - Open browser console (F12)
   - Run: `(await supabase.auth.getUser()).data.user.id`
   - Copy the UUID

2. **Update seed file**:
   - Open `supabase/seed_test_data.sql`
   - Replace `'YOUR_USER_ID_HERE'` with your actual user ID (line 25)

3. **Run seed script**:
   - Go to Supabase Dashboard > SQL Editor
   - Copy and paste the contents of `seed_test_data.sql`
   - Execute the script

The seed data creates:
- 1 Test Organization (Test Church)
- 3 Roles (Owner, Leader, Teacher)
- 3 Members (including you as owner)
- 2 Classes (Sunday School Grade 1, Youth Group)
- 4 Students (2 per class)
- Sample attendance records
- 1 Announcement Post
- 1 Poll with 2 options

### Database Schema Overview

The database consists of 12 tables:

**Identity & Organization**
- `profiles` - User profile information
- `organizations` - Multi-tenant organizations
- `roles` - Custom hierarchical roles per organization
- `members` - User membership with role assignments

**Attendance Module**
- `classes` - Classes within organizations
- `class_assignments` - Teacher-class relationships
- `students` - Students enrolled in classes
- `attendance_records` - Daily attendance tracking

**Community Module**
- `posts` - Announcements and polls
- `post_likes` - Like functionality
- `poll_options` - Poll voting options
- `poll_votes` - Member votes

All tables are protected with Row Level Security (RLS) policies using SECURITY DEFINER helper functions to prevent infinite recursion.

## Running the Application

### Development Mode

Start the development server:

```bash
npm run dev
```

The application will be available at `http://localhost:5173` (or another port if 5173 is in use).

### Production Build

Build the application for production:

```bash
npm run build
```

Preview the production build:

```bash
npm run preview
```

## Application Flow

### New User Journey

1. **Landing Page** (`/`) - Public homepage with information about Atenda
2. **Register** (`/register`) - Create a new account
3. **Organization Selector** (`/select-organization`) - Redirected here after registration
4. **Create Organization** - Create your first organization from the selector page
5. **Organization Dashboard** (`/organization/:id/dashboard`) - Access your organization's features

### Returning User Journey

1. **Login** (`/login`) - Sign in with email and password
2. **Organization Selector** (`/select-organization`) - Choose which organization to manage
3. **Organization Dashboard** (`/organization/:id/dashboard`) - Manage classes, students, attendance
4. **Switch Organizations** - Use dropdown menu to switch between organizations

### Key Routes

| Route | Description | Auth Required |
|-------|-------------|---------------|
| `/` | Public homepage | No |
| `/register` | User registration | Guest only |
| `/login` | User login | Guest only |
| `/select-organization` | Organization selector | Yes |
| `/organization/:id/dashboard` | Organization dashboard overview | Yes |
| `/organization/:id/dashboard/classes` | Class management | Yes |
| `/organization/:id/dashboard/announcements` | Announcements feed | Yes |
| `/organization/:id/settings` | Organization settings & role management | Yes |

### Navigation Features

**Main Navbar (When Logged In)**:
- Shows current organization name
- "Dashboard" link to current organization
- User dropdown menu with:
  - Organization Settings
  - Switch Organization
  - Logout

**Organization Selector Page**:
- Grid of your organizations
- Click any organization to open its dashboard
- Create new organization form at bottom

**Organization Settings Page**:
- **Role Management Tab**: Create, edit, delete custom roles
- **Danger Zone Tab**: Delete organization (owner only)

## Project Structure

```
atenda/
├── public/              # Static assets
├── src/
│   ├── assets/         # Images and static files
│   ├── components/     # Reusable Vue components
│   ├── composables/    # Vue composables (useAuth, useOrganization)
│   ├── lib/           # Supabase client configuration
│   ├── router/        # Vue Router configuration
│   ├── stores/        # Pinia stores (organization state)
│   ├── views/         # Page components
│   │   ├── auth/      # Authentication pages
│   │   ├── dashboard/ # Dashboard pages
│   │   ├── OrganizationSelector.vue    # NEW: Org selector
│   │   └── OrganizationSettings.vue    # NEW: Org settings
│   ├── App.vue        # Root component
│   ├── main.js        # Application entry point
│   └── style.css      # Global styles
├── supabase/
│   ├── migrations/    # Database migration files
│   └── seed_test_data.sql  # NEW: Test data seed script
├── .env               # Environment variables (create this)
├── index.html         # HTML entry point
├── package.json       # Dependencies and scripts
└── vite.config.js     # Vite configuration
```

## User Guide

### First Time Setup

1. **Register an Account**: Click "Get Started" or "Register"
2. **Organization Selector**: After registration, you'll be redirected to the organization selector
3. **Create Organization**: Fill in the form at the bottom of the selector page
4. **Automatic Owner Role**: You'll be assigned the Owner role (level 1000)
5. **Dashboard Access**: Automatically redirected to your new organization's dashboard
6. **Create Roles** (Optional): Go to Settings to create additional custom roles
7. **Create Classes**: Add classes for your organization
8. **Add Students**: Enroll students in your classes
9. **Mark Attendance**: Track daily attendance for your students

### Managing Multiple Organizations

1. **Switch Organizations**: Click your email dropdown > "Switch Organization"
2. **View All Organizations**: See all organizations you belong to
3. **Create Another Organization**: Use the form on the selector page
4. **Organization Context**: The navbar always shows your current organization

### Role Management

**Accessing Role Management**:
1. Click your email dropdown > "Organization Settings"
2. Navigate to the "Role Management" tab
3. View existing roles or create new ones

**Creating Custom Roles**:
1. Click "Create Role" button
2. Enter role name (e.g., "Assistant", "Volunteer")
3. Select permission level:
   - 100 - Member (Basic Access)
   - 500 - Leader (Manage Classes)
   - 1000 - Owner (Full Control)
4. Click "Save Role"

**Editing/Deleting Roles**:
- Click the pencil icon to edit a role
- Click the trash icon to delete a role
- Only owners and leaders (level 500+) can manage roles

### Default Role Levels

- **Owner (1000)**: Full access to all features, can manage organization settings
- **Leader (500)**: Can create classes, manage members, assign teachers
- **Teacher/Member (100)**: Can mark attendance for assigned classes, create posts

### Features by Role

| Feature | Owner (1000) | Leader (500) | Teacher (100) |
|---------|--------------|--------------|---------------|
| Create Organization | ✅ | ❌ | ❌ |
| Delete Organization | ✅ | ❌ | ❌ |
| Manage Roles | ✅ | ✅ | ❌ |
| Manage Members | ✅ | ✅ | ❌ |
| Create Classes | ✅ | ✅ | ❌ |
| Mark Attendance | ✅ | ✅ | ✅ |
| View Students | ✅ | ✅ | ✅ |
| Create Posts | ✅ | ✅ | ✅ |
| Vote on Polls | ✅ | ✅ | ✅ |

## Security

- **Row Level Security (RLS)**: All database tables are protected with RLS policies
- **No Infinite Recursion**: Uses SECURITY DEFINER helper functions to prevent policy loops
- **Multi-tenant Isolation**: Data is isolated by organization ID
- **Authentication Required**: All dashboard routes require authentication
- **Password Security**: Passwords are hashed by Supabase Auth
- **API Key Security**: Supabase keys are environment-specific and not committed to git
- **Role-Based Access**: Permissions enforced at database level

## Monitoring & Logging

### Development Logs

When running in development mode (`npm run dev`), check:

- **Terminal**: Vite server output and console logs
- **Browser Console** (F12): Application logs and errors
- **Network Tab**: API requests and responses
- **Supabase Logs**: Database queries in Supabase Dashboard

### Common Log Locations

```bash
# Development server output
Terminal where `npm run dev` is running

# Browser console logs
F12 > Console tab

# Supabase platform logs
Dashboard > Your Project > Logs
```

### Debugging Tips

1. **Database Connection Issues**: Check browser console for Supabase errors
2. **Authentication Problems**: Verify `.env` file exists with correct credentials
3. **RLS Policy Errors**: View Supabase logs for "permission denied" errors
4. **Infinite Recursion Fixed**: Helper functions prevent policy loops
5. **Build Errors**: Check terminal output from `npm run build`

## Troubleshooting

### "Failed to create organization" Error

**Cause**: RLS policies might be preventing organization creation.

**Solution**:
1. Ensure all migrations are applied in order
2. Check that helper functions exist: Run in SQL Editor:
   ```sql
   SELECT routine_name FROM information_schema.routines
   WHERE routine_name LIKE 'get_my_%' OR routine_name LIKE 'is_%';
   ```
3. You should see 7 helper functions listed

### "No organizations" After Creation

**Cause**: User not being added as member correctly.

**Solution**:
1. Check browser console for specific error
2. Verify the "Users can add themselves to their orgs" policy exists on members table
3. Ensure helper functions are properly granted to authenticated users

### Can't Access Dashboard

**Cause**: No organization selected or currentOrg is null.

**Solution**:
1. Go to `/select-organization`
2. Click on an organization to select it
3. If no organizations exist, create one using the form

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is part of COS30043 Interface Design and Development coursework.

## Support

For issues and questions:
- Check the browser console for error messages
- Review Supabase logs in the dashboard
- Ensure all environment variables are correctly set
- Verify all database migrations have been applied in order
- Check that SECURITY DEFINER helper functions are created

---

**Developed for COS30043 Interface Design and Development**

© 2024 Atenda. All rights reserved.
#   A t e n d a  
 