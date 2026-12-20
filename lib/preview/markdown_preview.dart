import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mdread/core/document_text_scale.dart';

import 'footnote_extension.dart';
import 'markdown_theme.dart';
import 'syntax_highlighter.dart';

class MarkdownPreview extends StatelessWidget {
  final String data;

  /// Optional scroll controller for synchronized scrolling.
  final ScrollController? scrollController;

  const MarkdownPreview({super.key, required this.data, this.scrollController});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scale = DocumentTextScale.scaleOf(context);

    // GFM + custom footnote extensions
    final extensionSet = md.ExtensionSet(
      [...md.ExtensionSet.gitHubFlavored.blockSyntaxes, FootnoteBlockSyntax()],
      [
        ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
        FootnoteInlineSyntax(),
      ],
    );

    return Markdown(
      data: data,
      selectable: true,
      controller: scrollController,
      extensionSet: extensionSet,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      styleSheet: MarkdownThemes.scaled(
        isDark
            ? MarkdownThemes.gitHubDark(context)
            : MarkdownThemes.gitHubLight(context),
        scale,
      ),
      builders: {
        'code': CodeElementBuilder(),
        'footnote-ref': FootnoteRefBuilder(),
        'footnote-def': FootnoteDefBuilder(),
      },
    );
  }
}
