import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/excel_io.dart';

void main() {
  Uint8List head(List<int> bytes) => Uint8List.fromList([...bytes, ...List.filled(16, 0)]);

  test('a legacy .xls is recognised by its OLE2 header', () {
    expect(isLegacyXls(head([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])), isTrue);
    expect(isZip(head([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])), isFalse);
  });

  test('an .xlsx is recognised as a zip', () {
    expect(isZip(head([0x50, 0x4B, 0x03, 0x04])), isTrue);
    expect(isLegacyXls(head([0x50, 0x4B, 0x03, 0x04])), isFalse);
  });

  test('a text file is neither', () {
    expect(isZip(head('رقم التسجيل'.codeUnits)), isFalse);
    expect(isLegacyXls(head('رقم التسجيل'.codeUnits)), isFalse);
  });
}
