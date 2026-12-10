import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:promptly/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Home shell switches tabs and opens recording options sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PromptlyApp()));

    expect(find.text('Scripts'), findsWidgets);
    expect(find.text('Videos'), findsOneWidget);

    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();
    expect(find.text('Videos'), findsWidgets);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Record video'), findsOneWidget);
    expect(find.text('Record audio'), findsOneWidget);

    await tester.tap(find.text('Record video'));
    await tester.pumpAndSettle();
    expect(find.text('Record video'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record audio'));
    await tester.pumpAndSettle();
    expect(find.text('Record audio'), findsOneWidget);
  });
}
