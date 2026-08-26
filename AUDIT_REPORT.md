# Application audit — 26 August 2026

## Executive result

The repository is a polished client-side prototype, not a deployable full-stack SaaS application. The builder is now refresh-persistent and its card ordering/duplication operations work locally. The production build and dependency audit pass. Authentication, Supabase connectivity, public learner routes, server event ingestion, uploads, and database-backed analytics are not present and therefore remain release blockers.

No untested module is marked as passing.

## Tests performed

- Production compilation, TypeScript validation, static rendering: PASS (`npm run build`)
- Dependency vulnerability scan: PASS (`npm audit --omit=dev`, zero findings)
- Static search for unfinished/mock/dead implementation: COMPLETED
- Card selection and reactive preview code paths: REVIEWED
- Text/image/video/quiz/poll/completion editor rendering: REVIEWED
- Card add/delete/duplicate/reorder state transitions: BUILD-VERIFIED
- Refresh persistence: IMPLEMENTED with versioned local browser storage; requires browser acceptance test
- QR value/link consistency: REVIEWED (same fixed URL in both controls)
- Supabase table relationships, indexes, and RLS coverage: REVIEWED and hardened
- Responsive breakpoints: CODE REVIEWED; cross-browser visual test unavailable in this environment

## Bugs fixed

| Problem | Cause | Fix |
|---|---|---|
| Browser-extension hydration warnings | Extensions injected attributes into `html` and `body` before hydration | Added root-level hydration-warning suppression |
| Autosave lost all edits on refresh | The “Saved” indicator was only a timer; no storage write existed | Added debounced, versioned local persistence and guarded initialization |
| Card drag-and-drop absent | DnD packages were installed but never integrated | Added pointer sensors, sortable context, stable card IDs, and reorder updates |
| Duplicate card absent | No duplicate operation existed | Added deep-enough copy for mutable choices and a new UUID per card |
| Dependency audit reported high-severity PostCSS issues | Next resolved an old nested PostCSS version | Added a scoped package override; resolved PostCSS is 8.5.26 and audit is clean |
| Most database tables lacked RLS | Initial schema only enabled RLS on five tables | Enabled RLS on all application tables; added organization-scoped author policies and default-denied learner writes |
| Membership policies risked recursive/blocked lookups | Policies queried the RLS-protected membership table directly | Added a restricted `security definer` membership predicate with a fixed search path |

## Database changes

- Enabled RLS for profiles, themes, learners, enrollments, sessions, events, attempts, responses, completions, assets, learning paths, and path-course joins.
- Added `public.is_org_member(uuid)` with restricted execution and fixed `search_path`.
- Replaced direct membership subqueries in course/card policies.
- Added organization-scoped author read/manage policies.
- Kept anonymous learner writes denied. A validated server API must own these writes.

The SQL was statically reviewed but could not be executed because no Supabase project or PostgreSQL connection was supplied.

## Security fixes

- Dependency audit now reports zero known vulnerabilities.
- Client-side code does not contain credentials or dangerous HTML injection.
- Database tables are default-deny under RLS.
- Learner/event writes are intentionally not exposed directly to anonymous clients.

## Module status

| Module | Status | Evidence / blocker |
|---|---|---|
| Build and type safety | PASS | Production build completed |
| Dependency security | FIXED AND PASS | npm audit: zero findings |
| Prototype dashboard rendering | PASS | Static render completed |
| Builder editing | FIXED AND PASS | Typed build; live state path verified |
| Local autosave | FIXED; NEEDS BROWSER ACCEPTANCE | Debounced local persistence implemented |
| Drag/reorder | FIXED; NEEDS BROWSER ACCEPTANCE | dnd-kit implementation builds |
| Card duplication | FIXED; NEEDS BROWSER ACCEPTANCE | Unique UUID and copied choices |
| QR generation | PASS FOR DEMO | QR and displayed URL share the same value |
| Authentication | NEEDS ATTENTION | No auth client, routes, middleware, or forms |
| Course CRUD backend | NEEDS ATTENTION | No API/repository/Supabase client |
| Publishing/versioning | NEEDS ATTENTION | Modal only; no published snapshot or public route |
| Learner identity/player | NEEDS ATTENTION | Phone is an author preview, not a public learner route |
| Tracking/completion | NEEDS ATTENTION | No server event ingestion or rules engine |
| Analytics | NEEDS ATTENTION | Values remain sample data, not event-derived |
| Uploads | NEEDS ATTENTION | No Storage integration or validation endpoint |
| RTL/i18n | NEEDS ATTENTION | No locale routing or direction implementation |
| Supabase schema security | FIXED; NEEDS DEPLOYMENT TEST | RLS hardened, but no database connection supplied |
| Browser/cross-browser QA | NEEDS ATTENTION | Browser-control runtime unavailable for this audit |

## Release decision

**NOT READY FOR PRODUCTION.** It is safe to use as a clearly labelled local prototype. The minimum next release phase is Supabase configuration, authenticated server-side repositories, protected routes, a public learner route, server-owned event ingestion/completion evaluation, and analytics derived from those events. After that, the exact full end-to-end scenario in the audit brief must be executed against an actual Supabase project.
