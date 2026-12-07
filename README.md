# Neodym v1.0.0

**Neodym** is a zero-ads, high-performance Hi-Res local & 5-platform online music player built with Flutter for **Android 10+ (API 29+)** and **iOS 13+**, distributed directly via standalone release packages.

## Core Features
- **100% Zero-Ads**: Zero ad SDKs, zero banners, zero interstitials, and pure direct audio streaming.
- **Hi-Res Local Audio Engine**: Lossless playback (`FLAC`, `WAV`, `ALAC`, `MP3`, `M4A`) with `Hi-Res Direct Output Mode`, 5-band Equalizer, Bass Boost, Reverb, Virtualizer, Loudness Normalization, Crossfade, Skip Silence, and Tempo/Pitch control.
- **5-Platform No-Login Online Discovery**: Search and stream across **YouTube Music**, **Deezer**, **Apple Music**, **Spotify**, and **SoundCloud** with resilient 3-tier stream resolution, dynamic YouTube Music-style Home recommendations, and 1-tap **Start Radio**.
- **Offline Downloads**: Download online tracks + HD album artwork to local storage (`offline_music/`) for seamless offline listening.
- **Synced Lyrics**: Local `.lrc` files and automatic LRCLIB synced lyrics with tap-to-seek and selectable lyric quote sharing.
- **Share Song Card PNG**: Spotify-style Share Song Card Studio exporting crisp 3x PNG images via native share sheet.
- **Listen Together**: Real-time room sync over Cloud Relay (MQTT-over-WSS) and zero-config LAN Wi-Fi UDP broadcast.
- **Dynamic Island & Media Notifications**: Interactive in-app and Home Screen Dynamic Island capsule + lockscreen/status-bar media controls.
- **UI Theme Customization & 120fps**: 4 UI Styles (`Liquid Glass`, `AMOLED Pure Black`, `Material Tonal`, `Clean Minimalist`), live color presets (`Obsidian Dark`, `Crystal Light`, `Sunset Terracotta`, `Deep Violet`, `Emerald Studio`, `Neon Amber`), Adaptive Album Glow, and High Refresh Rate (120Hz) support.
- **Backup & Restore**: Full `.zip` / `.json` export & live restore of playlists, liked songs, play history, and settings.
- **Global Language & Regional Auto-Detection**: Defaults to device OS language & country with searchable picker.

## Developer & Support
- **Creator**: `Nanda_18`
- **Instagram**: `@bsnl_18`
- **TikTok**: `@nitesiftzero`
- **Discord**: `raden_nanda_18`
- **Saweria**: [https://saweria.co/Nanda18](https://saweria.co/Nanda18)

## Build Direct Release APK
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
