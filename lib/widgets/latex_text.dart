import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// Một đoạn đã tách từ văn bản hỗn hợp (văn bản thường hoặc công thức LaTeX).
class LatexSegment {
  const LatexSegment({
    required this.content,
    required this.isMath,
    this.isDisplay = false,
    this.raw = '',
  });

  final String content;
  final bool isMath;
  final bool isDisplay;
  final String raw;
}

/// Tách chuỗi hỗn hợp thành các đoạn văn bản thường và công thức LaTeX.
///
/// Hỗ trợ các dấu phân cách phổ biến:
/// - Block math: `$$...$$` và `\[...\]`
/// - Inline math: `$...$` và `\(...\)`
List<LatexSegment> parseLatexSegments(String input) {
  if (input.isEmpty) return const [];

  final pattern = RegExp(
    r'(\$\$[\s\S]+?\$\$|\\\[[\s\S]+?\\\]|\\\([\s\S]+?\\\)|(?<!\\)\$(?!\$)(?:\\.|[^$\\])+(?<!\\)\$)',
  );

  final segments = <LatexSegment>[];
  var cursor = 0;

  for (final match in pattern.allMatches(input)) {
    if (match.start > cursor) {
      segments.add(
        LatexSegment(
          content: input.substring(cursor, match.start),
          isMath: false,
        ),
      );
    }

    final raw = match.group(0)!;
    String body;
    var isDisplay = false;

    if (raw.startsWith(r'$$') && raw.endsWith(r'$$') && raw.length >= 4) {
      body = raw.substring(2, raw.length - 2).trim();
      isDisplay = true;
    } else if (raw.startsWith(r'\[') && raw.endsWith(r'\]') && raw.length >= 4) {
      body = raw.substring(2, raw.length - 2).trim();
      isDisplay = true;
    } else if (raw.startsWith(r'\(') && raw.endsWith(r'\)') && raw.length >= 4) {
      body = raw.substring(2, raw.length - 2).trim();
    } else if (raw.startsWith(r'$') && raw.endsWith(r'$') && raw.length >= 2) {
      body = raw.substring(1, raw.length - 1).trim();
    } else {
      body = raw;
    }

    if (body.isEmpty) {
      segments.add(LatexSegment(content: raw, isMath: false));
    } else {
      segments.add(
        LatexSegment(
          content: body,
          isMath: true,
          isDisplay: isDisplay,
          raw: raw,
        ),
      );
    }
    cursor = match.end;
  }

  if (cursor < input.length) {
    segments.add(
      LatexSegment(content: input.substring(cursor), isMath: false),
    );
  }

  return segments;
}

/// Hiển thị văn bản có thể chứa công thức toán học LaTeX (`$...$`, `$$...$$`,
/// `\(...\)`, `\[...\]`).
///
/// Cho phép gắn thêm [prefixSpan] (ví dụ `Câu 1. ` in đậm) và [suffixSpan]
/// (ví dụ nhãn đáp án) trên cùng dòng với nội dung.
class LatexText extends StatelessWidget {
  const LatexText(
    this.text, {
    super.key,
    this.style,
    this.prefixSpan,
    this.suffixSpan,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle? style;
  final InlineSpan? prefixSpan;
  final InlineSpan? suffixSpan;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style.merge(style);
    final segments = parseLatexSegments(text);

    final spans = <InlineSpan>[
      ?prefixSpan,
      for (final seg in segments)
        if (!seg.isMath)
          TextSpan(text: seg.content, style: baseStyle)
        else
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 1.5,
                vertical: seg.isDisplay ? 4 : 1,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Math.tex(
                  seg.content,
                  mathStyle: seg.isDisplay ? MathStyle.display : MathStyle.text,
                  textStyle: baseStyle.copyWith(
                    fontWeight: FontWeight.w400,
                    height: 1.2,
                  ),
                  onErrorFallback: (_) => Text(
                    seg.raw.isNotEmpty ? seg.raw : seg.content,
                    style: baseStyle,
                  ),
                ),
              ),
            ),
          ),
      ?suffixSpan,
    ];

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      textAlign: textAlign,
    );
  }
}
