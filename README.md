# Sway

Sway is a microlearning authoring platform for building mobile-first training experiences with cards, quizzes, polls, media, learner previews, and SCORM export.

## Highlights

- Course builder with text, image, video, audio, quiz, poll, and completion cards
- Live learner preview
- Publish flow with QR code and shareable course output
- SCORM-focused export and runtime support
- Responsive layout for desktop and mobile

## Getting started

```bash
npm install
npm run dev
```

Then open `http://localhost:3000`.

## Project structure

- `app/` - Next.js app routes and UI
- `lib/` - export and publishing logic
- `scripts/verify-scorm.mjs` - SCORM verification script
- `supabase/schema.sql` - database schema reference

## Notes

- Builder changes are stored locally in the browser so edits survive refreshes.
- The app currently works as a local prototype and does not connect to Supabase yet.
- See `AUDIT_REPORT.md` for the latest verification notes and known gaps.
