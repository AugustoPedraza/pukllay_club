# PukllayClub

Spanish-language board-game catalog for a board-game club (~400 games), with a staff admin
(`/admin`) for the ludoteca, shelves and curated Destacados. Live at https://pukllay.club. The UX
must teach board-game concepts (weight, mechanics, themes) in plain Spanish, not assume them.

## Stack

- Elixir 1.19 / OTP 28, Phoenix 1.8 + LiveView 1.2, one Phoenix app (no umbrella)
- PostgreSQL 17 (pgvector image) via Ecto; Oban for background jobs; Req for HTTP (BGG API)
- Tailwind + daisyUI, esbuild; Sentry for errors and logs
- Deploy: Docker + Kamal to a single GCP e2-micro behind kamal-proxy (TLS). Nightly `pg_dump`
  to Cloudflare R2 (`.github/workflows/backup.yml`)

Flag before deviating from this stack.

## Commands

- `mix setup`: deps, database (create, migrate, seed) and assets
- `mix phx.server`: run locally
- `mix test`: test suite
- `mix quality`: the full gate (audits, format + Styler, credo, sobelow, tests). Run it before
  every commit; CI runs the same thing

## Repo rules

- `main` is protected: every change lands through a PR to `main`, never a direct push.
- A PR merges only with the CI `quality` check green. No admin/force merges. Merging to `main`
  re-runs `quality` before build and deploy.
- After a PR merges, sync local `main` with `git fetch origin && git checkout main && git merge
  --ff-only origin/main` before starting new work.

## Where to look

- `AGENTS.md`: agent conventions: TDD loop, `mix quality` order, Styler review, crawler-head
  checks, catalog data rules, authentication, Elixir/Phoenix usage rules.
- `docs/runbooks/`: production operations (secrets, catalog seed, seed restore, BGG
  re-enrichment, DNS, deploy path filtering, admin rollout).
- `docs/diagnoses/` and `docs/decisions/`: past root-cause diagnoses and design decisions that
  still explain current code.
- Skills: `sketch-findings-pukllay_club` (validated visual and UX decisions, public site and admin),
  `ui-design-system`, `ux-patterns`, `ux-responsive`.
