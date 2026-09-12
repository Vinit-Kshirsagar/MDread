import 'package:flutter_test/flutter_test.dart';

import 'package:mdread/main.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MDreadApp(initialDarkMode: false));
    await tester.pump();

    // Verify the AppBar title is present.
    expect(find.text('MDread'), findsOneWidget);
  });
}
