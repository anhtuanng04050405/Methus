import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:xml/xml.dart';

export 'package:demo_app/utils/exam_models.dart';

final RegExp _questionHeaderRegex = RegExp(
  r'^(?:Câu|Cau|Question)\s*(\d+)\s*[\.:\-\)]\s*(.*)$',
  caseSensitive: false,
);

final RegExp _optionLineRegex = RegExp(
  r'^\s*(\*)?\s*([A-Ha-h])\s*(\*)?\s*[\.:\)]\s*(\*)?\s*(.*)$',
);

final RegExp _bareTrueFalseLineRegex = RegExp(
  r'^\s*(\*)?\s*(Đúng|Dung|Sai|True|False)\s*(\*)?\s*$',
  caseSensitive: false,
);

final RegExp _trueFalseStemHintRegex = RegExp(
  r'(?:đúng\s*[/\-]?\s*sai|đúng\s+hay\s+sai|\[đs\]|\(đ/s\)|true\s*/\s*false)',
  caseSensitive: false,
);

final RegExp _trailingTrueTagRegex = RegExp(
  r'(?:\s*[\[\(]\s*(?:Đúng|Dung|Đ|True)\s*[\]\)]|\s*[-–:]\s*(?:Đúng|True))\s*$',
  caseSensitive: false,
);

final RegExp _trailingFalseTagRegex = RegExp(
  r'(?:\s*[\[\(]\s*(?:Sai|S|False)\s*[\]\)]|\s*[-–:]\s*(?:Sai|False))\s*$',
  caseSensitive: false,
);

/// Đọc danh sách câu hỏi trắc nghiệm và câu hỏi Đúng/Sai từ file Word `.docx`
/// theo mẫu `lib/assets/cauhoi_mau.docx`.
List<ExamQuestion> parseQuestionsFromDocx(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException(
      'File không đúng định dạng Word (.docx). Vui lòng tải file mẫu cauhoi_mau.docx.',
    );
  }

  final docFile = archive.files.cast<ArchiveFile?>().firstWhere(
    (f) => f != null && f.isFile && f.name == 'word/document.xml',
    orElse: () => null,
  );

  if (docFile == null) {
    throw const FormatException(
      'Không tìm thấy nội dung văn bản (word/document.xml) trong file .docx.',
    );
  }

  final XmlDocument xmlDoc;
  try {
    xmlDoc = XmlDocument.parse(utf8.decode(docFile.content as List<int>));
  } catch (_) {
    throw const FormatException(
      'Không thể đọc cấu trúc XML của file Word (.docx).',
    );
  }

  final lines = <String>[];
  for (final paragraph in xmlDoc.findAllElements('w:p')) {
    final buffer = StringBuffer();
    for (final node in paragraph.descendants.whereType<XmlElement>()) {
      if (node.name.qualified == 'w:t' || node.name.local == 't') {
        buffer.write(node.innerText);
      } else if (node.name.qualified == 'w:br' || node.name.local == 'br') {
        buffer.write('\n');
      } else if (node.name.qualified == 'w:tab' || node.name.local == 'tab') {
        buffer.write(' ');
      }
    }
    for (final subLine in buffer.toString().split('\n')) {
      final trimmed = subLine.trim();
      if (trimmed.isNotEmpty) {
        lines.add(trimmed);
      }
    }
  }

  final questions = <ExamQuestion>[];
  int? currentNumber;
  final currentStemParts = <String>[];
  var currentOptions = <ExamOption>[];
  var hasExplicitTrueFalseTag = false;

  void flushQuestion() {
    if (currentNumber == null && currentStemParts.isEmpty) return;
    final stem = currentStemParts.join('\n').trim();
    if (stem.isNotEmpty && currentOptions.isNotEmpty) {
      final correctCount = currentOptions.where((o) => o.isCorrect).length;
      final isTrueFalse =
          hasExplicitTrueFalseTag ||
          correctCount > 1 ||
          _trueFalseStemHintRegex.hasMatch(stem);
      questions.add(
        ExamQuestion(
          number: currentNumber ?? (questions.length + 1),
          question: stem,
          options: List<ExamOption>.unmodifiable(currentOptions),
          type: isTrueFalse
              ? ExamQuestionType.trueFalse
              : ExamQuestionType.singleChoice,
        ),
      );
    }
    currentNumber = null;
    currentStemParts.clear();
    currentOptions = <ExamOption>[];
    hasExplicitTrueFalseTag = false;
  }

  for (final line in lines) {
    final qMatch = _questionHeaderRegex.firstMatch(line);
    if (qMatch != null) {
      flushQuestion();
      currentNumber =
          int.tryParse(qMatch.group(1) ?? '') ?? (questions.length + 1);
      final firstStem = (qMatch.group(2) ?? '').trim();
      if (firstStem.isNotEmpty) {
        currentStemParts.add(firstStem);
      }
      continue;
    }

    final optMatch = _optionLineRegex.firstMatch(line);
    if (optMatch != null &&
        (currentNumber != null || currentStemParts.isNotEmpty)) {
      final hasStar =
          optMatch.group(1) == '*' ||
          optMatch.group(3) == '*' ||
          optMatch.group(4) == '*';
      final label = (optMatch.group(2) ?? '').toUpperCase();
      var optionText = (optMatch.group(5) ?? '').trim();
      final startsWithStar = optionText.startsWith('*');
      if (startsWithStar) {
        optionText = optionText.substring(1).trim();
      }
      var isCorrect = hasStar || startsWithStar;
      if (_trailingTrueTagRegex.hasMatch(optionText)) {
        isCorrect = true;
        hasExplicitTrueFalseTag = true;
        optionText = optionText.replaceAll(_trailingTrueTagRegex, '').trim();
      } else if (_trailingFalseTagRegex.hasMatch(optionText)) {
        isCorrect = false;
        hasExplicitTrueFalseTag = true;
        optionText = optionText.replaceAll(_trailingFalseTagRegex, '').trim();
      }
      currentOptions.add(
        ExamOption(
          label: label,
          text: optionText,
          isCorrect: isCorrect,
        ),
      );
      continue;
    }

    final bareTfMatch = _bareTrueFalseLineRegex.firstMatch(line);
    if (bareTfMatch != null &&
        (currentNumber != null || currentStemParts.isNotEmpty)) {
      final hasStar = bareTfMatch.group(1) == '*' || bareTfMatch.group(3) == '*';
      final rawWord = (bareTfMatch.group(2) ?? '').trim();
      final nextLabel = String.fromCharCode(65 + currentOptions.length);
      hasExplicitTrueFalseTag = true;
      currentOptions.add(
        ExamOption(
          label: nextLabel,
          text: rawWord,
          isCorrect: hasStar,
        ),
      );
      continue;
    }

    if (currentOptions.isEmpty &&
        (currentNumber != null || currentStemParts.isNotEmpty)) {
      currentStemParts.add(line);
    }
  }

  flushQuestion();
  return questions;
}
