# Social Hub

A Flutter mobile application connecting volunteers and NGOs for community projects, volunteer hour tracking, donations, feeds, and social-impact news.

## Prerequisites

- **Flutter SDK**: Dart SDK `^3.11.1` (tested with Flutter 3.50.0 / Dart 3.14.0)
- **Firebase project** with Authentication (Email/Password) and Cloud Firestore enabled
- **NewsAPI key** (for the news feed)
- **Cloudinary account** with an unsigned upload preset (for image uploads)

## Setup

1. **Install dependencies**

   ```bash
   flutter pub get
   ```

2. **Configure environment variables**

   Copy `.env.example` to `.env` and fill in your credentials (`.env` is gitignored):

   ```bash
   cp .env.example .env
   ```

   ```env
   NEWS_API_KEY=your_newsapi_key_here
   CLOUDINARY_CLOUD_NAME=your_cloudinary_cloud_name
   CLOUDINARY_UPLOAD_PRESET=your_upload_preset
   ```

3. **Configure Firebase**

   - Place your Android `google-services.json` in `android/app/`.
   - Place your iOS `GoogleService-Info.plist` in `ios/Runner/`.
   - Deploy `firestore.rules` and `firestore.indexes.json` to your Firebase project via the Firebase Console or your CI/deployment tooling.

4. **Run the app**

   Pass `.env` via `--dart-define-from-file`:

   ```bash
   flutter run --dart-define-from-file=.env
   ```

   For release builds:

   ```bash
   flutter build apk --dart-define-from-file=.env
   flutter build ios --dart-define-from-file=.env
   ```

## Project Structure

```text
lib/
├── main.dart                     # App entry point, Firebase init, role routing
├── config/
│   └── app_config.dart           # Compile-time environment config (--dart-define)
├── theme/
│   └── theme.dart                # Colors, shadows, and route transitions
├── models/
│   └── article_model.dart        # NewsAPI article model
├── utils/
│   └── firestore_helpers.dart    # Null-safe parsing, fallbacks, URL helpers
├── widgets/
│   └── safe_network_image.dart   # SafeNetworkImage & SafeAvatar with fallbacks
├── services/
│   ├── auth_service.dart         # Firebase Auth & Firestore helpers
│   ├── news_service.dart         # NewsAPI HTTP client
│   ├── search_events.dart        # Community event search and filtering
│   ├── upload_cloudinary.dart    # Cross-platform image picker & Cloudinary upload
│   ├── future_builder.dart       # FirestoreFutureBuilder with shimmer/empty states
│   └── stream_builder.dart       # FirestoreStreamBuilder with shimmer/empty states
├── auth/
│   ├── role_selection_page.dart  # Volunteer vs. NGO entry screen
│   ├── sign_in_page.dart         # Email/password sign-in
│   └── sign_up_page.dart         # Volunteer registration (NGOs are admin-provisioned)
├── component/
│   ├── bottom_nav_bar.dart       # Volunteer bottom navigation bar
│   ├── drawer.dart               # App navigation drawer
│   └── header.dart               # Reusable screen header
├── pages/                        # Volunteer-facing screens
│   ├── main_page.dart
│   ├── home_page.dart
│   ├── community_project_page.dart
│   ├── project_detail_page.dart
│   ├── volunteer_application_page.dart
│   ├── volunteer_dashboard.dart
│   ├── view_joined_project.dart
│   ├── log_hours_page.dart
│   ├── donation_history_page.dart
│   ├── feed_page.dart
│   ├── news_page.dart
│   ├── ngo_profile_page.dart
│   ├── profile_page.dart
│   └── edit_profile_page.dart
└── admin/
    ├── admin_ops.dart            # Transactional application & hour-log operations
    └── pages/                    # NGO/admin screens
        ├── admin_dashboard_page.dart
        ├── create_event_page.dart
        ├── edit_event_page.dart
        ├── event_detail_page.dart
        ├── pending_volunteer_page.dart
        ├── volunteer_list_page.dart
        └── view_donation.dart
```

## Notes

- Volunteer sign-ups must verify their email address before their `users/{uid}` and `users_public/{uid}` profiles are created (`firestore.rules` requires `email_verified == true`).
- NGO accounts cannot be self-registered; provision `ngo/{uid}` documents via the Firebase Console with `isVerified: true`.
- Uploaded images are validated to `.jpg`, `.jpeg`, `.png`, or `.webp` and capped at 5 MB (`AppConfig.maxUploadBytes`).
- iOS photo library and camera usage descriptions are configured in `ios/Runner/Info.plist`.
- Android internet permission and app label (`Social Hub`) are configured in `android/app/src/main/AndroidManifest.xml`.