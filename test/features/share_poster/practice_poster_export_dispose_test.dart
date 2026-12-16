import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:enjoy_player/features/share_poster/application/practice_poster_export.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUiImage extends Fake implements ui.Image {
  _FakeUiImage({this.bytes, this.throwOnToByteData = false});

  final Uint8List? bytes;
  final bool throwOnToByteData;
  int disposeCalls = 0;

  @override
  Future<ByteData?> toByteData({
    ui.ImageByteFormat format = ui.ImageByteFormat.rawRgba,
  }) async {
    if (throwOnToByteData) {
      throw StateError('toByteData failed');
    }
    final data = bytes;
    if (data == null) return null;
    return ByteData.sublistView(data);
  }

  @override
  void dispose() {
    disposeCalls++;
  }
}

void main() {
  test(
    'encodeUiImageToPng always disposes ui.Image on success, null, and error',
    () async {
      final okImage = _FakeUiImage(bytes: Uint8List.fromList([1, 2, 3, 4]));
      final encoded = await encodeUiImageToPng(() async => okImage);
      expect(encoded, equals(Uint8List.fromList([1, 2, 3, 4])));
      expect(okImage.disposeCalls, 1);

      final nullImage = _FakeUiImage(bytes: null);
      final nullEncoded = await encodeUiImageToPng(() async => nullImage);
      expect(nullEncoded, isNull);
      expect(nullImage.disposeCalls, 1);

      final errImage = _FakeUiImage(throwOnToByteData: true);
      await expectLater(
        encodeUiImageToPng(() async => errImage),
        throwsStateError,
      );
      expect(errImage.disposeCalls, 1);
    },
  );
}
