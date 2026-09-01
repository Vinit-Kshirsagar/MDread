import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'markdown_theme.dart';
import 'syntax_highlighter.dart';

class MarkdownPreview extends StatelessWidget {
  final String data;

  const MarkdownPreview({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Markdown(
      data: data,
      selectable: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      styleSheet: isDark ? MarkdownThemes.gitHubDark(context) : MarkdownThemes.gitHubLight(context),
      builders: {
        'code': CodeElementBuilder(),
      },
    );
  }
}
