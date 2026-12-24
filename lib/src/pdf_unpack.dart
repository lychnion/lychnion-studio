import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

/// A page with more commands, characters or lines than any page people read.
class PageTooLarge implements Exception {
  const PageTooLarge();
}

/// The most that one part of a PDF may hold.
const maxPartBytes = 64 << 20;

/// The bytes of [part]; [PageTooLarge] when they are too many. What is
/// packed in another way than zlib's, or twice, only the memory limit stops.
Uint8List unpack(CosDocument cos, CosStream part) {
  if (!cos.isEncrypted && !fits(part.rawBytes)) throw const PageTooLarge();
  final out = cos.decodeStreamData(part);
  if (out.length > maxPartBytes) throw const PageTooLarge();
  return out;
}

/// Whether [packed] stays within [maxPartBytes], or is no zlib data.
bool fits(Uint8List packed) => (unpackedSize(packed) ?? 0) <= maxPartBytes;

/// How many bytes [packed] holds, without keeping them; null when it is no
/// zlib data. Stops counting soon after [max].
int? unpackedSize(Uint8List packed, {int max = maxPartBytes}) {
  // Its first two bytes are a multiple of 31.
  if (packed.length < 2 ||
      packed[0] & 0x0f != 8 ||
      (packed[0] << 8 | packed[1]) % 31 != 0) {
    return null;
  }
  final size = _Size();
  try {
    final unpack = ZLibDecoder().startChunkedConversion(size);
    for (var i = 0; i < packed.length && size.bytes <= max; i += 4096) {
      final end = i + 4096 < packed.length ? i + 4096 : packed.length;
      unpack.add(Uint8List.sublistView(packed, i, end));
    }
    if (size.bytes <= max) unpack.close();
  } on FormatException {
    // Not zlib data after all, or damaged: reading it says so.
  }
  return size.bytes;
}

/// Counts bytes and forgets them.
class _Size extends ByteConversionSink {
  int bytes = 0;

  @override
  void add(List<int> chunk) => bytes += chunk.length;

  @override
  void close() {}
}
