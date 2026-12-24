# Pattern Studio Web

React + Vite + TypeScript web client for Pattern Studio, synced directly with the live `cache-money-api.vercel.app` backend.

## Run Locally

```bash
cd web
npm install
npm run dev
```

Open `http://localhost:5173`. Vite proxies `/api/*` to `https://cache-money-api.vercel.app`.

## Build

```bash
npm run typecheck
npm run build
npm run preview
```

## Notes

- Uses the same `taxonomy.json`, `sheets.json`, and bundled `PatrickHand-Regular.ttf` font as `apps/mobile`.
- `vercel.json` rewrites `/api/*` to `https://cache-money-api.vercel.app/api/*` (override with `VITE_API_URL` if needed).
- `ProblemPage` separates `Question`, `Constraints`, and `Example 1/2/3` in neobrutalist boxes and drops standalone `Hint`/`Input`/`Output` sections, timers, and `Copy log template` / `Hints`.
