import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/management/data/crop_import_parser.dart';

void main() {
  test('maps English and Arabic crop headers and skips missing-name rows', () {
    final result = parseCropRows([
      [
        ' Crop Name ',
        'Category',
        'Quantity',
        'Cost',
        'Sales',
        'Planting Date',
        'Harvest Date',
        'Status',
      ],
      ['Olive', 'Fruit', '12.5', '20', '30', '2026-01-02', '', 'Good'],
      ['', 'Grain', '4', '0', '0', '', '', ''],
      ['', '', '', '', '', '', '', ''],
      ['زيتون', 'فواكه', '١٠', 'غير صالح', '٥', '', '2026-08-01', 'ممتاز'],
    ], isArabic: true);

    expect(result.crops, hasLength(2));
    expect(result.crops.first, {
      'name': 'Olive',
      'type': 'Fruit',
      'quantity': 12.5,
      'cost': 20.0,
      'sales': 30.0,
      'plantDate': '2026-01-02',
      'harvestDate': '-',
      'status': 'Good',
    });
    expect(result.crops.last['name'], 'زيتون');
    expect(result.crops.last['type'], 'فواكه');
    expect(result.crops.last['quantity'], 10.0);
    expect(result.crops.last['cost'], 0.0);
    expect(result.skippedRows, 1);
  });

  test('requires a name header and applies defaults for optional columns', () {
    expect(
      () => parseCropRows([
        ['category', 'quantity'],
        ['Fruit', '2'],
      ], isArabic: false),
      throwsFormatException,
    );

    final result = parseCropRows([
      ['اسم المحصول'],
      ['Tomato'],
    ], isArabic: false);
    expect(result.crops.single['type'], 'Vegetables');
    expect(result.crops.single['quantity'], 0.0);
    expect(result.crops.single['status'], 'Excellent');
  });

  test(
    'matches sales headers with currency units and parses formatted amounts',
    () {
      final salesWithUnit = parseCropRows([
        ['Crop Name', 'Quantity (kg)', 'Cost (JD)', 'Sales (JD)'],
        ['Olive', '12', '30', 'JD 115.0'],
      ], isArabic: false);
      final arabicSalesWithUnit = parseCropRows([
        ['اسم المحصول', 'المبيعات (JD)'],
        ['زيتون', '390.0 JD'],
      ], isArabic: true);
      final normalizedHeaders = parseCropRows([
        ['name', ' sales '],
        ['Tomato', '480.0'],
      ], isArabic: false);

      expect(salesWithUnit.crops.single['quantity'], 12.0);
      expect(salesWithUnit.crops.single['cost'], 30.0);
      expect(salesWithUnit.crops.single['sales'], 115.0);
      expect(arabicSalesWithUnit.crops.single['sales'], 390.0);
      expect(normalizedHeaders.crops.single['sales'], 480.0);
    },
  );

  test(
    'cleans currency labels and grouping separators from numeric values',
    () {
      final result = parseCropRows([
        ['name', 'sales'],
        ['Olive', 'JOD 1,150.50'],
        ['Tomato', '1 390 JD'],
        ['Pepper', 'not numeric JD'],
      ], isArabic: false);

      expect(result.crops.map((crop) => crop['sales']), [1150.5, 1390.0, 0.0]);
    },
  );

  test(
    'parses quoted CSV commas, escaped quotes, CRLF and Arabic header BOM',
    () {
      final rows = parseCropCsv(
        '\uFEFFname,category,quantity\r\n'
        '"Olive, local","Fruit",12\r\n'
        '"Tomato ""Cherry""","Vegetables",3\r\n',
      );

      expect(rows, [
        ['name', 'category', 'quantity'],
        ['Olive, local', 'Fruit', '12'],
        ['Tomato "Cherry"', 'Vegetables', '3'],
      ]);
    },
  );

  test('rejects CSV with an unclosed quoted field', () {
    expect(
      () => parseCropCsv('name,quantity\n"Olive,2'),
      throwsFormatException,
    );
  });
}
