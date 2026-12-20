import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

class MarkdownThemes {
  static MarkdownStyleSheet scaled(MarkdownStyleSheet sheet, double scale) {
    if ((scale - 1).abs() < 0.01) return sheet;
    TextStyle? resize(TextStyle? style) {
      final size = style?.fontSize;
      if (style == null || size == null) return style;
      return style.copyWith(fontSize: size * scale);
    }

    return sheet.copyWith(
      p: resize(sheet.p),
      h1: resize(sheet.h1),
      h2: resize(sheet.h2),
      h3: resize(sheet.h3),
      h4: resize(sheet.h4),
      h5: resize(sheet.h5),
      h6: resize(sheet.h6),
      code: resize(sheet.code),
      blockquote: resize(sheet.blockquote),
      listBullet: resize(sheet.listBullet),
      checkbox: resize(sheet.checkbox),
    );
  }

  static MarkdownStyleSheet gitHubLight(BuildContext context) {
    return MarkdownStyleSheet(
      p: const TextStyle(fontSize: 16, color: Color(0xFF24292E), height: 1.5),
      h1: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
        height: 1.25,
      ),
      h2: const TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
        height: 1.25,
      ),
      h3: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
        height: 1.25,
      ),
      h4: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
        height: 1.25,
      ),
      h5: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
        height: 1.25,
      ),
      h6: const TextStyle(
        fontSize: 13.6,
        fontWeight: FontWeight.w600,
        color: Color(0xFF6A737D),
        height: 1.25,
      ),
      em: const TextStyle(
        fontStyle: FontStyle.italic,
        color: Color(0xFF24292E),
      ),
      strong: const TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
      ),
      del: const TextStyle(
        decoration: TextDecoration.lineThrough,
        decorationColor: Color(0xFF24292E),
        color: Color(0xFF24292E),
      ),
      blockquote: const TextStyle(color: Color(0xFF57606A), fontSize: 16),
      blockquoteDecoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xFFDFE2E5), width: 4.0)),
      ),
      code: const TextStyle(
        fontFamily: 'Courier',
        color: Color(0xFF24292E),
        backgroundColor: Color(0xFFF6F8FA),
        fontSize: 14,
      ),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(6.0),
      ),
      tableBorder: TableBorder.all(color: const Color(0xFFD0D7DE)),
      a: const TextStyle(
        color: Color(0xFF0366D6),
        decoration: TextDecoration.none,
      ),
      tableHead: const TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFF24292E),
      ),
      tableBody: const TextStyle(color: Color(0xFF24292E)),
      tableCellsDecoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFDFE2E5))),
      ),
      listBullet: const TextStyle(color: Color(0xFF24292E)),
      checkbox: const TextStyle(color: Color(0xFF24292E), fontSize: 16),
      horizontalRuleDecoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE1E4E8), width: 2.0)),
      ),
    );
  }

  static MarkdownStyleSheet gitHubDark(BuildContext context) {
    return MarkdownStyleSheet(
      p: const TextStyle(fontSize: 16, color: Color(0xFFC9D1D9), height: 1.5),
      h1: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
        height: 1.25,
      ),
      h2: const TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
        height: 1.25,
      ),
      h3: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
        height: 1.25,
      ),
      h4: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
        height: 1.25,
      ),
      h5: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
        height: 1.25,
      ),
      h6: const TextStyle(
        fontSize: 13.6,
        fontWeight: FontWeight.w600,
        color: Color(0xFF8B949E),
        height: 1.25,
      ),
      em: const TextStyle(
        fontStyle: FontStyle.italic,
        color: Color(0xFFC9D1D9),
      ),
      strong: const TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
      ),
      del: const TextStyle(
        decoration: TextDecoration.lineThrough,
        decorationColor: Color(0xFFC9D1D9),
        color: Color(0xFFC9D1D9),
      ),
      blockquote: const TextStyle(color: Color(0xFFC9D1D9), fontSize: 16),
      blockquoteDecoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xFF8B949E), width: 4.0)),
      ),
      code: const TextStyle(
        fontFamily: 'Courier',
        color: Color(0xFFE6EDF3),
        backgroundColor: Color(0xFF21262D),
        fontSize: 14,
      ),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(6.0),
      ),
      tableBorder: TableBorder.all(color: const Color(0xFF6E7681)),
      a: const TextStyle(
        color: Color(0xFF58A6FF),
        decoration: TextDecoration.none,
      ),
      tableHead: const TextStyle(
        fontWeight: FontWeight.w600,
        color: Color(0xFFC9D1D9),
      ),
      tableBody: const TextStyle(color: Color(0xFFC9D1D9)),
      tableCellsDecoration: const BoxDecoration(),
      listBullet: const TextStyle(color: Color(0xFFC9D1D9)),
      checkbox: const TextStyle(color: Color(0xFFC9D1D9), fontSize: 16),
      horizontalRuleDecoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFF6E7681), width: 2.0)),
      ),
    );
  }
}
