# Preserve generic signatures for Gson / flutter_local_notifications serialization
-keepattributes Signature,InnerClasses,EnclosingMethod

# Keep flutter_local_notifications scheduled notification models and receivers
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**
