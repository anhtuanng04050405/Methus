import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Đọc danh sách mã số sinh viên (chỉ gồm chữ số) từ file Excel `.xlsx`.
///
/// Hỗ trợ mẫu cột đơn như `lib/assets/lecture_mssv.xlsx` (mỗi dòng 1 MSSV,
/// có thể có hoặc không có dòng tiêu đề như `MSSV` / `Mã số sinh viên`).
/// Tự động loại bỏ ô trống, tiêu đề không phải số và các MSSV trùng lặp.
List<String> parseStudentCodesFromXlsx(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException(
      'File không đúng định dạng Excel (.xlsx). Vui lòng tải file mẫu để tham khảo.',
    );
  }

  final sharedStrings = _readSharedStrings(archive);
  final sheetFiles = archive.files
      .where(
        (file) =>
            file.isFile &&
            file.name.startsWith('xl/worksheets/sheet') &&
            file.name.endsWith('.xml'),
      )
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  if (sheetFiles.isEmpty) {
    throw const FormatException(
      'Không tìm thấy trang tính hợp lệ trong file Excel (.xlsx).',
    );
  }

  final firstSheetBytes = sheetFiles.first.content as List<int>;
  final XmlDocument sheetDoc;
  try {
    sheetDoc = XmlDocument.parse(utf8.decode(firstSheetBytes));
  } catch (_) {
    throw const FormatException(
      'Không thể đọc dữ liệu từ trang tính Excel (.xlsx).',
    );
  }

  final seen = <String>{};
  final codes = <String>[];

  for (final cell in sheetDoc.findAllElements('c')) {
    final rawValue = _extractCellText(cell, sharedStrings);
    final normalized = _normalizeStudentCode(rawValue);
    if (normalized != null && seen.add(normalized)) {
      codes.add(normalized);
    }
  }

  return codes;
}

List<String> _readSharedStrings(Archive archive) {
  final file = archive.files.cast<ArchiveFile?>().firstWhere(
    (f) => f != null && f.isFile && f.name == 'xl/sharedStrings.xml',
    orElse: () => null,
  );
  if (file == null) return const [];

  try {
    final doc = XmlDocument.parse(utf8.decode(file.content as List<int>));
    return doc.findAllElements('si').map((si) {
      return si.findAllElements('t').map((t) => t.innerText).join();
    }).toList();
  } catch (_) {
    return const [];
  }
}

String _extractCellText(XmlElement cell, List<String> sharedStrings) {
  final type = cell.getAttribute('t');
  if (type == 'inlineStr') {
    return cell.findAllElements('t').map((t) => t.innerText).join().trim();
  }

  final valueEl = cell.getElement('v');
  if (valueEl == null) return '';
  final raw = valueEl.innerText.trim();

  if (type == 's') {
    final index = int.tryParse(raw);
    if (index != null && index >= 0 && index < sharedStrings.length) {
      return sharedStrings[index].trim();
    }
    return '';
  }

  return raw;
}

String? _normalizeStudentCode(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;

  // Excel đôi khi lưu số nguyên dưới dạng chuỗi thập phân như "100050.0".
  if (RegExp(r'^[0-9]+\.0+$').hasMatch(value)) {
    value = value.split('.').first;
  }

  if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
    return null;
  }

  return value;
}
