# 🚇 NapNav

> **Never Miss Your Stop Again.** — A cross-platform, location-based commuter destination alarm built with Flutter on a zero-cost infrastructure.

NapNav tracks your live GPS position during transit and wakes you up precisely as you approach your destination—even across multi-leg journeys, underground dead zones, and noisy commutes.

---

## ✨ Key Features

- **Multi-Stop Waypoint Tracking:** Add sequential waypoints for multi-leg commutes. Reaching an intermediate stop triggers a transfer alert and automatically advances tracking to the next leg.
- **Intelligent Audio & Haptic Pre-Wake:** Triggers gentle silent haptics 500m before arrival, followed by escalating stereo-bouncing synthetic alarms designed to cut through active noise-canceling headphones.
- **Dead-Zone Fallback Algorithm:** Automatically switches to a velocity-based ETA countdown (`d = v × t`) if GPS signal is lost for more than 5 minutes in tunnels or underground transit.
- **Bluetooth Anti-Loss Tether:** Pairs with your laptop, smartwatch, or earbuds via BLE (`flutter_blue_plus`) and fires an SOS vibration + warning banner if a tethered device is disconnected when you dismiss your final alarm.
- **Encrypted Offline Routes:** Saves complex multi-stop routes locally using AES-256 encrypted SQLite (`sqflite_sqlcipher`) with frequency-based sorting, swipe-to-delete, and one-tap deployment.
- **Zero-Cost Cloud Backup:** Optional encrypted backup to the user's own Google Drive (`googleapis` + `google_sign_in`) with scheduled background sync (`workmanager`).
- **iOS 16.1+ Dynamic Island & Live Activities:** Displays real-time distance remaining, ETA, and progress on the Lock Screen and Dynamic Island via `ActivityKit` runtime checks while maintaining iOS 13.0+ compatibility.
- **Background Reliability:** Uses Android foreground services with WakeLocks (`flutter_foreground_task`) and iOS background location/BLE entitlements so the OS never kills tracking mid-transit.
- **Liquid Glass UI:** Custom glassmorphic interface (`BackdropFilter`, `flutter_animate`) with contextual **Transit Mode** dark theming to reduce glare.

---

## 🛠 Tech Stack

| Category | Technologies |
| :--- | :--- |
| **Frontend / Framework** | Flutter (Dart `>=3.2.0 <4.0.0`), `flutter_animate`, `google_fonts` (Inter) |
| **State Management** | Riverpod (`flutter_riverpod`) |
| **Maps & Location** | `google_maps_flutter`, `geolocator`, OpenStreetMap Nominatim (debounced geocoding), `dio` |
| **Database & Security** | `sqflite_sqlcipher` (AES-256 SQLite), `flutter_secure_storage`, `shared_preferences`, `local_auth` |
| **Hardware & OS** | `flutter_blue_plus` (BLE), `live_activities` (iOS Dynamic Island), `flutter_foreground_task`, `workmanager`, `flutter_activity_recognition` |
| **Audio & Notifications** | `audioplayers`, `audio_session`, `flutter_tts`, `vibration`, `flutter_local_notifications` |
| **Cloud Backup** | `google_sign_in`, `googleapis`, `archive`, `connectivity_plus` |

---

## 📁 Project Structure

```text
lib/
├── main.dart                  # App entry point & Riverpod scope
├── models/                    # Data models (waypoints, saved routes, POI, traffic)
├── providers/                 # Riverpod state providers (tracking, trip, settings, routes)
├── screens/                   # App screens (Home, Tracking, Alarm, Saved Routes, Settings, etc.)
├── services/                  # Core services (GPS, BLE, SQLCipher DB, Cloud Sync, Tone Generator)
├── utils/                     # Constants, map styles, permission helpers
└── widgets/                   # Liquid Glass UI components & modal sheets
```

---

## 🚀 Installation & Setup

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>=3.2.0`)
- Android Studio / Xcode (for mobile builds)
- A Google Maps API key (configured in your Android `AndroidManifest.xml` / iOS `AppDelegate.swift` if using Google Maps tiles)

### Steps
1. **Clone the repository:**
   ```bash
   git clone https://github.com/muhammadsaim9089-byte/NapNav.git
   cd NapNav
   ```
2. **Install dependencies:**
   ```bash
   flutter pub get
   ```
3. **Run the app:**
   ```bash
   flutter run
   ```

---

## 📸 Screenshots & Demo

> *Screenshots and demo GIFs coming soon.*

---

## 🤝 Contributing

Contributions, issues, and feature requests are welcome! Feel free to open an issue or submit a pull request.

---

## 📄 License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.

---

## 👤 Author

**Muhammad Saim**
- GitHub: [@muhammadsaim9089-byte](https://github.com/muhammadsaim9089-byte)
