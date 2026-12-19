class CropImportResult {
  const CropImportResult({required this.crops, required this.skippedRows});

  final List<Map<String, dynamic>> crops;
  final int skippedRows;
}

const _cropHeaders = <String, Set<String>>{
  'name': {'name', 'cropname', 'اسم', 'اسمالمحصول', 'المحصول'},
  'type': {
    'category',
    'type',
    'cropcategory',
    'نوعالمحصول',
    'النوع',
    'الفئة',
    'التصنيف',
  },
  'quantity': {'quantity', 'qty', 'الكمية'},
  'cost': {'cost', 'التكلفة', 'الكلفة'},
  'sales': {
    'sales',
    'salesrevenue',
    'salesamount',
    'salesvalue',
    'totalsales',
    'totalrevenue',
    'المبيعات',
    'إجماليالمبيعات',
    'مجموعالمبيعات',
    'الإيرادات',
  },
  'plantDate': {'plantingdate', 'plantdate', 'تاريخالزراعة', 'تاريخالغرس'},
  'harvestDate': {'harvestdate', 'تاريخالحصاد', 'تاريخالقطاف'},
  'status': {'status', 'qualitystatus', 'الحالة', 'حالةالجودة'},
};

CropImportResult parseCropRows(
  List<List<String>> rows, {
  required bool isArabic,
}) {
  if (rows.isEmpty) {
    throw const FormatException('The selected file is empty.');
  }

  final headerIndexes = <String, int>{};
  for (var index = 0; index < rows.first.length; index++) {
    final header = _normalizeHeader(rows.first[index]);
    for (final entry in _cropHeaders.entries) {
      if (entry.value.contains(header)) {
        headerIndexes.putIfAbsent(entry.key, () => index);
        break;
      }
    }
  }

  if (!headerIndexes.containsKey('name')) {
    throw const FormatException('A name column is required in the first row.');
  }

  final crops = <Map<String, dynamic>>[];
  var skippedRows = 0;
  for (final row in rows.skip(1)) {
    if (row.every((value) => value.trim().isEmpty)) continue;

    String valueFor(String key) {
      final index = headerIndexes[key];
      if (index == null || index >= row.length) return '';
      return row[index].trim();
    }

    final name = valueFor('name');
    if (name.isEmpty) {
      skippedRows++;
      continue;
    }

    crops.add({
      'name': name,
      'type': _fallback(valueFor('type'), isArabic ? 'خضار' : 'Vegetables'),
      'quantity': _parseNumber(valueFor('quantity')),
      'cost': _parseNumber(valueFor('cost')),
      'sales': _parseNumber(valueFor('sales')),
      'plantDate': _fallback(valueFor('plantDate'), '-'),
      'harvestDate': _fallback(valueFor('harvestDate'), '-'),
      'status': _fallback(valueFor('status'), isArabic ? 'ممتاز' : 'Excellent'),
    });
  }

  return CropImportResult(crops: crops, skippedRows: skippedRows);
}

List<List<String>> parseCropCsv(String input) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var insideQuotes = false;

  for (var index = 0; index < input.length; index++) {
    final character = input[index];
    if (character == '"') {
      if (insideQuotes && index + 1 < input.length && input[index + 1] == '"') {
        cell.write('"');
        index++;
      } else {
        insideQuotes = !insideQuotes;
      }
    } else if (character == ',' && !insideQuotes) {
      row.add(cell.toString());
      cell = StringBuffer();
    } else if ((character == '\n' || character == '\r') && !insideQuotes) {
      if (character == '\r' &&
          index + 1 < input.length &&
          input[index + 1] == '\n') {
        index++;
      }
      row.add(cell.toString());
      rows.add(row);
      row = <String>[];
      cell = StringBuffer();
    } else {
      cell.write(character);
    }
  }

  if (insideQuotes) {
    throw const FormatException('The CSV file contains an unclosed quote.');
  }
  if (cell.length > 0 || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }

  if (rows.isNotEmpty && rows.first.isNotEmpty) {
    rows.first[0] = rows.first[0].replaceFirst('\uFEFF', '');
  }
  return rows;
}

String _normalizeHeader(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]|（[^）]*）|［[^］]*］'), '')
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
    .replaceAll(RegExp(r'[\s_\-–—.,:/\\]+'), '')
    .replaceAll(
      RegExp(r'(?:jod|jd|دأ|دينارأردني|دينار)$', caseSensitive: false),
      '',
    )
    .trim();

String _fallback(String value, String fallback) =>
    value.trim().isEmpty ? fallback : value.trim();

double _parseNumber(String value) {
  final normalized = value
      .replaceAll('٠', '0')
      .replaceAll('١', '1')
      .replaceAll('٢', '2')
      .replaceAll('٣', '3')
      .replaceAll('٤', '4')
      .replaceAll('٥', '5')
      .replaceAll('٦', '6')
      .replaceAll('٧', '7')
      .replaceAll('٨', '8')
      .replaceAll('٩', '9')
      .replaceAll('٫', '.')
      .replaceAll('٬', '')
      .replaceAll(',', '')
      .replaceAll('،', '')
      .replaceAll(RegExp(r'J\s*\.?\s*D\.?|JOD', caseSensitive: false), '')
      .replaceAll('د.أ', '')
      .replaceAll('دينار أردني', '')
      .replaceAll('دينار', '')
      .replaceAll(RegExp(r'\s+'), '')
      .trim();
  return double.tryParse(normalized) ?? 0;
}
