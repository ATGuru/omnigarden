# OmniGarden 🌱
A mobile gardening app for US gardeners. Plan your garden, track your plants, and get personalized planting calendars based on your ZIP code and USDA hardiness zone.

**Version:** 1.0.1 Beta  
**Platform:** Android (APK from GitHub Releases)  
**Developer:** James Sutherland (AllTechGuru)  
**Contact:** guru_morgan@atguru.xyz

## Download
The current beta is 1.0.1.

[Download OmniGarden 1.0.1 Beta APK](https://github.com/ATGuru/omnigarden/releases/download/v1.0.1-beta/omnigarden-v1.0.1.apk)

Release page: https://github.com/ATGuru/omnigarden/releases/tag/v1.0.1-beta

## Screenshots
<p float="left">
  <img src="assets/screenshots/OmniGarden_Dashboard.jpg" width="18%" />
  <img src="assets/screenshots/OmniGarden_search.jpg" width="18%" />
  <img src="assets/screenshots/OmniGarden_plant.jpg" width="18%" />
  <img src="assets/screenshots/OmniGarden_plan.jpg" width="18%" />
  <img src="assets/screenshots/OmniGarden_layout.jpg" width="18%" />
  <img src="assets/screenshots/OmniGarden_journel.jpg" width="18%" />
</p>

## Features
- 🌿 Plant encyclopedia with 1,700+ vegetables, herbs, fruits, and flowers
- 🗓 Personalized planting calendar based on your ZIP code and hardiness zone
- 🏡 Garden planner with drag-and-drop square-foot grid layout
- 📔 Garden journal with photo and video support
- 📤 Export garden plans and calendars as PDF
- 🔔 Planting and harvest reminders via push notifications
- 🌙 Lunar gardening calendar
- 💾 Local garden backup and restore
- 🔒 Online accounts and cloud sync (paused until the account service is back)

## Tech Stack
- Flutter 3.41.4 for the 1.0.1 release build. Analyze and test were checked on Flutter 3.50.1 (stable, Dart 3.14.0). GitHub Actions uses the current stable channel.
- Riverpod (state management)
- Supabase (database, auth, storage)
- go_router (navigation)
- freezed (data classes)

## Target Regions
Planting calendars follow the gardener’s own ZIP code and USDA hardiness zone. Frost dates in the app cover US zones 3a through 9b.

## Running checks
`flutter test` needs a file named `.env` in this folder because the app bundles that file. The tests do not read those values or call Supabase.

1. Copy `.env.example` to `.env`. The example values are placeholders.
2. Run `flutter pub get`, then `flutter analyze --no-fatal-infos`, then `flutter test`.

GitHub Actions runs those same commands. `flutter analyze --no-fatal-infos` is the check that passes. A plain `flutter analyze` still prints notes from current stable Flutter and exits with a failure code. Most of those notes are the upcoming move from `package:flutter/material.dart` to `package:material_ui`, plus style hints such as `prefer_const`.

To open the app on a phone or emulator, replace the placeholders in `.env` with your Supabase project URL and publishable key. `.env` is gitignored. Leave it out of git.

An Android build also needs `android/key.properties` (gitignored) pointing at the upload keystore. Gradle reads that release signing block while it configures the Android project, so the file has to be present before `flutter run` or `flutter build apk`. The file was added in commit `31abc81` and removed from tracking in `d2f35b0`. The old copy is still in git history. History was left in place, and the signing settings in the project are the same as before.

## Privacy Policy
https://atguru.github.io/omnigarden-privacy/

## License
MIT License. See LICENSE.
