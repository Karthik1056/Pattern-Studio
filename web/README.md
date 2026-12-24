# Pattern Studio Web

React + Vite + TypeScript web client for Pattern Studio. It connects through same-origin `/api/pattern-studio` routes.

## Run Locally

```bash
cd web
npm install
export PATTERN_STUDIO_DEV_API=http://localhost:3000
npm run dev
```

Open `http://localhost:5173`. Set `PATTERN_STUDIO_DEV_API` to your running API origin. In PowerShell, use `$env:PATTERN_STUDIO_DEV_API = 'http://localhost:3000'`. Configure the variable before starting Vite or previewing the build.

## Build

```bash
npm run typecheck
npm run build
npm run preview
```

## Notes

- Uses the same `taxonomy.json`, `sheets.json`, and bundled `PatrickHand-Regular.ttf` font as `apps/mobile`.
- Deploy with `web/` as the Vercel project root. Set `PATTERN_STUDIO_API_ORIGIN` to the upstream HTTPS API origin in the web project's server-side environment and redeploy. The browser uses relative API paths.
- `ProblemPage` separates `Question`, `Constraints`, and `Example 1/2/3` in neobrutalist boxes and drops standalone `Hint`/`Input`/`Output` sections, timers, and `Copy log template` / `Hints`.
