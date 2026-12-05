# Symbolising an obfuscated Dart crash

The Android APK build runs `flutter build apk --release --obfuscate
--split-debug-info=build/symbols`. Obfuscation renames Dart symbols, so a stack
trace that arrives from a phone reads like `#0 a1.b (package:x/y.dart)` until it
is symbolised. R8 obfuscates the Java/Kotlin side and is a separate problem,
handled below.

## Where the symbols are

Every build uploads its `build/symbols` directory to the `dart-symbols` GitHub
release as `dart-symbols-<commit>.zip`:

    https://github.com/ahmed-m-elgammal/delivery/releases/tag/dart-symbols

Release assets do not expire. Nothing prunes this release, on purpose: the
crash that needs a build's symbols usually arrives months after the run that
produced them, long after the workflow artifacts are gone. Deleting that release
deletes the only copy, so don't.

## Symbolising a trace six months later

1. Get the commit from the crash. The APK artifact name carries it
   (`marketak-<kind>-apk-<commit>`), and Play Console shows the version code for
   a release, which maps back through the build that produced it.
2. Download `dart-symbols-<commit>.zip` from the release and unzip it.
3. Save the trace to a text file and run:

       flutter symbolize -i crash.txt -d path/to/unzipped-symbols

   Use a Flutter SDK of the same major and minor version as the build if you
   have one; the symbol files are what do the work, but a wildly different SDK
   can reject them.

## The Java/Kotlin side

R8 writes `build/app/outputs/mapping/release/mapping.txt`. Play Console retraces
an Android stack trace automatically when the mapping file that matches the
build has been uploaded for that release; keep doing that per release. The
`r8-map-id` in the trace identifies which mapping file is needed.

## A Play bundle built by hand

`docs/ota-updates.md` builds the `.aab` by hand for now. Use the same flags and
keep the symbols the same way:

    flutter build appbundle --obfuscate --split-debug-info=build/symbols

Then upload `build/symbols` to the `dart-symbols` release under a name that says
which version it belongs to, and upload the matching `mapping.txt` with the
release in Play Console.
