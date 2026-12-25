/// Text-rendering diagnostics for the usability probe.
///
/// Walks the element tree and reports, per visible Text/RichText:
/// - zero-size text (rendered as nothing),
/// - truncated text (didExceedMaxLines),
/// - ellipsized text (informational; may be intentional),
/// - missing words (a word with no rendered box),
/// - mid-word line breaks (a word split across two visual lines).
///
/// Only the current route's text is judged: Navigator keeps previous
/// routes in the tree, and their mid-transition geometry is not what
/// the user sees. Word boxes come from the paragraph's own laid-out
/// selection geometry, so the check uses the real font and
/// constraints rather than a second layout. Text-only on purpose:
/// the probe is read by a non-multimodal reviewer.
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class TextIssue {
  TextIssue(this.kind, this.text, this.detail);

  final String kind;
  final String text;
  final String detail;

  Map<String, String> toJson() => {
    'kind': kind,
    'text': text,
    'detail': detail,
  };

  @override
  String toString() => '$kind: "$text" ($detail)';
}

final _wordPattern = RegExp(r'[\p{L}\p{N}]+', unicode: true);
final _asciiWordChar = RegExp('[A-Za-z0-9]');

/// Scans the visible text under [root].
List<TextIssue> scanVisibleText(Element root) {
  final issues = <TextIssue>[];
  final seen = <RenderParagraph>{};

  void visit(Element element) {
    if (element.widget is Text || element.widget is RichText) {
      final route = ModalRoute.of(element);
      if (route == null || route.isCurrent) {
        final paragraph = _paragraphBelow(element.findRenderObject());
        if (paragraph != null && seen.add(paragraph)) {
          issues.addAll(_paragraphIssues(paragraph));
        }
      }
    }
    element.visitChildren(visit);
  }

  root.visitChildren(visit);
  return issues;
}

RenderParagraph? _paragraphBelow(RenderObject? root) {
  if (root == null) return null;
  if (root is RenderParagraph) return root;
  RenderParagraph? found;
  void visit(RenderObject child) {
    if (found != null) return;
    if (child is RenderParagraph) {
      found = child;
      return;
    }
    child.visitChildren(visit);
  }

  root.visitChildren(visit);
  return found;
}

List<TextIssue> _paragraphIssues(RenderParagraph paragraph) {
  final issues = <TextIssue>[];
  final text = paragraph.text.toPlainText();
  if (text.trim().isEmpty) return issues;

  final rect = MatrixUtils.transformRect(
    paragraph.getTransformTo(null),
    paragraph.paintBounds,
  );
  final where =
      'rect=${rect.left.toStringAsFixed(0)},'
      '${rect.top.toStringAsFixed(0)} '
      '${rect.width.toStringAsFixed(0)}x'
      '${rect.height.toStringAsFixed(0)}';

  if (paragraph.size.width < 1 || paragraph.size.height < 1) {
    issues.add(TextIssue('zero-size', text, 'size=${paragraph.size} $where'));
  }
  if (paragraph.didExceedMaxLines) {
    // Truncation/ellipsis is one finding; the words it drops are a
    // consequence, not separate defects.
    issues.add(
      TextIssue('truncated', text, 'maxLines=${paragraph.maxLines} $where'),
    );
    return issues;
  }
  if (text.contains('…')) {
    issues.add(TextIssue('ellipsis', text, 'rendered text contains … $where'));
  }

  for (final match in _wordPattern.allMatches(text)) {
    final word = match.group(0)!;
    // CJK and other scripts may legitimately break between characters;
    // only judge words containing ASCII letters/digits.
    if (!_asciiWordChar.hasMatch(word)) continue;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: match.start, extentOffset: match.end),
    );
    if (boxes.isEmpty) {
      issues.add(TextIssue('missing-word', text, '"$word" $where'));
      continue;
    }
    final lineTops = <String>{};
    for (final box in boxes) {
      lineTops.add(box.top.toStringAsFixed(1));
    }
    if (lineTops.length > 1) {
      issues.add(
        TextIssue(
          'mid-word-break',
          text,
          '"$word" spans ${lineTops.length} lines $where',
        ),
      );
    }
  }
  return issues;
}
