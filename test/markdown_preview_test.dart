import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdread/preview/markdown_preview.dart';

void main() {
  testWidgets('MarkdownPreview renders correctly (Golden Test)', (WidgetTester tester) async {
    const sampleMarkdown = '''
# Markdown Test
## Subheading
This is a paragraph with **bold** and *italic* text.

### Lists
- Item 1
- Item 2
  - Nested item

### Task Lists
- [x] Completed task
- [ ] Incomplete task

### Code
```dart
void main() {
  print("Hello World");
}
```

### Table
| Column 1 | Column 2 |
| -------- | -------- |
| Row 1    | Data     |

### Footnotes
This is a sentence with a footnote.[^1]

[^1]: This is the footnote definition.
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MarkdownPreview(data: sampleMarkdown),
        ),
      ),
    );

    // Wait for everything to render
    await tester.pumpAndSettle();

    // Snapshot test
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/markdown_preview.png'),
    );
  });
}
