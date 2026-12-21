# SmartExpense AI — Miza AI

**[Download Android APK (v1.0.0)](https://github.com/samya-dev/smartexpense-ai/releases/latest)**

SmartExpense AI (Miza AI) is a mobile expense-tracking application for students, with MAD as the primary currency.

## Architecture

### Frontend (`frontend/`)

- Flutter and Dart
- `Provider` for application state
- Local SQLite persistence for offline-first expense tracking
- Google ML Kit on-device text recognition for receipt OCR
- Flutter Android/iOS application and widgets

### Backend (`supabase/`)

- Supabase Auth
- Supabase/PostgreSQL
- Row-Level Security policies in `supabase/migrations/`
- Deno TypeScript Edge Functions:
  - `nour-chat`
  - `scan-receipt`
- Google Gemini for Nour chat and receipt extraction

The repository does not use the legacy FastAPI/SQLAlchemy/Docker backend described in earlier versions of this document.

## Data and synchronization strategy

The app prioritizes local SQLite data when cloud services are unavailable. After authenticated Supabase sign-in, the app performs cloud hydration to load the user's cloud expenses and other supported state into the local application.

Local SQLite remains usable offline. Authenticated operations can synchronize supported data to Supabase, subject to network and account availability. Multi-device conflict resolution (including deterministic merge rules and concurrent-edit handling) is a planned v1.1 enhancement and is not yet implemented as a complete synchronization system.

## Prerequisites

- A recent stable Flutter SDK and Dart SDK
- Android Studio/emulator or an Android/iOS physical device
- Node.js and npm for running Supabase CLI commands through `npx`
- A Supabase project and access to its CLI/project configuration
- Supabase secrets for the Edge Functions, including `GEMINI_API_KEY`

iOS builds require macOS and Xcode. Android native sources are included in this repository.

## Frontend setup

From the repository root:

```powershell
cd frontend
flutter pub get
flutter run
```

Validate the frontend:

```powershell
cd frontend
flutter analyze
flutter test
```

The `scripts/bootstrap_flutter.ps1` or `scripts/bootstrap_flutter.sh` script may be used to prepare native projects and packages in environments where those projects need to be regenerated.

## Supabase setup

The SQL in `supabase/migrations/20261220000000_schema.sql` creates the application tables and Row-Level Security policies. Apply migrations using the Supabase workflow for the target project, for example:

```powershell
npx supabase db push
```

Configure the required Edge Function secret in the Supabase project:

```powershell
npx supabase secrets set GEMINI_API_KEY=<your-key>
```

Deploy the Edge Functions:

```powershell
npx supabase functions deploy
```

This deploys the functions configured under `supabase/functions/`, including `nour-chat` and `scan-receipt`. Individual functions can also be deployed by passing their function names to the same command.

The CLI and project-specific access requirements must be configured for the selected Supabase project. Review [supabase/config.jsonc](supabase/config.jsonc) for local CLI configuration.

## Features

- Onboarding and profile setup
- Dashboard, expense list, filtering, and expense entry
- Strict No-Credit budget engine, Safe Daily allowance, and category spending caps
- Statistics, category breakdowns, CSV export, and sharing
- Savings goals and gamification
- Nour AI financial assistant with real-time SQLite context injection, executable actions, and one-tap Undo
- Offline receipt OCR with Google ML Kit and automatic multi-category receipt splitting
- EN/FR/AR interface support
- Light, dark, and system themes

## Known limitations

- SQLite and Supabase are not a fully bidirectional, conflict-free synchronization system.
- Multi-device concurrent edits, deterministic conflict resolution, and offline delete reconciliation are not complete.
- Several displayed strings remain untranslated.
- Planned v1.1 updates: self-service Forgot Password recovery, Arabic/handwritten receipt OCR, and Nour AI voice input.
- Production deployments require secure Supabase configuration, appropriate secrets, backups, migration testing, and provider/API quota monitoring.

## Repository structure

```text
smartexpense-ai/
├── frontend/                 # Flutter app, local persistence, OCR, and tests
├── scripts/                  # Local bootstrap and helper scripts
└── supabase/
    ├── migrations/           # Versioned PostgreSQL schema and RLS
    ├── functions/nour-chat/  # Nour Edge Function
    └── functions/scan-receipt/ # Receipt extraction Edge Function
```
