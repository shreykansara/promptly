# Flutter embedding & Pigeon generated bindings
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keepclassmembers class * {
    @io.flutter.embedding.engine.plugins.FlutterPlugin$* <methods>;
}

# Promptly native components (referenced from AndroidManifest & reflection)
-keep class com.promptly.promptly.MainActivity { *; }
-keep class com.promptly.promptly.OverlayStopReceiver { *; }

# flutter_overlay_window (OverlayService, reflection & Pigeon/channels)
-keep class flutter.overlay.window.** { *; }
-keepclassmembers class flutter.overlay.window.** { *; }

# CameraX / camera_android_camerax
-keep class io.flutter.plugins.camerax.** { *; }
-keep class androidx.camera.** { *; }
-keepclassmembers class * extends androidx.camera.core.impl.Quirk { *; }
-dontwarn com.google.common.util.concurrent.ListenableFuture

# record_android audio recorder
-keep class com.llfbandit.record.** { *; }

# just_audio & video_player / Media3
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.ryanheise.audio_session.** { *; }
-keep class io.flutter.plugins.videoplayer.** { *; }
-keep class androidx.media3.** { *; }

# permission_handler, gal, share_plus, get_thumbnail_video, wakelock_plus, path_provider
-keep class com.baseflow.permissionhandler.** { *; }
-keep class studio.midoridesign.gal.** { *; }
-keep class dev.fluttercommunity.plus.share.** { *; }
-keep class dev.fluttercommunity.plus.wakelock.** { *; }
-keep class com.rocksti.get_thumbnail_video.** { *; }
-keep class io.flutter.plugins.pathprovider.** { *; }

# Suppress harmless R8 warnings from optional/platform annotations
-dontwarn com.google.android.play.core.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement
-dontwarn com.google.errorprone.annotations.**
-dontwarn java.lang.invoke.StringConcatFactory
