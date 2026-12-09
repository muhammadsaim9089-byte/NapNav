import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:napnav/main.dart';

void main() {
  testWidgets('App launches', (WidgetTester tester) async {
    // Wrap with ProviderScope since the app uses Riverpod
    await tester.pumpWidget(
      const ProviderScope(
        child: NapnavApp(showOnboarding: false),
      ),
    );

    // Basic smoke test: the app widget builds without crashing.
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
