create extension if not exists "pgcrypto";
create type public.course_status as enum ('draft','published','archived');
create type public.member_role as enum ('owner','admin','designer','trainer','analyst');

create table public.organizations (id uuid primary key default gen_random_uuid(), name text not null, slug text unique not null, created_at timestamptz not null default now());
create table public.profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text, avatar_url text, created_at timestamptz not null default now());
create table public.organization_members (organization_id uuid references public.organizations(id) on delete cascade, user_id uuid references public.profiles(id) on delete cascade, role member_role not null default 'designer', primary key (organization_id,user_id));
create table public.themes (id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade, name text not null, settings jsonb not null default '{}', created_at timestamptz not null default now());
create table public.courses (id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade, owner_id uuid not null references public.profiles(id), title text not null, description text, slug text unique not null, status course_status not null default 'draft', language text not null default 'en', estimated_minutes int, theme_id uuid references public.themes(id), access_settings jsonb not null default '{}', completion_rules jsonb not null default '{}', published_version_id uuid, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.course_versions (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses(id) on delete cascade, version int not null, snapshot jsonb not null default '{}', published_at timestamptz, created_at timestamptz not null default now(), unique(course_id,version));
alter table public.courses add constraint courses_published_version_fk foreign key (published_version_id) references public.course_versions(id);
create table public.cards (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses(id) on delete cascade, type text not null, position int not null, content jsonb not null default '{}', settings jsonb not null default '{}', required boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(course_id,position));
create table public.learners (id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade, name text, email text, external_id text, created_at timestamptz not null default now());
create table public.enrollments (id uuid primary key default gen_random_uuid(), learner_id uuid not null references public.learners(id) on delete cascade, course_id uuid not null references public.courses(id) on delete cascade, status text not null default 'invited', enrolled_at timestamptz not null default now(), unique(learner_id,course_id));
create table public.learner_sessions (id uuid primary key default gen_random_uuid(), learner_id uuid references public.learners(id), course_id uuid not null references public.courses(id), started_at timestamptz not null default now(), ended_at timestamptz, metadata jsonb not null default '{}');
create table public.events (id uuid primary key default gen_random_uuid(), learner_id uuid references public.learners(id), course_id uuid not null references public.courses(id), card_id uuid references public.cards(id), event_type text not null, event_data jsonb not null default '{}', session_id uuid references public.learner_sessions(id), created_at timestamptz not null default now());
create table public.quiz_attempts (id uuid primary key default gen_random_uuid(), learner_id uuid references public.learners(id), course_id uuid not null references public.courses(id), card_id uuid not null references public.cards(id), score numeric, passed boolean, attempt_number int not null default 1, created_at timestamptz not null default now());
create table public.responses (id uuid primary key default gen_random_uuid(), learner_id uuid references public.learners(id), card_id uuid not null references public.cards(id), response jsonb not null, created_at timestamptz not null default now());
create table public.course_completions (id uuid primary key default gen_random_uuid(), learner_id uuid not null references public.learners(id), course_id uuid not null references public.courses(id), score numeric, completed_at timestamptz not null default now(), unique(learner_id,course_id));
create table public.assets (id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id), storage_path text not null, mime_type text, size_bytes bigint, created_at timestamptz not null default now());
create table public.learning_paths (id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id), title text not null, settings jsonb not null default '{}', created_at timestamptz not null default now());
create table public.learning_path_courses (learning_path_id uuid references public.learning_paths(id) on delete cascade, course_id uuid references public.courses(id) on delete cascade, position int not null, delay_hours int not null default 0, primary key(learning_path_id,course_id));

create index cards_course_position_idx on public.cards(course_id,position);
create index events_course_created_idx on public.events(course_id,created_at desc);
create index events_session_idx on public.events(session_id);
create index learners_org_email_idx on public.learners(organization_id,email);

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.courses enable row level security;
alter table public.cards enable row level security;
alter table public.course_versions enable row level security;
create policy "members read organization" on public.organizations for select using (exists(select 1 from public.organization_members m where m.organization_id=id and m.user_id=auth.uid()));
create policy "members manage courses" on public.courses for all using (exists(select 1 from public.organization_members m where m.organization_id=courses.organization_id and m.user_id=auth.uid())) with check (exists(select 1 from public.organization_members m where m.organization_id=courses.organization_id and m.user_id=auth.uid()));
create policy "members manage cards" on public.cards for all using (exists(select 1 from public.courses c join public.organization_members m on m.organization_id=c.organization_id where c.id=cards.course_id and m.user_id=auth.uid())) with check (exists(select 1 from public.courses c join public.organization_members m on m.organization_id=c.organization_id where c.id=cards.course_id and m.user_id=auth.uid()));

-- Harden every exposed table. Learner writes should go through validated server
-- endpoints using the service role; no anonymous table access is granted here.
alter table public.profiles enable row level security;
alter table public.themes enable row level security;
alter table public.learners enable row level security;
alter table public.enrollments enable row level security;
alter table public.learner_sessions enable row level security;
alter table public.events enable row level security;
alter table public.quiz_attempts enable row level security;
alter table public.responses enable row level security;
alter table public.course_completions enable row level security;
alter table public.assets enable row level security;
alter table public.learning_paths enable row level security;
alter table public.learning_path_courses enable row level security;

create or replace function public.is_org_member(target_org uuid)
returns boolean language sql stable security definer
set search_path = public
as $$ select exists (
  select 1 from public.organization_members
  where organization_id = target_org and user_id = auth.uid()
) $$;
revoke all on function public.is_org_member(uuid) from public;
grant execute on function public.is_org_member(uuid) to authenticated;

drop policy "members read organization" on public.organizations;
drop policy "members manage courses" on public.courses;
drop policy "members manage cards" on public.cards;
create policy "members read organization" on public.organizations for select to authenticated using (public.is_org_member(id));
create policy "members read own membership" on public.organization_members for select to authenticated using (user_id = auth.uid());
create policy "users manage own profile" on public.profiles for all to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy "members manage courses" on public.courses for all to authenticated using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members manage cards" on public.cards for all to authenticated using (exists(select 1 from public.courses c where c.id=cards.course_id and public.is_org_member(c.organization_id))) with check (exists(select 1 from public.courses c where c.id=cards.course_id and public.is_org_member(c.organization_id)));
create policy "members manage versions" on public.course_versions for all to authenticated using (exists(select 1 from public.courses c where c.id=course_versions.course_id and public.is_org_member(c.organization_id))) with check (exists(select 1 from public.courses c where c.id=course_versions.course_id and public.is_org_member(c.organization_id)));
create policy "members manage themes" on public.themes for all to authenticated using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members manage learners" on public.learners for all to authenticated using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members manage assets" on public.assets for all to authenticated using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members manage paths" on public.learning_paths for all to authenticated using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members read enrollments" on public.enrollments for select to authenticated using (exists(select 1 from public.courses c where c.id=enrollments.course_id and public.is_org_member(c.organization_id)));
create policy "members read sessions" on public.learner_sessions for select to authenticated using (exists(select 1 from public.courses c where c.id=learner_sessions.course_id and public.is_org_member(c.organization_id)));
create policy "members read events" on public.events for select to authenticated using (exists(select 1 from public.courses c where c.id=events.course_id and public.is_org_member(c.organization_id)));
create policy "members read attempts" on public.quiz_attempts for select to authenticated using (exists(select 1 from public.courses c where c.id=quiz_attempts.course_id and public.is_org_member(c.organization_id)));
create policy "members read responses" on public.responses for select to authenticated using (exists(select 1 from public.cards ca join public.courses c on c.id=ca.course_id where ca.id=responses.card_id and public.is_org_member(c.organization_id)));
create policy "members read completions" on public.course_completions for select to authenticated using (exists(select 1 from public.courses c where c.id=course_completions.course_id and public.is_org_member(c.organization_id)));
create policy "members manage path courses" on public.learning_path_courses for all to authenticated using (exists(select 1 from public.learning_paths p where p.id=learning_path_courses.learning_path_id and public.is_org_member(p.organization_id))) with check (exists(select 1 from public.learning_paths p where p.id=learning_path_courses.learning_path_id and public.is_org_member(p.organization_id)));
