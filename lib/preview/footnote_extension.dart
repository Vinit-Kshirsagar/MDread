import 'package:flutter/material.dart';
import 'package:mdread/core/document_text_scale.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

/// Parses inline footnote references: [^label]
class FootnoteInlineSyntax extends md.InlineSyntax {
  FootnoteInlineSyntax() : super(r'\[\^([^\]]+)\]');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final label = match[1]!;
    final el = md.Element('footnote-ref', [md.Text(label)])
      ..attributes['id'] = 'fnref-$label'
      ..attributes['href'] = '#fn-$label';
    parser.addNode(el);
    return true;
  }
}

/// Parses footnote definitions at block level:
///   [^label]: footnote text
class FootnoteBlockSyntax extends md.BlockSyntax {
  static final _pattern = RegExp(r'^\[\^([^\]]+)\]:\s*(.+)$');

  @override
  RegExp get pattern => _pattern;

  @override
  md.Node? parse(md.BlockParser parser) {
    final match = _pattern.firstMatch(parser.current.content);
    if (match == null) return null;

    final label = match[1]!;
    final text = match[2]!;
    parser.advance();

    final el = md.Element('footnote-def', [md.Text(text)])
      ..attributes['id'] = 'fn-$label'
      ..attributes['label'] = label;
    return el;
  }
}

/// Renders [footnote-ref] inline elements as superscript links.
class FootnoteRefBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final label = element.textContent;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scale = DocumentTextScale.scaleOf(context);
    return RichText(
      text: TextSpan(
        text: '[$label]',
        style: TextStyle(
          fontSize: 10 * scale,
          color: isDark ? const Color(0xFF58A6FF) : const Color(0xFF0366D6),
          height: 1.0,
        ),
      ),
    );
  }

  @override
  bool isBlockElement() => false;
}

/// Renders [footnote-def] block elements as a numbered footnote entry.
class FootnoteDefBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final label = element.attributes['label'] ?? '';
    final text = element.textContent;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scale = DocumentTextScale.scaleOf(context);
    final color = isDark ? const Color(0xFFC9D1D9) : const Color(0xFF57606A);
    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '[$label] ',
            style: TextStyle(
              fontSize: 13 * scale,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13 * scale, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
