# Tech Tycoon – Module 2

Browser-only development for Gyan Mitra, 19 February 2027.

## Setup
1. Create a private GitHub repository called tech-tycoon, initialized with a README.
2. Upload the contents of this package (not the ZIP), keeping the folders intact, at the repository root. If dotfiles are omitted by the browser, add them manually. Ensure .github/workflows/ci.yml is present.
3. Commit and check the Actions tab for Tech Tycoon Checks. Download the package-lock artifact from the successful run and commit only package-lock.json to the repository root. From then on CI uses npm ci.
4. In the Supabase development project's Connect dialog obtain Project URL and the publishable key (sb_publishable_...). Never use the secret/service-role key in frontend code.
5. Import the repository into Vercel as tech-tycoon-dev. Framework preset Vite, root repository root, build npm run build, output dist, Node 22.x. Add VITE_SUPABASE_URL and VITE_SUPABASE_PUBLISHABLE_KEY as environment variables before deployment.
6. Verify the deployed landing screen reports Supabase configuration as Configured. This verifies config formatting only; database connectivity will be confirmed in Module 3.
7. Do not create database tables, accounts, or SQL yet.

No local execution required. The only commands in the workflow are run by GitHub Actions / Vercel.

## Scope
The dependency setup, foundation UI, provisional configuration and static configuration tests are included. Authentication, access control, simulation, database, NPCs, and Phaser scenes are not implemented yet. The package has not been built or tested by the author; verify cloud checks before continuing.

## Security
The browser config is public reference data, never authoritative. Backend functions will validate all writes and RLS will isolate companies. Do not upload actual .env files or secrets.
