# Perch

A calm, offline-first house-hunting companion for Android. Perch keeps every home you are considering — photos, price, specs, listing and map links, agent contact and notes — in one private place on your phone, and tracks each one from *Saved* through *Offer made*.

Built with Flutter. No account, no backend, no tracking, no network permission.

## What it does

- **Shortlist homes at a glance** — a cover photo, price, title, address, beds/baths/area and the current stage on each card. Search across names, addresses, notes and contacts; filter by stage; sort by newest, recently updated or price.
- **Remember the details** — price, beds, baths, area, listing URL, Google Maps link (or just the address, which becomes a Maps search), agent name, role, phone, email and free-form notes.
- **Photos** — add several from the gallery, tap any photo to make it the cover, remove ones you don't want, and tap a photo in the detail gallery for a full-screen pinch-to-zoom viewer. Photos are copied into Perch's own storage, so the app never depends on temporary gallery files.
- **Track the journey** — Saved → Contacted → Tour booked → Visited → Offer made, with *Passed* as a gentle side exit. Move a home forward from its detail screen's tracker or the "Change" sheet. Every change is one tap and saves instantly.
- **One-tap actions** — open the listing, open in Google Maps (a link saved on the home always wins over an address search), call, email, or copy the address.
- **Explore with a sample home** — a brand-new collection offers "Cedar Lane Retreat" so you can try everything in one tap; it can be edited or deleted like any other home.
- **Private by design** — everything is stored as a single JSON file plus a photos folder inside the app's documents directory. Writes are atomic (temp file + rename), a failed save rolls back, and deleting a home removes its copied photos.

## Statuses

| Stage | Label shown | Meaning |
| --- | --- | --- |
| `saved` | Saved | On the shortlist |
| `contacted` | Contacted | Reached out to the agent |
| `tourBooked` | Tour booked | A viewing is scheduled |
| `visited` | Visited | You have seen it |
| `offerMade` | Offer made | An offer is on the table |
| `passed` | Passed | Moving on — shown as a side note |

## Project layout

```
lib/
  main.dart, app.dart          App entry, theme wiring, HouseStoreScope
  models/house.dart            House + HouseStatus, JSON, copyWith, display helpers
  data/
    house_repository.dart      HouseRepository interface + FileHouseRepository (JSON + photos)
    house_store.dart           ChangeNotifier store with rollback on failure
    sample_house.dart          Bundled "Cedar Lane Retreat" example
  domain/house_query.dart      Pure search / filter / sort + status counts
  screens/
    home_screen.dart           Header, search, filters, sort, list, empty state
    house_detail_screen.dart   Photo gallery, progress tracker, links, contact, notes
    house_form_screen.dart     Add / edit form, photo strip, validation, discard guard
    photo_viewer_screen.dart   Full-screen swipe + pinch-to-zoom gallery
  widgets/                     Brand mark, cards, pills, tracker, dialogs, snackbars
  theme/                       Colors, typography, status styles
  utils/                       Formatters, link/phone/email helpers, actions
assets/
  fonts/                       Bundled Manrope + Fraunces (variable fonts instanced to static)
  branding/                    App icon, adaptive foreground, mark
  sample-*.jpg                 Bundled sample photos
tool/
  generate_branding.py         Regenerates branding assets (Python + Pillow)
  branding_preview.png         Preview sheet of the generated marks
test/                          Unit + widget tests (38 tests)
```

## Run and build

Requires Flutter 3.47+ (Dart 3.13+) and the Android SDK.

```bash
flutter pub get
flutter test              # unit + widget tests
flutter run               # on a connected device or emulator
flutter build apk --release
```

The release APK is written to `build/app/outputs/flutter-apk/app-release.apk` (also copied to `dist/Perch-1.0.0.apk`).

## Storage & privacy

On Android, data lives in the app's private documents directory:

```
<app documents>/perch/perch_homes.json     homes (versioned envelope, pretty-printed UTF-8)
<app documents>/perch/photos/              imported photos
```

The manifest requests no internet or storage permissions. URLs are opened via the system browser/maps app, phone numbers via the dialer and email via the mail app — Perch never handles credentials. Pasting shared text that contains a listing link works too: the first URL in the text is extracted automatically.

## Credits

- Sample photos are from [Unsplash](https://unsplash.com) (photos `photo-1600585154340-be6161a56a0c`, `photo-1600566753190-17f0baa2a6c3`, `photo-1600607687920-4e2a09cf159d`) and are bundled only for the optional sample home.
- Fonts: [Manrope](https://fonts.google.com/specimen/Manrope) and [Fraunces](https://fonts.google.com/specimen/Fraunces) (SIL Open Font License 1.1), bundled as static instances.
- Icons: Material Symbols bundled with Flutter.
