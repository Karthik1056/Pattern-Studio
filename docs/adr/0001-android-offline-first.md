# ADR 0001 · Android app and TypeScript backend

**Date** 2026-12-17  
**Status** Owner confirmed Android, Flutter/Dart, Node.js/TypeScript, Prisma ORM, and Prisma Postgres. The supporting choices below are proposed for Phase 0 approval.

The Prisma, Postgres, synchronization and hosting proposals below are historical. [Current V1 decisions](../../PLAN.md#current-v1-decisions) specify Android SQLite and an optional generation proxy with its own SQLite budget.

## App and storage

- Place the Android app in `apps/mobile/` and the API in `apps/api/`. Share the taxonomy seeds in `data/taxonomy/`, versioned JSON contracts at the app/API boundary, and examples in `tests/fixtures/`. Dart owns the offline logger, practice state, and UI. TypeScript owns hosted generation and server persistence.
- Choose Riverpod for state and repository dependency injection. A screen watches its state provider, while the practice repository reads and writes Drift/SQLite. Bundled taxonomy data seeds the local store on first launch. Repository streams update the UI after a save. [Riverpod](https://riverpod.dev/), [Drift platform support](https://drift.simonbinder.eu/platforms/), [Flutter offline-first architecture](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- Use Prisma Migrate for server schema changes and Drift migrations for Android. Run migration tests against an existing local database and an empty PostgreSQL database. Pin the toolchain and dependency versions when scaffolding. Follow the version-specific Prisma connection and migration commands. [Prisma Postgres connections](https://www.prisma.io/docs/postgres/database/connecting-to-your-database)

SQLite fits one Android learner with tens of thousands of attempts given indexed reads and paginated history. Benchmark at 50,000 attempts on the target device, including seed load, search, recent history, and export. PostgreSQL handles server transactions and shared state when sync is added. Auth, conflict handling, and the offline outbox add complexity independently of the SQL engine.

## API and generation

- Use a small Fastify API with validated request and response schemas. Authenticate generation requests, apply a per-account budget and one in-flight generation per account, and keep provider secrets on the server. Hosting remains undecided. A local server and Android emulator can exercise the same API contracts before deployment.
- Try a configurable Gemini text model that supports structured output and is available on the owner's free tier. Validate all ten slots on the server and revalidate imports on Android. Both **Generate 10** and **Copy prompt** produce the same batch envelope. Keep generation payloads limited to the selected taxonomy context and requested ladder. [Gemini structured output](https://aistudio.google.com/docs/structured-output), [Gemini rate limits](https://aistudio.google.com/docs/rate-limits)
- Document offline, unauthorized, quota, timeout, and invalid-batch states in the flow. Retrying a generation uses the same request ID. Route quota or provider failures to the copy-prompt action with the current draft intact.
- Use deterministic parsing and manual label confirmation in Phase 1. Keep practice records on-device by default. Gemini's free-tier pricing page lists submitted data as used for product improvement. Send public taxonomy fields for generation. Design for a sync outbox and stable IDs now. Plan the first cloud practice replication milestone separately from the Phase 1 generation endpoint. [Gemini pricing and data use](https://aistudio.google.com/docs/pricing#gemini-3.5-flash-lite)

## Reminders · Phase 3

Start with best-effort on-device notifications. Request permission when enabled, check Daily Card completion and quiet hours, and persist a local date deduplication key. Device scheduling can drift under power restrictions. Push or email requires hosted scheduling and the owner's channel preference. [Android notification permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission), [Android alarm scheduling](https://developer.android.com/develop/background-work/services/alarms)
