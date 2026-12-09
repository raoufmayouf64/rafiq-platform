import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Largest base64 string the app sends for a card photo. The rules allow a
/// little more; the Firestore document limit is 1,048,576 bytes, so this
/// leaves room for the other fields with a wide margin.
const maxCardB64 = 600000;

/// Shrinks a phone photo to a JPEG small enough to live in a Firestore
/// document. Photos of a card are mostly flat, so 1280 px at good quality
/// normally lands well under the limit; if not, it steps down until it fits.
///
/// Throws [FormatException] when the bytes are not a readable image or even
/// the smallest attempt is too large.
Uint8List compressCard(Uint8List raw) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(raw);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) throw const FormatException('unreadable image');
  var im = decoded;
  im = img.bakeOrientation(im);

  for (final side in const [1280, 1024, 800, 640, 512]) {
    final w = im.width, h = im.height;
    final scaled = (w <= side && h <= side)
        ? im
        : img.copyResize(
            im,
            width: w >= h ? side : null,
            height: h > w ? side : null,
            interpolation: img.Interpolation.average,
          );
    for (final q in const [68, 55, 42, 32]) {
      final out = Uint8List.fromList(img.encodeJpg(scaled, quality: q));
      if (base64Encode(out).length <= maxCardB64) return out;
    }
  }
  throw const FormatException('image too large');
}

/// Roughly how much room the photo takes once encoded, for the preview line.
String cardSizeLabel(Uint8List jpeg) {
  final kb = (base64Encode(jpeg).length * 3 / 4 / 1024).round();
  return '$kb ك.ب';
}
