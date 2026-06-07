# Flutter engine + plugin registrant
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Application entry points
-keep class com.foodtracker.food_tracker.MainActivity { *; }

# ---------------------------------------------------------------------------
# JNI / FFI — keep native method bindings used by llama.cpp / LiteRT wrappers
# ---------------------------------------------------------------------------
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# Typical llama.cpp Java/Kotlin shim packages (uncomment when wired)
# -keep class org.llama.** { *; }
# -keep class com.llama.** { *; }

# LiteRT / TensorFlow Lite mobile delegates
-keep class org.tensorflow.lite.** { *; }
-keep class com.google.android.gms.tflite.** { *; }

# JNI — preserve all native method entry points for FFI bridges
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# Native shared libraries (libfood_vlm_inference.so) live under jniLibs and are
# not stripped by R8; these rules protect any Java/Kotlin loaders/shims.
-keepclassmembers class * {
    public static native <methods>;
}

# sqflite / path_provider / shared_preferences (release-safe)
-keep class com.tekartik.sqflite.** { *; }
-keep class io.flutter.plugins.pathprovider.** { *; }
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# Image picker camera pipeline
-keep class io.flutter.plugins.imagepicker.** { *; }

# Preserve line numbers for native crash reports
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Suppress warnings for optional native backends not bundled yet
-dontwarn org.tensorflow.lite.**
-dontwarn org.llama.**

# Flutter deferred components / Play Core (not used in this offline APK)
-dontwarn com.google.android.play.core.**
