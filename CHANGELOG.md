# Changelog

## Module 3 — database foundation (prepared, pending verification)
- Added atomic schema migration for 21 API tables, 7 internal tables, constraints, indexes and reference data.
- Added explicit read grants, RLS policies and private authorization helpers, with no client writes.
- Added a schema version health RPC and a minimal live connection check to App.tsx.
- Added SQL verification and project record documents.
- No dependency or lockfile changes. No accounts, game sessions, business RPCs, scheduled jobs or Realtime configuration added.

## Module 2 — initialization (user verified)
- Vite/React/TypeScript/Phaser/Supabase dependencies, reference game config, setup UI and CI.
- GitHub Actions npm 10 dependency resolution failure addressed by npm 11 upgrade. User successfully ran the cloud checks and deployed to Vercel.
