# ---------------------------------------------------------------------------
# Neodym Release (R8 / ProGuard) Keep Rules
# ---------------------------------------------------------------------------

# audio_service: background MediaBrowserService, Spotify-style media notification & lockscreen buttons
-keep class com.ryanheise.audioservice.** { *; }
-keep class androidx.media.** { *; }
-keep class android.support.v4.media.** { *; }

# just_audio & audio_session platform bridges
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.ryanheise.audio_session.** { *; }

# Dynamic Island Home Screen overlay (flutter_overlay_window)
-keep class flutter.overlay.window.flutter_overlay_window.** { *; }

# Local library indexing
-keep class com.lucasjosino.on_audio_query.** { *; }

# App entry points & generated plugin registrant
-keep class com.neodym.neodym.** { *; }
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Required by Flutter engine's internal deferred-component stub when R8 is enabled
# (Neodym itself includes zero Google Play Services, Play Billing, or Ad SDKs)
-dontwarn com.google.android.play.core.**
-dontwarn javax.annotation.**
