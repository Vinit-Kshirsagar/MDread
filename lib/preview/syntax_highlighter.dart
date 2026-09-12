import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:highlight/highlight.dart' show highlight, Node;
import 'package:markdown/markdown.dart' as md;

class CodeElementBuilder extends MarkdownElementBuilder {
  CodeElementBuilder();

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    // Inline code: no 'class' attribute → fall through to default renderer.
    if (!element.attributes.containsKey('class')) return null;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = isDark ? _darkTheme : _lightTheme;
    final bgColor =
        isDark ? const Color(0xFF161B22) : const Color(0xFFF6F8FA);
    final textColor =
        isDark ? const Color(0xFFC9D1D9) : const Color(0xFF24292E);

    final language = element.attributes['class']!.replaceFirst('language-', '');
    final code = element.textContent;
    final result = highlight.parse(code, language: language);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(
            style: TextStyle(
              fontFamily: 'Courier',
              fontSize: 13.5,
              height: 1.6,
              color: textColor,
            ),
            children: _convertNodes(result.nodes ?? [], theme),
          ),
        ),
      ),
    );
  }

  List<TextSpan> _convertNodes(
      List<Node> nodes, Map<String, TextStyle> theme) {
    final spans = <TextSpan>[];
    for (final node in nodes) {
      if (node.value != null) {
        spans.add(TextSpan(text: node.value, style: theme[node.className]));
      } else if (node.children != null) {
        spans.add(TextSpan(
          style: theme[node.className],
          children: _convertNodes(node.children!, theme),
        ));
      }
    }
    return spans;
  }

  // ── GitHub Light token colors ──────────────────────────────────────────────
  static const Map<String, TextStyle> _lightTheme = {
    'comment':           TextStyle(color: Color(0xFF6A737D)),
    'quote':             TextStyle(color: Color(0xFF6A737D)),
    'keyword':           TextStyle(color: Color(0xFFD73A49)),
    'selector-tag':      TextStyle(color: Color(0xFFD73A49)),
    'addition':          TextStyle(color: Color(0xFF22863A)),
    'number':            TextStyle(color: Color(0xFF005CC5)),
    'string':            TextStyle(color: Color(0xFF032F62)),
    'meta .meta-string': TextStyle(color: Color(0xFF032F62)),
    'literal':           TextStyle(color: Color(0xFF005CC5)),
    'doctag':            TextStyle(color: Color(0xFF005CC5)),
    'regexp':            TextStyle(color: Color(0xFF005CC5)),
    'title':             TextStyle(color: Color(0xFF6F42C1)),
    'section':           TextStyle(color: Color(0xFF6F42C1)),
    'name':              TextStyle(color: Color(0xFF22863A)),
    'selector-id':       TextStyle(color: Color(0xFF22863A)),
    'selector-class':    TextStyle(color: Color(0xFF22863A)),
    'attribute':         TextStyle(color: Color(0xFF22863A)),
    'attr':              TextStyle(color: Color(0xFF22863A)),
    'variable':          TextStyle(color: Color(0xFFE36209)),
    'template-variable': TextStyle(color: Color(0xFFE36209)),
    'class .title':      TextStyle(color: Color(0xFFE36209)),
    'type':              TextStyle(color: Color(0xFFE36209)),
    'symbol':            TextStyle(color: Color(0xFF005CC5)),
    'bullet':            TextStyle(color: Color(0xFF735C0F)),
    'link':              TextStyle(color: Color(0xFF032F62)),
    'built_in':          TextStyle(color: Color(0xFFE36209)),
    'builtin-name':      TextStyle(color: Color(0xFF005CC5)),
    'meta':              TextStyle(color: Color(0xFF6A737D)),
    'deletion':          TextStyle(color: Color(0xFFB31D28), backgroundColor: Color(0xFFFFEEF0)),
    'strong':            TextStyle(fontWeight: FontWeight.bold),
    'emphasis':          TextStyle(fontStyle: FontStyle.italic),
  };

  // ── GitHub Dark token colors ───────────────────────────────────────────────
  static const Map<String, TextStyle> _darkTheme = {
    'comment':           TextStyle(color: Color(0xFF8B949E)),
    'quote':             TextStyle(color: Color(0xFF8B949E)),
    'keyword':           TextStyle(color: Color(0xFFFF7B72)),
    'selector-tag':      TextStyle(color: Color(0xFFFF7B72)),
    'addition':          TextStyle(color: Color(0xFF3FB950)),
    'number':            TextStyle(color: Color(0xFF79C0FF)),
    'string':            TextStyle(color: Color(0xFFA5D6FF)),
    'meta .meta-string': TextStyle(color: Color(0xFFA5D6FF)),
    'literal':           TextStyle(color: Color(0xFF79C0FF)),
    'doctag':            TextStyle(color: Color(0xFF79C0FF)),
    'regexp':            TextStyle(color: Color(0xFF79C0FF)),
    'title':             TextStyle(color: Color(0xFFD2A8FF)),
    'section':           TextStyle(color: Color(0xFFD2A8FF)),
    'name':              TextStyle(color: Color(0xFF7EE787)),
    'selector-id':       TextStyle(color: Color(0xFF7EE787)),
    'selector-class':    TextStyle(color: Color(0xFF7EE787)),
    'attribute':         TextStyle(color: Color(0xFF7EE787)),
    'attr':              TextStyle(color: Color(0xFF7EE787)),
    'variable':          TextStyle(color: Color(0xFFFFA657)),
    'template-variable': TextStyle(color: Color(0xFFFFA657)),
    'class .title':      TextStyle(color: Color(0xFFFFA657)),
    'type':              TextStyle(color: Color(0xFFFFA657)),
    'symbol':            TextStyle(color: Color(0xFF79C0FF)),
    'bullet':            TextStyle(color: Color(0xFFF2CC60)),
    'link':              TextStyle(color: Color(0xFFA5D6FF)),
    'built_in':          TextStyle(color: Color(0xFFFFA657)),
    'builtin-name':      TextStyle(color: Color(0xFF79C0FF)),
    'meta':              TextStyle(color: Color(0xFF8B949E)),
    'deletion':          TextStyle(color: Color(0xFFFF7B72), backgroundColor: Color(0xFF3D1F1F)),
    'strong':            TextStyle(fontWeight: FontWeight.bold),
    'emphasis':          TextStyle(fontStyle: FontStyle.italic),
  };
}
