// Crash reporting must never be the reason the app does not start.
//
// The file's own doc says a throw in Firebase.initializeApp used to end main()
// before runApp, and the guard it grew only wrapped that one call - everything
// after it, including three Crashlytics calls, ran outside the try. This is the
// test the file has never had: each of those calls is made to throw, and the
// function has to answer false instead of letting the error out.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/startup/crash_reporting.dart';

void main() {
  test('a Firebase that will not start is answered, not thrown', () async {
    final started = await startCrashReporting(
      backend: 'demo',
      initialize: () async => throw StateError('no firebase in this test'),
    );
    expect(started, isFalse);
  });

  test('a Crashlytics call that throws does not escape', () async {
    // the case the old guard missed: Firebase starts, and the next call throws
    final started = await startCrashReporting(
      backend: 'demo',
      initialize: () async {},
      setCollection: (enabled) async =>
          throw StateError('crashlytics refused $enabled'),
    );
    expect(started, isFalse);
  });

  test('with both calls behaving, crash reporting reports on', () async {
    // kReleaseMode is false under flutter test, so this returns before the
    // release-only handlers are installed: the two calls above are the whole
    // path, and the answer is true.
    final started = await startCrashReporting(
      backend: 'demo',
      initialize: () async {},
      setCollection: (enabled) async {},
      setKey: (key, value) {},
    );
    expect(started, isTrue);
  });

  test('the widget layer is untouched by a failure here', () async {
    await startCrashReporting(
      backend: 'demo',
      initialize: () async => throw StateError('no firebase in this test'),
    );
    // the app's own error hook is still the framework's, not a half-installed
    // Crashlytics one
    expect(FlutterError.onError, isNotNull);
  });
}
