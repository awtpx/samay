# Keep app entry points, Home-Screen Widget provider, and MethodChannels intact under R8
-keep class fastanchor.samay.** { *; }

# Keep Flutter embedding & reflection entry points
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.util.** { *; }

# Keep flutter_local_notifications & scheduled boot receivers
-keep class com.dexterous.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Keep Firebase Messaging & Google Services classes
-keep class com.google.firebase.** { *; }
-keep class com.google.gson.** { *; }

-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.android.play.core.**
