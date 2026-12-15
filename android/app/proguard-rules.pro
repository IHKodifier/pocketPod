# =============================================================================
# PocketPod Production R8 / ProGuard Rules
# Enables aggressive code & resource shrinking while preserving reflective
# entrypoints required by Flutter, audio playback/background services, SQLite,
# and platform plugins.
# =============================================================================

# --- Flutter Embedding & Plugin Registry ---
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

# --- PocketPod Android Components & Manifest Entrypoints ---
-keep class com.pocketpod.app.** { *; }
-keep public class * extends android.app.Activity
-keep public class * extends android.app.Application
-keep public class * extends android.app.Service
-keep public class * extends android.content.BroadcastReceiver
-keep public class * extends android.content.ContentProvider
-keep public class * extends androidx.media.MediaBrowserServiceCompat

# --- Native / JNI & Android Parcelable Contracts ---
-keepclasseswithmembernames class * {
    native <methods>;
}
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# --- Audio Stack: just_audio, audio_service, audio_session ---
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.audio_session.** { *; }

# --- ExoPlayer / Media3 / AndroidX Media & Legacy MediaCompat ---
-keep class androidx.media3.** { *; }
-keep class androidx.media.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-keep class android.support.v4.media.** { *; }

# --- Local Storage, SQLite & Platform Plugins ---
-keep class com.tekartik.sqflite.** { *; }
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-keep class com.miguelruivo.** { *; }
-keep class com.baseflow.permissionhandler.** { *; }
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep class io.flutter.plugins.pathprovider.** { *; }

# --- Suppress Warnings for Optional Compile-Time Annotations & Transitive Refs ---
-dontwarn javax.annotation.**
-dontwarn javax.inject.**
-dontwarn sun.misc.**
-dontwarn org.checkerframework.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.j2objc.annotations.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn com.google.android.exoplayer2.**
-dontwarn androidx.media3.**
-dontwarn android.support.v4.media.**
-dontwarn com.miguelruivo.**
-dontwarn com.mr.flutter.plugin.filepicker.**
