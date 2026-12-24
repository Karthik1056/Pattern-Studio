# Pattern Studio accounts

Pattern Studio supports email/password registration and sign-in. The API uses the authenticated account for attempts, solutions, custom patterns, sheet changes, and sync revisions. Bundled sheets and taxonomy are available to every account.

## Configure the backend

Apply the Pattern Studio Prisma migrations in the Cache Money API workspace. Create an account with your email and a password of at least 12 characters. Email verification and password reset are outside this implementation.

## Try locally

- Start the migrated Cache Money API. For an Android emulator and a debug APK, use **Connection settings** on the sign-in screen and enter `http://10.0.2.2:3000` if the API runs on host port 3000. Use a reachable HTTPS API for a physical device.
- To bundle a default, set `PATTERN_STUDIO_ANDROID_API_URL` to the public HTTPS API or web proxy origin before building the Android app. Sign in again after changing the server.
- For the web client, set `PATTERN_STUDIO_DEV_API` to the backend URL in the shell before running `npm run dev` in `web/`.
- Create two accounts and solve the same problem in one. It should be marked solved only for that account. Sign out between accounts.

## Preserve legacy progress

Before deploying, export a backup from the current shared installation and keep a database backup. Review the export if multiple people used the shared owner. The new API leaves the legacy rows in PostgreSQL and gives each newly registered account its own owner. Restore the approved backup while signed into the account that should own it.
