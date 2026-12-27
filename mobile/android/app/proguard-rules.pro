# Keep Flutter wrapper & Play Billing classes
-keep class io.flutter.** { *; }
-keep class com.android.billingclient.** { *; }
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-dontwarn com.google.android.play.core.**
