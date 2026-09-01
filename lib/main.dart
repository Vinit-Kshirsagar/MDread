import 'package:flutter/material.dart';
import 'package:mdread/preview/markdown_preview.dart';

void main() {
  runApp(const MDreadApp());
}

class MDreadApp extends StatelessWidget {
  const MDreadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MDread',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: MarkdownPreview(data: _sampleMarkdown),
      ),
    );
  }
}

const _sampleMarkdown = '''
# MDread

A Markdown Reader/Editor.

## Features Supported
- **Bold**, *Italic*, ~~Strikethrough~~
- Ordered and unordered lists
- [Links](https://flutter.dev) and Images
- Blockquotes
- Horizontal rules
- Tables

| Feature | Status |
| --- | --- |
| Parsing | Done |
| Preview | WIP |

### Task Lists
- [x] Integrate markdown parser package
- [ ] Build a light theme and a dark theme
- [ ] Support fenced code blocks

```dart
void main() {
  print("Hello MDread!");
}
```
''';
