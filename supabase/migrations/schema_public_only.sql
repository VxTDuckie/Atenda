--
-- PostgreSQL database dump
--

\restrict YOy2XhfjbaKwgL4fGL7owafA5Pxa6Da7fhTrXeGbzJW13OBFnyhyiEdTSwBeQGT

-- Dumped from database version 17.6
-- Dumped by pg_dump version 18.1

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: pg_database_owner
--

CREATE SCHEMA public;


ALTER SCHEMA public OWNER TO pg_database_owner;

--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: pg_database_owner
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: auto_create_no_role(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.auto_create_no_role() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Create "No Role" for new organization
  PERFORM ensure_no_role_exists(NEW.id);
  RETURN NEW;
END;
$$;


ALTER FUNCTION public.auto_create_no_role() OWNER TO postgres;

--
-- Name: create_organization_with_owner(text, uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.create_organization_with_owner(p_org_name text, p_owner_user_id uuid) RETURNS TABLE(org_id uuid, org_name text, owner_role_id uuid)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  v_new_org_id UUID;
  v_new_role_id UUID;
BEGIN
  -- 1. Tạo organization
  INSERT INTO organizations (name, owner_id)
  VALUES (p_org_name, p_owner_user_id)
  RETURNING id INTO v_new_org_id;

  -- 2. Tạo 4 default roles
  INSERT INTO roles (org_id, name, level)
  VALUES (v_new_org_id, 'Owner', 2000)
  RETURNING id INTO v_new_role_id;

  INSERT INTO roles (org_id, name, level)
  VALUES (v_new_org_id, 'Admin', 1000);

  INSERT INTO roles (org_id, name, level)
  VALUES (v_new_org_id, 'Leader', 500);

  INSERT INTO roles (org_id, name, level)
  VALUES (v_new_org_id, 'Member', 100);

  -- 3. Tạo member record cho owner
  INSERT INTO members (user_id, org_id, role_id)
  VALUES (p_owner_user_id, v_new_org_id, v_new_role_id);

  -- 4. Return data
  RETURN QUERY
  SELECT v_new_org_id, p_org_name, v_new_role_id;
END;
$$;


ALTER FUNCTION public.create_organization_with_owner(p_org_name text, p_owner_user_id uuid) OWNER TO postgres;

--
-- Name: ensure_no_role_exists(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.ensure_no_role_exists(p_org_id uuid) RETURNS uuid
    LANGUAGE plpgsql
    AS $$
DECLARE
  no_role_id UUID;
BEGIN
  -- Check if "No Role" already exists for this org
  SELECT id INTO no_role_id
  FROM roles
  WHERE org_id = p_org_id
  AND name = 'No Role'
  LIMIT 1;

  -- If not exists, create it
  IF no_role_id IS NULL THEN
    INSERT INTO roles (org_id, name, level, created_at)
    VALUES (
      p_org_id,
      'No Role',
      0,  -- Lowest level
      NOW()
    )
    RETURNING id INTO no_role_id;
  END IF;

  RETURN no_role_id;
END;
$$;


ALTER FUNCTION public.ensure_no_role_exists(p_org_id uuid) OWNER TO postgres;

--
-- Name: get_my_member_id_in_org(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_my_member_id_in_org(org_uuid uuid) RETURNS uuid
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT id
  FROM members
  WHERE user_id = auth.uid()
    AND org_id = org_uuid
  LIMIT 1;
$$;


ALTER FUNCTION public.get_my_member_id_in_org(org_uuid uuid) OWNER TO postgres;

--
-- Name: get_my_org_ids(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_my_org_ids() RETURNS SETOF uuid
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT org_id
  FROM members
  WHERE user_id = auth.uid();
$$;


ALTER FUNCTION public.get_my_org_ids() OWNER TO postgres;

--
-- Name: get_my_role_level_in_org(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_my_role_level_in_org(org_uuid uuid) RETURNS integer
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT COALESCE(r.level, 0)
  FROM members m
  LEFT JOIN roles r ON m.role_id = r.id
  WHERE m.user_id = auth.uid()
    AND m.org_id = org_uuid
  LIMIT 1;
$$;


ALTER FUNCTION public.get_my_role_level_in_org(org_uuid uuid) OWNER TO postgres;

--
-- Name: handle_new_user(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.handle_new_user() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  -- Tạo profile mới với email từ auth.users
  INSERT INTO public.profiles (user_id, email, full_name, username)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'username', SPLIT_PART(NEW.email, '@', 1))
  )
  ON CONFLICT (user_id) DO UPDATE
  SET 
    email = EXCLUDED.email,
    full_name = COALESCE(EXCLUDED.full_name, profiles.full_name),
    username = COALESCE(EXCLUDED.username, profiles.username);
  
  RETURN NEW;
END;
$$;


ALTER FUNCTION public.handle_new_user() OWNER TO postgres;

--
-- Name: FUNCTION handle_new_user(); Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON FUNCTION public.handle_new_user() IS 'Automatically creates/updates profile when user registers. Syncs email from auth.users.';


--
-- Name: has_class_access(uuid, uuid, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid DEFAULT auth.uid(), p_min_level integer DEFAULT 100) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  -- Owner/Admin có full access
  IF EXISTS (
    SELECT 1 FROM classes c
    WHERE c.id = p_class_id
    AND has_role_level_in_org(c.org_id, 1000)
  ) THEN
    RETURN TRUE;
  END IF;

  -- Check: User có role nào được assigned vào class này không?
  RETURN EXISTS (
    SELECT 1 
    FROM class_assignments ca
    JOIN members m ON m.role_id = ca.role_id
    JOIN roles r ON r.id = ca.role_id
    WHERE ca.class_id = p_class_id
    AND m.user_id = p_user_id
    AND r.level >= p_min_level
  );
END;
$$;


ALTER FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer) OWNER TO postgres;

--
-- Name: FUNCTION has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer); Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer) IS 'Check if user has access to a class via their role assignment.';


--
-- Name: has_role_level_in_org(uuid, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.has_role_level_in_org(org_uuid uuid, min_level integer) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM members m
    JOIN roles r ON m.role_id = r.id
    WHERE m.user_id = auth.uid()
      AND m.org_id = org_uuid
      AND r.level >= min_level
  );
$$;


ALTER FUNCTION public.has_role_level_in_org(org_uuid uuid, min_level integer) OWNER TO postgres;

--
-- Name: is_class_teacher(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.is_class_teacher(class_uuid uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM members m
    JOIN class_assignments ca ON ca.role_id = m.role_id
    WHERE ca.class_id = class_uuid
      AND m.user_id = auth.uid()
  );
$$;


ALTER FUNCTION public.is_class_teacher(class_uuid uuid) OWNER TO postgres;

--
-- Name: FUNCTION is_class_teacher(class_uuid uuid); Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON FUNCTION public.is_class_teacher(class_uuid uuid) IS 'Check if current user is a member with a role assigned to teach this class';


--
-- Name: is_org_member(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.is_org_member(org_uuid uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM members
    WHERE user_id = auth.uid()
      AND org_id = org_uuid
  );
$$;


ALTER FUNCTION public.is_org_member(org_uuid uuid) OWNER TO postgres;

--
-- Name: is_org_owner(uuid); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.is_org_owner(org_uuid uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM organizations
    WHERE id = org_uuid
      AND owner_id = auth.uid()
  );
$$;


ALTER FUNCTION public.is_org_owner(org_uuid uuid) OWNER TO postgres;

--
-- Name: sync_user_to_profile(text); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.sync_user_to_profile(user_email text) RETURNS TABLE(user_id uuid, email text, username text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  v_user_id UUID;
  v_email TEXT;
  v_username TEXT;
BEGIN
  SELECT 
    au.id,
    au.email,
    COALESCE(
      au.raw_user_meta_data->>'username',
      SPLIT_PART(au.email, '@', 1)
    )
  INTO v_user_id, v_email, v_username
  FROM auth.users au
  WHERE LOWER(au.email) = LOWER(user_email);

  IF v_user_id IS NULL THEN
    RETURN;
  END IF;

  INSERT INTO public.profiles (user_id, email, username)
  VALUES (v_user_id, v_email, v_username)
  ON CONFLICT (user_id) DO UPDATE
  SET 
    email = EXCLUDED.email,
    username = COALESCE(EXCLUDED.username, profiles.username);

  RETURN QUERY
  SELECT v_user_id, v_email, v_username;
END;
$$;


ALTER FUNCTION public.sync_user_to_profile(user_email text) OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: attendance_records; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.attendance_records (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    student_id uuid,
    session_date date DEFAULT CURRENT_DATE NOT NULL,
    status text DEFAULT 'Present'::text NOT NULL,
    marked_by_member_id uuid,
    is_commended boolean DEFAULT false,
    notes text,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.attendance_records OWNER TO postgres;

--
-- Name: class_assignments; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.class_assignments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    class_id uuid NOT NULL,
    role_id uuid NOT NULL,
    assigned_at timestamp with time zone DEFAULT now(),
    assigned_by uuid
);


ALTER TABLE public.class_assignments OWNER TO postgres;

--
-- Name: TABLE class_assignments; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.class_assignments IS 'Maps roles to classes. Members with assigned roles can view/manage those classes. Example: Role "AB Leader" assigned to Class "AB" → All members with "AB Leader" role can see Class "AB".';


--
-- Name: classes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.classes (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    org_id uuid,
    name text NOT NULL,
    schedule_info text,
    created_at timestamp with time zone DEFAULT now(),
    room text,
    color text DEFAULT '#FEBA17'::text,
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT check_class_color_format CHECK ((color ~ '^#[0-9A-Fa-f]{6}$'::text))
);


ALTER TABLE public.classes OWNER TO postgres;

--
-- Name: members; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.members (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    user_id uuid,
    org_id uuid,
    role_id uuid,
    joined_at timestamp with time zone DEFAULT now(),
    status text DEFAULT 'active'::text,
    CONSTRAINT check_member_status CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text, 'inactive'::text])))
);


ALTER TABLE public.members OWNER TO postgres;

--
-- Name: organizations; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.organizations (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    owner_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    description text,
    logo_url text,
    updated_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.organizations OWNER TO postgres;

--
-- Name: poll_options; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.poll_options (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    post_id uuid,
    option_text text NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.poll_options OWNER TO postgres;

--
-- Name: poll_votes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.poll_votes (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    poll_option_id uuid,
    member_id uuid,
    voted_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.poll_votes OWNER TO postgres;

--
-- Name: post_likes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.post_likes (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    post_id uuid,
    member_id uuid,
    liked_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.post_likes OWNER TO postgres;

--
-- Name: posts; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.posts (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    org_id uuid,
    author_member_id uuid,
    content text NOT NULL,
    post_type text DEFAULT 'Announcement'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.posts OWNER TO postgres;

--
-- Name: profiles; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.profiles (
    user_id uuid NOT NULL,
    full_name text,
    avatar_url text,
    created_at timestamp with time zone DEFAULT now(),
    email text,
    username text
);


ALTER TABLE public.profiles OWNER TO postgres;

--
-- Name: roles; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.roles (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    org_id uuid,
    name text NOT NULL,
    level integer DEFAULT 100 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    description text,
    updated_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.roles OWNER TO postgres;

--
-- Name: students; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.students (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    class_id uuid,
    full_name text NOT NULL,
    info jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.students OWNER TO postgres;

--
-- Name: attendance_records attendance_records_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_pkey PRIMARY KEY (id);


--
-- Name: attendance_records attendance_records_student_id_session_date_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_student_id_session_date_key UNIQUE (student_id, session_date);


--
-- Name: class_assignments class_assignments_class_id_role_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.class_assignments
    ADD CONSTRAINT class_assignments_class_id_role_id_key UNIQUE (class_id, role_id);


--
-- Name: class_assignments class_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.class_assignments
    ADD CONSTRAINT class_assignments_pkey PRIMARY KEY (id);


--
-- Name: classes classes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.classes
    ADD CONSTRAINT classes_pkey PRIMARY KEY (id);


--
-- Name: members members_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_pkey PRIMARY KEY (id);


--
-- Name: members members_user_id_org_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_user_id_org_id_key UNIQUE (user_id, org_id);


--
-- Name: organizations organizations_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_pkey PRIMARY KEY (id);


--
-- Name: poll_options poll_options_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_options
    ADD CONSTRAINT poll_options_pkey PRIMARY KEY (id);


--
-- Name: poll_votes poll_votes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_votes
    ADD CONSTRAINT poll_votes_pkey PRIMARY KEY (id);


--
-- Name: poll_votes poll_votes_poll_option_id_member_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_votes
    ADD CONSTRAINT poll_votes_poll_option_id_member_id_key UNIQUE (poll_option_id, member_id);


--
-- Name: post_likes post_likes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.post_likes
    ADD CONSTRAINT post_likes_pkey PRIMARY KEY (id);


--
-- Name: post_likes post_likes_post_id_member_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.post_likes
    ADD CONSTRAINT post_likes_post_id_member_id_key UNIQUE (post_id, member_id);


--
-- Name: posts posts_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.posts
    ADD CONSTRAINT posts_pkey PRIMARY KEY (id);


--
-- Name: profiles profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (user_id);


--
-- Name: roles roles_org_id_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_org_id_name_key UNIQUE (org_id, name);


--
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- Name: students students_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.students
    ADD CONSTRAINT students_pkey PRIMARY KEY (id);


--
-- Name: idx_attendance_session_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_attendance_session_date ON public.attendance_records USING btree (session_date);


--
-- Name: idx_attendance_student_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_attendance_student_id ON public.attendance_records USING btree (student_id);


--
-- Name: idx_class_assignments_class; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_class_assignments_class ON public.class_assignments USING btree (class_id);


--
-- Name: idx_class_assignments_role; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_class_assignments_role ON public.class_assignments USING btree (role_id);


--
-- Name: idx_classes_org_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_classes_org_id ON public.classes USING btree (org_id);


--
-- Name: idx_members_org_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_members_org_id ON public.members USING btree (org_id);


--
-- Name: idx_members_status; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_members_status ON public.members USING btree (status);


--
-- Name: idx_members_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_members_user_id ON public.members USING btree (user_id);


--
-- Name: idx_posts_created_at; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_posts_created_at ON public.posts USING btree (created_at DESC);


--
-- Name: idx_posts_org_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_posts_org_id ON public.posts USING btree (org_id);


--
-- Name: idx_profiles_email; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_profiles_email ON public.profiles USING btree (email);


--
-- Name: idx_profiles_username; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_profiles_username ON public.profiles USING btree (username);


--
-- Name: idx_students_class_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_students_class_id ON public.students USING btree (class_id);


--
-- Name: organizations create_no_role_on_org_creation; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER create_no_role_on_org_creation AFTER INSERT ON public.organizations FOR EACH ROW EXECUTE FUNCTION public.auto_create_no_role();


--
-- Name: attendance_records attendance_records_marked_by_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_marked_by_member_id_fkey FOREIGN KEY (marked_by_member_id) REFERENCES public.members(id) ON DELETE SET NULL;


--
-- Name: attendance_records attendance_records_student_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.attendance_records
    ADD CONSTRAINT attendance_records_student_id_fkey FOREIGN KEY (student_id) REFERENCES public.students(id) ON DELETE CASCADE;


--
-- Name: class_assignments class_assignments_assigned_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.class_assignments
    ADD CONSTRAINT class_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES auth.users(id);


--
-- Name: class_assignments class_assignments_class_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.class_assignments
    ADD CONSTRAINT class_assignments_class_id_fkey FOREIGN KEY (class_id) REFERENCES public.classes(id) ON DELETE CASCADE;


--
-- Name: class_assignments class_assignments_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.class_assignments
    ADD CONSTRAINT class_assignments_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.roles(id) ON DELETE CASCADE;


--
-- Name: classes classes_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.classes
    ADD CONSTRAINT classes_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: members members_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: members members_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.roles(id) ON DELETE SET NULL;


--
-- Name: members members_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: members members_user_id_fkey_profiles; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_user_id_fkey_profiles FOREIGN KEY (user_id) REFERENCES public.profiles(user_id) ON DELETE CASCADE;


--
-- Name: CONSTRAINT members_user_id_fkey_profiles ON members; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON CONSTRAINT members_user_id_fkey_profiles ON public.members IS 'Link members to profiles for nested select queries';


--
-- Name: organizations organizations_owner_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: poll_options poll_options_post_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_options
    ADD CONSTRAINT poll_options_post_id_fkey FOREIGN KEY (post_id) REFERENCES public.posts(id) ON DELETE CASCADE;


--
-- Name: poll_votes poll_votes_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_votes
    ADD CONSTRAINT poll_votes_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id) ON DELETE CASCADE;


--
-- Name: poll_votes poll_votes_poll_option_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.poll_votes
    ADD CONSTRAINT poll_votes_poll_option_id_fkey FOREIGN KEY (poll_option_id) REFERENCES public.poll_options(id) ON DELETE CASCADE;


--
-- Name: post_likes post_likes_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.post_likes
    ADD CONSTRAINT post_likes_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(id) ON DELETE CASCADE;


--
-- Name: post_likes post_likes_post_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.post_likes
    ADD CONSTRAINT post_likes_post_id_fkey FOREIGN KEY (post_id) REFERENCES public.posts(id) ON DELETE CASCADE;


--
-- Name: posts posts_author_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.posts
    ADD CONSTRAINT posts_author_member_id_fkey FOREIGN KEY (author_member_id) REFERENCES public.members(id) ON DELETE CASCADE;


--
-- Name: posts posts_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.posts
    ADD CONSTRAINT posts_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: profiles profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: roles roles_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: students students_class_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.students
    ADD CONSTRAINT students_class_id_fkey FOREIGN KEY (class_id) REFERENCES public.classes(id) ON DELETE CASCADE;


--
-- Name: members Admins can invite members; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Admins can invite members" ON public.members FOR INSERT TO authenticated WITH CHECK (public.has_role_level_in_org(org_id, 1000));


--
-- Name: profiles Authenticated users can view all profiles; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authenticated users can view all profiles" ON public.profiles FOR SELECT TO authenticated USING (true);


--
-- Name: poll_options Authors create poll options; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authors create poll options" ON public.poll_options FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = poll_options.post_id) AND (posts.author_member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: poll_options Authors delete poll options; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authors delete poll options" ON public.poll_options FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = poll_options.post_id) AND (posts.author_member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: posts Authors delete posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authors delete posts" ON public.posts FOR DELETE TO authenticated USING ((author_member_id = public.get_my_member_id_in_org(org_id)));


--
-- Name: poll_options Authors update poll options; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authors update poll options" ON public.poll_options FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = poll_options.post_id) AND (posts.author_member_id = public.get_my_member_id_in_org(posts.org_id)))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = poll_options.post_id) AND (posts.author_member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: posts Authors update posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Authors update posts" ON public.posts FOR UPDATE TO authenticated USING ((author_member_id = public.get_my_member_id_in_org(org_id))) WITH CHECK ((author_member_id = public.get_my_member_id_in_org(org_id)));


--
-- Name: class_assignments Leaders can assign roles to classes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders can assign roles to classes" ON public.class_assignments FOR INSERT TO authenticated WITH CHECK ((role_id IN ( SELECT r.id
   FROM public.roles r
  WHERE ((r.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)) AND (EXISTS ( SELECT 1
           FROM (public.members m
             JOIN public.roles user_role ON ((user_role.id = m.role_id)))
          WHERE ((m.user_id = auth.uid()) AND (m.org_id = r.org_id) AND (user_role.level >= 500))))))));


--
-- Name: class_assignments Leaders can remove class assignments; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders can remove class assignments" ON public.class_assignments FOR DELETE TO authenticated USING ((role_id IN ( SELECT r.id
   FROM public.roles r
  WHERE ((r.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)) AND (EXISTS ( SELECT 1
           FROM (public.members m
             JOIN public.roles user_role ON ((user_role.id = m.role_id)))
          WHERE ((m.user_id = auth.uid()) AND (m.org_id = r.org_id) AND (user_role.level >= 500))))))));


--
-- Name: classes Leaders create classes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders create classes" ON public.classes FOR INSERT TO authenticated WITH CHECK (public.has_role_level_in_org(org_id, 500));


--
-- Name: attendance_records Leaders delete attendance; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders delete attendance" ON public.attendance_records FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM (public.students
     JOIN public.classes ON ((students.class_id = classes.id)))
  WHERE ((students.id = attendance_records.student_id) AND public.has_role_level_in_org(classes.org_id, 500)))));


--
-- Name: classes Leaders delete classes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders delete classes" ON public.classes FOR DELETE TO authenticated USING (public.has_role_level_in_org(org_id, 500));


--
-- Name: roles Leaders delete roles; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders delete roles" ON public.roles FOR DELETE TO authenticated USING (public.has_role_level_in_org(org_id, 500));


--
-- Name: members Leaders remove members; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders remove members" ON public.members FOR DELETE TO authenticated USING (public.has_role_level_in_org(org_id, 500));


--
-- Name: classes Leaders update classes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders update classes" ON public.classes FOR UPDATE TO authenticated USING (public.has_role_level_in_org(org_id, 500)) WITH CHECK (public.has_role_level_in_org(org_id, 500));


--
-- Name: members Leaders update members; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders update members" ON public.members FOR UPDATE TO authenticated USING (public.has_role_level_in_org(org_id, 500)) WITH CHECK (public.has_role_level_in_org(org_id, 500));


--
-- Name: roles Leaders update roles; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Leaders update roles" ON public.roles FOR UPDATE TO authenticated USING (public.has_role_level_in_org(org_id, 500)) WITH CHECK (public.has_role_level_in_org(org_id, 500));


--
-- Name: class_assignments Members can view class assignments in their org; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members can view class assignments in their org" ON public.class_assignments FOR SELECT TO authenticated USING ((role_id IN ( SELECT r.id
   FROM public.roles r
  WHERE (r.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)))));


--
-- Name: poll_votes Members change votes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members change votes" ON public.poll_votes FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM (public.poll_options
     JOIN public.posts ON ((poll_options.post_id = posts.id)))
  WHERE ((poll_options.id = poll_votes.poll_option_id) AND (poll_votes.member_id = public.get_my_member_id_in_org(posts.org_id)))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM (public.poll_options
     JOIN public.posts ON ((poll_options.post_id = posts.id)))
  WHERE ((poll_options.id = poll_votes.poll_option_id) AND (poll_votes.member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: posts Members create posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members create posts" ON public.posts FOR INSERT TO authenticated WITH CHECK ((public.is_org_member(org_id) AND (author_member_id = public.get_my_member_id_in_org(org_id))));


--
-- Name: post_likes Members like posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members like posts" ON public.post_likes FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = post_likes.post_id) AND (posts.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)) AND (post_likes.member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: poll_votes Members remove votes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members remove votes" ON public.poll_votes FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM (public.poll_options
     JOIN public.posts ON ((poll_options.post_id = posts.id)))
  WHERE ((poll_options.id = poll_votes.poll_option_id) AND (poll_votes.member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: post_likes Members unlike posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members unlike posts" ON public.post_likes FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = post_likes.post_id) AND (post_likes.member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: classes Members view assigned classes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view assigned classes" ON public.classes FOR SELECT TO authenticated USING (((org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)) AND (public.has_role_level_in_org(org_id, 1000) OR (id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE ((m.user_id = auth.uid()) AND (m.org_id = classes.org_id)))))))));


--
-- Name: students Members view class students; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view class students" ON public.students FOR SELECT TO authenticated USING (((EXISTS ( SELECT 1
   FROM (public.members m
     JOIN public.classes c ON ((c.org_id = m.org_id)))
  WHERE ((m.user_id = auth.uid()) AND (c.id = students.class_id) AND (m.role_id IN ( SELECT r.id
           FROM public.roles r
          WHERE ((r.org_id = m.org_id) AND (r.level >= 1000))))))) OR (class_id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE (m.user_id = auth.uid())))))));


--
-- Name: members Members view org members; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view org members" ON public.members FOR SELECT TO authenticated USING ((org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)));


--
-- Name: posts Members view org posts; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view org posts" ON public.posts FOR SELECT TO authenticated USING ((org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)));


--
-- Name: roles Members view org roles; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view org roles" ON public.roles FOR SELECT TO authenticated USING ((org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids)));


--
-- Name: poll_options Members view poll options; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view poll options" ON public.poll_options FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = poll_options.post_id) AND (posts.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))));


--
-- Name: poll_votes Members view poll votes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view poll votes" ON public.poll_votes FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM (public.poll_options
     JOIN public.posts ON ((poll_options.post_id = posts.id)))
  WHERE ((poll_options.id = poll_votes.poll_option_id) AND (posts.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))));


--
-- Name: post_likes Members view post likes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members view post likes" ON public.post_likes FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.posts
  WHERE ((posts.id = post_likes.post_id) AND (posts.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))));


--
-- Name: poll_votes Members vote on polls; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Members vote on polls" ON public.poll_votes FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM (public.poll_options
     JOIN public.posts ON ((poll_options.post_id = posts.id)))
  WHERE ((poll_options.id = poll_votes.poll_option_id) AND (poll_votes.member_id = public.get_my_member_id_in_org(posts.org_id))))));


--
-- Name: roles Owners and leaders create roles; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Owners and leaders create roles" ON public.roles FOR INSERT TO authenticated WITH CHECK (((( SELECT organizations.owner_id
   FROM public.organizations
  WHERE (organizations.id = roles.org_id)) = auth.uid()) OR public.has_role_level_in_org(org_id, 500)));


--
-- Name: members Owners can add initial members; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Owners can add initial members" ON public.members FOR INSERT TO authenticated WITH CHECK (((auth.uid() = user_id) AND ((EXISTS ( SELECT 1
   FROM public.organizations
  WHERE ((organizations.id = members.org_id) AND (organizations.owner_id = auth.uid())))) OR public.has_role_level_in_org(org_id, 500))));


--
-- Name: organizations Owners can delete orgs; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Owners can delete orgs" ON public.organizations FOR DELETE TO authenticated USING ((auth.uid() = owner_id));


--
-- Name: organizations Owners can update orgs; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Owners can update orgs" ON public.organizations FOR UPDATE TO authenticated USING ((auth.uid() = owner_id)) WITH CHECK ((auth.uid() = owner_id));


--
-- Name: students Teachers create students; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers create students" ON public.students FOR INSERT TO authenticated WITH CHECK (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND public.has_role_level_in_org(c.org_id, 1000)))) OR (class_id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE ((m.user_id = auth.uid()) AND (m.role_id IN ( SELECT r.id
                   FROM public.roles r
                  WHERE (r.level >= 500))))))))));


--
-- Name: students Teachers delete students; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers delete students" ON public.students FOR DELETE TO authenticated USING (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND public.has_role_level_in_org(c.org_id, 1000)))) OR (class_id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE ((m.user_id = auth.uid()) AND (m.role_id IN ( SELECT r.id
                   FROM public.roles r
                  WHERE (r.level >= 500))))))))));


--
-- Name: attendance_records Teachers mark attendance; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers mark attendance" ON public.attendance_records FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM public.students
  WHERE ((students.id = attendance_records.student_id) AND (public.is_class_teacher(students.class_id) OR (EXISTS ( SELECT 1
           FROM public.classes
          WHERE ((classes.id = students.class_id) AND public.has_role_level_in_org(classes.org_id, 100)))))))));


--
-- Name: attendance_records Teachers update attendance; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers update attendance" ON public.attendance_records FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.students
  WHERE ((students.id = attendance_records.student_id) AND (public.is_class_teacher(students.class_id) OR (EXISTS ( SELECT 1
           FROM public.classes
          WHERE ((classes.id = students.class_id) AND public.has_role_level_in_org(classes.org_id, 100))))))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM public.students
  WHERE ((students.id = attendance_records.student_id) AND (public.is_class_teacher(students.class_id) OR (EXISTS ( SELECT 1
           FROM public.classes
          WHERE ((classes.id = students.class_id) AND public.has_role_level_in_org(classes.org_id, 100)))))))));


--
-- Name: students Teachers update students; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers update students" ON public.students FOR UPDATE TO authenticated USING (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND public.has_role_level_in_org(c.org_id, 1000)))) OR (class_id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE ((m.user_id = auth.uid()) AND (m.role_id IN ( SELECT r.id
                   FROM public.roles r
                  WHERE (r.level >= 500)))))))))) WITH CHECK (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND public.has_role_level_in_org(c.org_id, 1000)))) OR (class_id IN ( SELECT ca.class_id
   FROM public.class_assignments ca
  WHERE (ca.role_id IN ( SELECT m.role_id
           FROM public.members m
          WHERE ((m.user_id = auth.uid()) AND (m.role_id IN ( SELECT r.id
                   FROM public.roles r
                  WHERE (r.level >= 500))))))))));


--
-- Name: attendance_records Teachers view attendance; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Teachers view attendance" ON public.attendance_records FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.students
  WHERE ((students.id = attendance_records.student_id) AND (public.is_class_teacher(students.class_id) OR (EXISTS ( SELECT 1
           FROM public.classes
          WHERE ((classes.id = students.class_id) AND public.has_role_level_in_org(classes.org_id, 500)))))))));


--
-- Name: organizations Users can create organizations; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Users can create organizations" ON public.organizations FOR INSERT TO authenticated WITH CHECK ((auth.uid() = owner_id));


--
-- Name: profiles Users can insert own profile; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT TO authenticated WITH CHECK ((auth.uid() = user_id));


--
-- Name: profiles Users can update own profile; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));


--
-- Name: organizations Users can view their orgs; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Users can view their orgs" ON public.organizations FOR SELECT TO authenticated USING (((auth.uid() = owner_id) OR (id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))));


--
-- Name: attendance_records; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;

--
-- Name: class_assignments; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.class_assignments ENABLE ROW LEVEL SECURITY;

--
-- Name: classes; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;

--
-- Name: members; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.members ENABLE ROW LEVEL SECURITY;

--
-- Name: organizations; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;

--
-- Name: poll_options; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.poll_options ENABLE ROW LEVEL SECURITY;

--
-- Name: poll_votes; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;

--
-- Name: post_likes; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;

--
-- Name: posts; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;

--
-- Name: profiles; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

--
-- Name: roles; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.roles ENABLE ROW LEVEL SECURITY;

--
-- Name: students; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;

--
-- Name: students students_delete; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY students_delete ON public.students FOR DELETE USING (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND (c.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))) AND ((EXISTS ( SELECT 1
   FROM ((public.classes c
     JOIN public.members m ON ((m.org_id = c.org_id)))
     JOIN public.roles r ON ((r.id = m.role_id)))
  WHERE ((c.id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 1000)))) OR (EXISTS ( SELECT 1
   FROM ((public.members m
     JOIN public.roles r ON ((r.id = m.role_id)))
     JOIN public.class_assignments ca ON ((ca.role_id = m.role_id)))
  WHERE ((ca.class_id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 500)))))));


--
-- Name: students students_insert; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY students_insert ON public.students FOR INSERT WITH CHECK (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND (c.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))) AND ((EXISTS ( SELECT 1
   FROM ((public.classes c
     JOIN public.members m ON ((m.org_id = c.org_id)))
     JOIN public.roles r ON ((r.id = m.role_id)))
  WHERE ((c.id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 1000)))) OR (EXISTS ( SELECT 1
   FROM ((public.members m
     JOIN public.roles r ON ((r.id = m.role_id)))
     JOIN public.class_assignments ca ON ((ca.role_id = m.role_id)))
  WHERE ((ca.class_id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 500)))))));


--
-- Name: students students_select; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY students_select ON public.students FOR SELECT USING (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND (c.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))) AND ((EXISTS ( SELECT 1
   FROM ((public.classes c
     JOIN public.members m ON ((m.org_id = c.org_id)))
     JOIN public.roles r ON ((r.id = m.role_id)))
  WHERE ((c.id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 1000)))) OR (EXISTS ( SELECT 1
   FROM ((public.members m
     JOIN public.roles r ON ((r.id = m.role_id)))
     JOIN public.class_assignments ca ON ((ca.role_id = m.role_id)))
  WHERE ((ca.class_id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 500)))))));


--
-- Name: students students_update; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY students_update ON public.students FOR UPDATE USING (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND (c.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))) AND ((EXISTS ( SELECT 1
   FROM ((public.classes c
     JOIN public.members m ON ((m.org_id = c.org_id)))
     JOIN public.roles r ON ((r.id = m.role_id)))
  WHERE ((c.id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 1000)))) OR (EXISTS ( SELECT 1
   FROM ((public.members m
     JOIN public.roles r ON ((r.id = m.role_id)))
     JOIN public.class_assignments ca ON ((ca.role_id = m.role_id)))
  WHERE ((ca.class_id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 500))))))) WITH CHECK (((EXISTS ( SELECT 1
   FROM public.classes c
  WHERE ((c.id = students.class_id) AND (c.org_id IN ( SELECT public.get_my_org_ids() AS get_my_org_ids))))) AND ((EXISTS ( SELECT 1
   FROM ((public.classes c
     JOIN public.members m ON ((m.org_id = c.org_id)))
     JOIN public.roles r ON ((r.id = m.role_id)))
  WHERE ((c.id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 1000)))) OR (EXISTS ( SELECT 1
   FROM ((public.members m
     JOIN public.roles r ON ((r.id = m.role_id)))
     JOIN public.class_assignments ca ON ((ca.role_id = m.role_id)))
  WHERE ((ca.class_id = students.class_id) AND (m.user_id = auth.uid()) AND (r.level >= 500)))))));


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT USAGE ON SCHEMA public TO postgres;
GRANT USAGE ON SCHEMA public TO anon;
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA public TO service_role;


--
-- Name: FUNCTION auto_create_no_role(); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.auto_create_no_role() TO anon;
GRANT ALL ON FUNCTION public.auto_create_no_role() TO authenticated;
GRANT ALL ON FUNCTION public.auto_create_no_role() TO service_role;


--
-- Name: FUNCTION create_organization_with_owner(p_org_name text, p_owner_user_id uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.create_organization_with_owner(p_org_name text, p_owner_user_id uuid) TO anon;
GRANT ALL ON FUNCTION public.create_organization_with_owner(p_org_name text, p_owner_user_id uuid) TO authenticated;
GRANT ALL ON FUNCTION public.create_organization_with_owner(p_org_name text, p_owner_user_id uuid) TO service_role;


--
-- Name: FUNCTION ensure_no_role_exists(p_org_id uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.ensure_no_role_exists(p_org_id uuid) TO anon;
GRANT ALL ON FUNCTION public.ensure_no_role_exists(p_org_id uuid) TO authenticated;
GRANT ALL ON FUNCTION public.ensure_no_role_exists(p_org_id uuid) TO service_role;


--
-- Name: FUNCTION get_my_member_id_in_org(org_uuid uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.get_my_member_id_in_org(org_uuid uuid) TO anon;
GRANT ALL ON FUNCTION public.get_my_member_id_in_org(org_uuid uuid) TO authenticated;
GRANT ALL ON FUNCTION public.get_my_member_id_in_org(org_uuid uuid) TO service_role;


--
-- Name: FUNCTION get_my_org_ids(); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.get_my_org_ids() TO anon;
GRANT ALL ON FUNCTION public.get_my_org_ids() TO authenticated;
GRANT ALL ON FUNCTION public.get_my_org_ids() TO service_role;


--
-- Name: FUNCTION get_my_role_level_in_org(org_uuid uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.get_my_role_level_in_org(org_uuid uuid) TO anon;
GRANT ALL ON FUNCTION public.get_my_role_level_in_org(org_uuid uuid) TO authenticated;
GRANT ALL ON FUNCTION public.get_my_role_level_in_org(org_uuid uuid) TO service_role;


--
-- Name: FUNCTION handle_new_user(); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.handle_new_user() TO anon;
GRANT ALL ON FUNCTION public.handle_new_user() TO authenticated;
GRANT ALL ON FUNCTION public.handle_new_user() TO service_role;


--
-- Name: FUNCTION has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer) TO anon;
GRANT ALL ON FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer) TO authenticated;
GRANT ALL ON FUNCTION public.has_class_access(p_class_id uuid, p_user_id uuid, p_min_level integer) TO service_role;


--
-- Name: FUNCTION has_role_level_in_org(org_uuid uuid, min_level integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.has_role_level_in_org(org_uuid uuid, min_level integer) TO anon;
GRANT ALL ON FUNCTION public.has_role_level_in_org(org_uuid uuid, min_level integer) TO authenticated;
GRANT ALL ON FUNCTION public.has_role_level_in_org(org_uuid uuid, min_level integer) TO service_role;


--
-- Name: FUNCTION is_class_teacher(class_uuid uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.is_class_teacher(class_uuid uuid) TO anon;
GRANT ALL ON FUNCTION public.is_class_teacher(class_uuid uuid) TO authenticated;
GRANT ALL ON FUNCTION public.is_class_teacher(class_uuid uuid) TO service_role;


--
-- Name: FUNCTION is_org_member(org_uuid uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.is_org_member(org_uuid uuid) TO anon;
GRANT ALL ON FUNCTION public.is_org_member(org_uuid uuid) TO authenticated;
GRANT ALL ON FUNCTION public.is_org_member(org_uuid uuid) TO service_role;


--
-- Name: FUNCTION is_org_owner(org_uuid uuid); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.is_org_owner(org_uuid uuid) TO anon;
GRANT ALL ON FUNCTION public.is_org_owner(org_uuid uuid) TO authenticated;
GRANT ALL ON FUNCTION public.is_org_owner(org_uuid uuid) TO service_role;


--
-- Name: FUNCTION sync_user_to_profile(user_email text); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.sync_user_to_profile(user_email text) TO anon;
GRANT ALL ON FUNCTION public.sync_user_to_profile(user_email text) TO authenticated;
GRANT ALL ON FUNCTION public.sync_user_to_profile(user_email text) TO service_role;


--
-- Name: TABLE attendance_records; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.attendance_records TO anon;
GRANT ALL ON TABLE public.attendance_records TO authenticated;
GRANT ALL ON TABLE public.attendance_records TO service_role;


--
-- Name: TABLE class_assignments; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.class_assignments TO anon;
GRANT ALL ON TABLE public.class_assignments TO authenticated;
GRANT ALL ON TABLE public.class_assignments TO service_role;


--
-- Name: TABLE classes; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.classes TO anon;
GRANT ALL ON TABLE public.classes TO authenticated;
GRANT ALL ON TABLE public.classes TO service_role;


--
-- Name: TABLE members; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.members TO anon;
GRANT ALL ON TABLE public.members TO authenticated;
GRANT ALL ON TABLE public.members TO service_role;


--
-- Name: TABLE organizations; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.organizations TO anon;
GRANT ALL ON TABLE public.organizations TO authenticated;
GRANT ALL ON TABLE public.organizations TO service_role;


--
-- Name: TABLE poll_options; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.poll_options TO anon;
GRANT ALL ON TABLE public.poll_options TO authenticated;
GRANT ALL ON TABLE public.poll_options TO service_role;


--
-- Name: TABLE poll_votes; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.poll_votes TO anon;
GRANT ALL ON TABLE public.poll_votes TO authenticated;
GRANT ALL ON TABLE public.poll_votes TO service_role;


--
-- Name: TABLE post_likes; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.post_likes TO anon;
GRANT ALL ON TABLE public.post_likes TO authenticated;
GRANT ALL ON TABLE public.post_likes TO service_role;


--
-- Name: TABLE posts; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.posts TO anon;
GRANT ALL ON TABLE public.posts TO authenticated;
GRANT ALL ON TABLE public.posts TO service_role;


--
-- Name: TABLE profiles; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.profiles TO anon;
GRANT ALL ON TABLE public.profiles TO authenticated;
GRANT ALL ON TABLE public.profiles TO service_role;


--
-- Name: TABLE roles; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.roles TO anon;
GRANT ALL ON TABLE public.roles TO authenticated;
GRANT ALL ON TABLE public.roles TO service_role;


--
-- Name: TABLE students; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.students TO anon;
GRANT ALL ON TABLE public.students TO authenticated;
GRANT ALL ON TABLE public.students TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: supabase_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: supabase_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: supabase_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO service_role;


--
-- PostgreSQL database dump complete
--

\unrestrict YOy2XhfjbaKwgL4fGL7owafA5Pxa6Da7fhTrXeGbzJW13OBFnyhyiEdTSwBeQGT

