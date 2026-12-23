# Blood Donation Admin Web

Admin console for the Blood Donation platform. See `../DESIGN.md` for the design and `../docs/shared-contract.md` for the data rules shared with the two apps.

## Prerequisites
- Node.js 20+
- pnpm 9+
- A Firebase project (the same one used by the mobile apps)

## Setup
1. `pnpm install`
2. Copy `.env.local.example` to `.env.local` and fill in Firebase Web config from the console.

## Develop
- `pnpm dev` — runs on http://localhost:3000
- `pnpm test` — unit tests (Vitest)
- `pnpm test:e2e` — Playwright e2e

## Build
- `pnpm build` — static export into `out/`

## Deploy
- From this folder: `pnpm dlx firebase-tools deploy --only hosting`
  (or wire `firebase-tools` at the repo root with multi-target hosting later)
