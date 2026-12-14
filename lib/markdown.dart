import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

final _inline = RegExp(
  r'(\*\*|__)(.+?)\1'
  r'|`([^`\n]+)`'
  r'|\[([^\]\n]+)\]\((https?://[^)\s]+)\)'
  r'|(?<![\w*])\*(?![\s*])([^*\n]+?)(?<!\s)\*(?![\w*])',
);
final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
final _bullet = RegExp(r'^(\s*)[-*+•]\s+(.*)$');
final _quote = RegExp(r'^\s*>\s?(.*)$');
final _rule = RegExp(r'^\s*(-{3,}|\*{3,}|_{3,})\s*$');

typedef LinkMaker = GestureRecognizer? Function(String url);

/// Markdown sederhana jadi teks bergaya: judul, daftar, kutipan, blok kode,
/// **tebal**, *miring*, `kode`, dan [tautan](https://…).
List<InlineSpan> markdownSpans(String src, TextStyle base, {Color codeBg = const Color(0x33808080), LinkMaker? link}) {
  final code = base.copyWith(fontFamily: 'monospace', backgroundColor: codeBg);
  final rows = <List<InlineSpan>>[];
  var inCode = false;
  for (final line in src.replaceAll('\r\n', '\n').split('\n')) {
    if (line.trimLeft().startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode) {
      rows.add([TextSpan(text: line, style: code)]);
      continue;
    }
    final h = _heading.firstMatch(line);
    if (h != null) {
      final level = h.group(1)!.length;
      final size = (base.fontSize ?? 14) + (level == 1 ? 4 : level == 2 ? 2 : 0);
      rows.add(_spans(h.group(2)!, base.copyWith(fontWeight: FontWeight.w700, fontSize: size), code, link));
      continue;
    }
    if (_rule.hasMatch(line)) {
      rows.add([TextSpan(text: '──────────', style: base)]);
      continue;
    }
    final b = _bullet.firstMatch(line);
    if (b != null) {
      rows.add([TextSpan(text: '${b.group(1)}•  ', style: base), ..._spans(b.group(2)!, base, code, link)]);
      continue;
    }
    final q = _quote.firstMatch(line);
    if (q != null) {
      rows.add([TextSpan(text: '│ ', style: base), ..._spans(q.group(1)!, base.copyWith(fontStyle: FontStyle.italic), code, link)]);
      continue;
    }
    rows.add(_spans(line, base, code, link));
  }
  final out = <InlineSpan>[];
  for (var i = 0; i < rows.length; i++) {
    if (i > 0) {
      out.add(TextSpan(text: '\n', style: base));
    }
    out.addAll(rows[i]);
  }
  return out;
}

List<InlineSpan> _spans(String s, TextStyle st, TextStyle code, LinkMaker? link) {
  final out = <InlineSpan>[];
  var pos = 0;
  for (final m in _inline.allMatches(s)) {
    if (m.start > pos) {
      out.add(TextSpan(text: s.substring(pos, m.start), style: st));
    }
    if (m.group(2) != null) {
      out.addAll(_spans(m.group(2)!, st.copyWith(fontWeight: FontWeight.w700), code, link));
    } else if (m.group(3) != null) {
      out.add(TextSpan(text: m.group(3), style: code));
    } else if (m.group(4) != null) {
      out.add(TextSpan(
        text: m.group(4),
        style: st.copyWith(decoration: TextDecoration.underline),
        recognizer: link?.call(m.group(5)!),
      ));
    } else {
      out.addAll(_spans(m.group(6)!, st.copyWith(fontStyle: FontStyle.italic), code, link));
    }
    pos = m.end;
  }
  if (pos < s.length) {
    out.add(TextSpan(text: s.substring(pos), style: st));
  }
  return out;
}

/// Teks jawaban agent yang bisa dipilih/disalin, dengan markdown ditampilkan rapi.
class MarkdownText extends StatefulWidget {
  const MarkdownText(this.text, {super.key, this.style, this.codeBg = const Color(0x33808080)});

  final String text;
  final TextStyle? style;
  final Color codeBg;

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  final _taps = <TapGestureRecognizer>[];

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final base = DefaultTextStyle.of(context).style.merge(widget.style);
    return SelectableText.rich(TextSpan(
      children: markdownSpans(widget.text, base, codeBg: widget.codeBg, link: (url) {
        final t = TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        _taps.add(t);
        return t;
      }),
    ));
  }
}
