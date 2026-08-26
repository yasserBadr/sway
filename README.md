# Sway

An original, mobile-first microlearning authoring MVP built with Next.js and TypeScript.

## Run locally

```bash
npm install
npm run dev
```

Open `http://localhost:3000`. The interactive demo includes the dashboard, course builder, live learner preview, publishing/QR flow, autosave feedback, and analytics.

`supabase/schema.sql` contains the multi-tenant PostgreSQL model, indexes, versioning structure, and row-level-security policies. The UI is explicitly a local prototype and stores builder changes in versioned browser storage so edits survive refreshes. It does not yet connect to Supabase.

See `AUDIT_REPORT.md` for the tested status and production blockers.
