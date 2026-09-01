import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:highlight/highlight.dart' show highlight, Node;
import 'package:markdown/markdown.dart' as md;

class CodeElementBuilder extends MarkdownElementBuilder {
  CodeElementBuilder();

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    if (!element.attributes.containsKey('class')) {
      return null; // For inline code, use default
    }
    String language = element.attributes['class']!.substring(9); // remove 'language-'
    String code = element.textContent;

    var result = highlight.parse(code, language: language);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(
            style: const TextStyle(
              fontFamily: 'Courier',
              fontSize: 14.0,
              color: Color(0xFF24292E),
            ),
            children: _convertNodes(result.nodes ?? []),
          ),
        ),
      ),
    );
  }

  List<TextSpan> _convertNodes(List<Node> nodes) {
    List<TextSpan> spans = [];
    for (var node in nodes) {
      if (node.value != null) {
        spans.add(TextSpan(text: node.value, style: _theme[node.className]));
      } else if (node.children != null) {
        spans.add(TextSpan(
          style: _theme[node.className],
          children: _convertNodes(node.children!),
        ));
      }
    }
    return spans;
  }

  // Simplified GitHub light theme for highlight.js
  static const Map<String, TextStyle> _theme = {
    'comment': TextStyle(color: Color(0xFF6A737D)),
    'quote': TextStyle(color: Color(0xFF6A737D)),
    'keyword': TextStyle(color: Color(0xFFD73A49)),
    'selector-tag': TextStyle(color: Color(0xFFD73A49)),
    'addition': TextStyle(color: Color(0xFF22863A)),
    'number': TextStyle(color: Color(0xFF005CC5)),
    'string': TextStyle(color: Color(0xFF032F62)),
    'meta .meta-string': TextStyle(color: Color(0xFF032F62)),
    'literal': TextStyle(color: Color(0xFF005CC5)),
    'doctag': TextStyle(color: Color(0xFF005CC5)),
    'regexp': TextStyle(color: Color(0xFF005CC5)),
    'title': TextStyle(color: Color(0xFF6F42C1)),
    'section': TextStyle(color: Color(0xFF6F42C1)),
    'name': TextStyle(color: Color(0xFF22863A)),
    'selector-id': TextStyle(color: Color(0xFF22863A)),
    'selector-class': TextStyle(color: Color(0xFF22863A)),
    'attribute': TextStyle(color: Color(0xFF22863A)),
    'attr': TextStyle(color: Color(0xFF22863A)),
    'variable': TextStyle(color: Color(0xFFE36209)),
    'template-variable': TextStyle(color: Color(0xFFE36209)),
    'class .title': TextStyle(color: Color(0xFFE36209)),
    'type': TextStyle(color: Color(0xFFE36209)),
    'symbol': TextStyle(color: Color(0xFF005CC5)),
    'bullet': TextStyle(color: Color(0xFF735C0F)),
    'link': TextStyle(color: Color(0xFF032F62)),
    'built_in': TextStyle(color: Color(0xFFE36209)),
    'builtin-name': TextStyle(color: Color(0xFF005CC5)),
    'meta': TextStyle(color: Color(0xFF6A737D)),
    'deletion': TextStyle(color: Color(0xFFB31D28), backgroundColor: Color(0xFFFFEEF0)),
    'strong': TextStyle(fontWeight: FontWeight.bold),
    'emphasis': TextStyle(fontStyle: FontStyle.italic),
  };
}
