# PAKET CARE

Mobile-Based Child Immunization Notification and Tracking System for Android.

## Features

- **Three user roles:** Parent, Barangay Health Worker (BHW), Admin
- **Onboarding → Login → Registration → Role-based dashboard**
- **DOH EPI immunization schedule** auto-generated on child registration
- **Status tracking:** Upcoming, Due, Completed, Overdue
- **Defaulter identification** with SMS reminders (Semaphore API)
- **Offline support** via SQLite + sync queue
- **Supabase** backend with Row Level Security schema
- **Minimal UI** — no card-based layout; sections, lists, dividers, timeline

## Tech Stack

| Layer | Technology |
|-------|------------|
| Framework | Flutter (Android 8.0+) |
| State | Riverpod |
| Backend | Supabase (PostgreSQL + Auth) |
| Local DB | SQLite (sqflite) |
| Push | Firebase Cloud Messaging |
| SMS | Semaphore SMS API |
| Navigation | go_router |

## Project Structure

```
lib/
├── config/          # Theme, constants, app config
├── data/
│   ├── local/       # SQLite database helper
│   └── mock/        # Mock data for demo mode
├── models/          # Data models
├── providers/       # Riverpod providers
├── router/          # go_router configuration
├── screens/
│   ├── onboarding/
│   ├── auth/
│   ├── parent/      # Parent role screens
│   ├── bhw/         # BHW role screens
│   └── admin/       # Admin role screens
├── services/        # Auth, sync, SMS, schedule logic
└── widgets/         # Reusable UI components
supabase/
└── schema.sql       # PostgreSQL schema + RLS + seed vaccines
```

## Getting Started

### 1. Install dependencies

```bash
cd paket_care
flutter pub get
```

### 2. Run in mock/demo mode (default)

The app runs with mock data by default — no backend required:

```bash
flutter run
```

### 3. Demo accounts

| Role | Email / Username | Password |
|------|------------------|----------|
| Parent | maria@email.com | password123 |
| BHW | ana.bhw@email.com | password123 |
| Admin | admin@paketcare.gov | password123 |

### 4. Connect Supabase

1. Create a Supabase project
2. Run `supabase/schema.sql` in the SQL editor
3. Run with dart-defines:

```bash
flutter run --dart-define=USE_MOCK_DATA=false \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key
```

### 5. Configure Semaphore SMS

```bash
flutter run --dart-define=SEMAPHORE_API_KEY=your-api-key
```

### 6. Firebase Cloud Messaging

1. Create a Firebase project and add Android app `com.paketcare.paket_care`
2. Download `google-services.json` to `android/app/`
3. Apply Firebase Gradle plugins in Android build files

## Navigation

**Parent:** Home · Child · Schedule · Notifications · Profile

**BHW:** Home · Children · Records · Defaulters · Profile

**Admin:** Home · Users · Records · Analytics · Profile

## Database Tables

`users`, `children`, `vaccines`, `immunization_schedules`, `immunization_records`, `notifications`, `barangays`, `puroks`, `reports`, `sync_queue`

## License

Educational / capstone project use.
