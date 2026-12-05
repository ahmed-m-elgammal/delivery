# Keep rules for the Marketak release build.
#
# R8 already runs on every release build before this file is read. The Flutter
# Gradle plugin turns code shrinking and resource shrinking on for the release
# build type and feeds in proguard-android-optimize.txt, its own
# flutter_proguard_rules.pro, and this file when it exists
# (packages/flutter_tools/gradle, FlutterPlugin.kt). So this file is not what
# switches shrinking on; it is where the app adds the few rules that keep the
# shrinking correct.
#
# Two rules for anything added here:
#
#   1. No blanket keeps of a whole SDK (-keep class com.google.firebase.**).
#      That switches shrinking off for that SDK and costs more bytes than it
#      saves. Firebase, Play services and AndroidX ship their own consumer rules
#      inside their AARs, and proguard-android-optimize.txt already keeps every
#      Activity, Service, BroadcastReceiver, Provider and Application subclass,
#      which is what this app's manifest entries are. supabase_flutter is a Dart
#      client with no Android sources of its own, so R8 has nothing of it to
#      strip.
#
#   2. No global options here (-dontoptimize, -dontobfuscate). AGP 9 rejects
#      proguard-android.txt for carrying -dontoptimize, and a global option in
#      this file would do the same damage by hand.

# Generic signatures, annotations and inner/enclosing class names are read
# reflectively by serializers, by Kotlin metadata readers and by Firebase's
# component loader. Keeping the attributes costs a few bytes; keeping the names
# of whole packages would cost much more.
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod

# SourceFile and LineNumberTable are deliberately not kept. Under R8 full mode
# (the AGP 9 default) R8 writes r8-map-id-<id> into the SourceFile attribute
# instead, and Android Studio and the Play Console use the mapping.txt this
# build produces to retrace automatically. Keeping SourceFile replaces that id
# and loses the automatic retrace.
