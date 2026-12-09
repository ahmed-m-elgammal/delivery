// TEMPORARY FILE: deliberately failing test used to prove that the CI
// flutter-tests job turns red on a failing package test. Deleted again.
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('temporary gate proof: this must fail', () {
    expect(1, 2);
  });
}
