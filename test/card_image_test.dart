import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rafiq_app/verify/card_image.dart';

Uint8List _noisyJpeg(int w, int h, {int quality = 95}) {
  final im = img.Image(width: w, height: h);
  final rnd = Random(7);
  for (final p in im) {
    p.setRgb(rnd.nextInt(256), rnd.nextInt(256), rnd.nextInt(256));
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: quality));
}

void main() {
  test('a big busy photo lands under the limit and inside 1280 px', () {
    final raw = _noisyJpeg(2400, 1600);
    expect(raw.length, greaterThan(400000));
    final out = compressCard(raw);
    expect(base64Encode(out).length, lessThanOrEqualTo(maxCardB64));
    final back = img.decodeImage(out)!;
    expect(back.width <= 1280 && back.height <= 1280, isTrue);
    expect(back.width, greaterThan(400));
  });

  test('a card-shaped photo keeps its aspect ratio', () {
    final out = compressCard(_noisyJpeg(1600, 1000, quality: 80));
    final back = img.decodeImage(out)!;
    final ratio = back.width / back.height;
    expect(ratio, closeTo(1.6, 0.05));
  });

  test('a small photo is accepted unchanged in size', () {
    final raw = _noisyJpeg(600, 380, quality: 80);
    final out = compressCard(raw);
    final back = img.decodeImage(out)!;
    expect(back.width, 600);
  });

  test('garbage bytes are refused', () {
    expect(() => compressCard(Uint8List.fromList([1, 2, 3, 4])), throwsFormatException);
  });

  test('size label reads in kilobytes', () {
    expect(cardSizeLabel(Uint8List(750 * 1024)), '750 ك.ب');
  });
}
