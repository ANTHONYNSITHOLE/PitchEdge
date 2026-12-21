// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

//import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pitchedge/main.dart';

void main() {
  testWidgets('PitchEdge Welcome Screen smoke test', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const PitchEdgeApp());

    // Verify that the Welcome Screen displays the correct app name.
    // Note: The splash animation takes 10 seconds, so we just check if
    // the initial widget tree contains the text.
    expect(find.text('PitchEdge'), findsOneWidget);

    // Verify that the subtitle is present.
    expect(find.text('Data-Driven Football Predictions'), findsOneWidget);
  });
}
