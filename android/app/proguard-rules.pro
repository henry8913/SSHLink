# Gson is used by flutter_local_notifications to read scheduled notification
# payloads, and it relies on reflection.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
