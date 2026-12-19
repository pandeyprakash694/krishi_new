# Fix R8 missing classes for Firebase / OpenTelemetry
-dontwarn com.fasterxml.jackson.**
-dontwarn io.opentelemetry.**
-dontwarn com.google.auto.value.**

# Keep Jackson classes if present
-keep class com.fasterxml.jackson.** { *; }

# Keep OpenTelemetry
-keep class io.opentelemetry.** { *; }

# Firebase
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

# ML Kit OCR Text Recognition
-dontwarn com.google.mlkit.**
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.android.odml.**
-keep class com.google.android.odml.** { *; }

# OneSignal
-keep class com.onesignal.** { *; }
-dontwarn com.onesignal.**
-keep class com.google.android.gms.ads.identifier.** { *; }
-dontwarn com.google.android.gms.ads.identifier.**
-keep class com.google.android.gms.common.internal.** { *; }
-dontwarn com.google.android.gms.common.internal.**