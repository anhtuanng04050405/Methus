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

/// Đọc danh sách câu hỏi trắc nghiệm từ file Word `.docx` theo mẫu `lib/assets/cauhoi_mau.docx`.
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

  void flushQuestion() {
    if (currentNumber == null && currentStemParts.isEmpty) return;
    final stem = currentStemParts.join('\n').trim();
    if (stem.isNotEmpty && currentOptions.isNotEmpty) {
      questions.add(
        ExamQuestion(
          number: currentNumber ?? (questions.length + 1),
          question: stem,
          options: List<ExamOption>.unmodifiable(currentOptions),
        ),
      );
    }
    currentNumber = null;
    currentStemParts.clear();
    currentOptions = <ExamOption>[];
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
      currentOptions.add(
        ExamOption(
          label: label,
          text: optionText,
          isCorrect: hasStar || startsWithStar,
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
