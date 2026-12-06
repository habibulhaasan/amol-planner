# Preserve generic signatures for Gson / flutter_local_notifications serialization
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*

# flutter_local_notifications (required by its README for release builds)
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.google.gson.** { *; }
-dontwarn com.google.gson.**

# Firebase / Firestore models
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
