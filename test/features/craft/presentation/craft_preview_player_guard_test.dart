import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'zero audioplayers imports or AudioPlayer constructors remain in lib/',
    () {
      final sources = {
        for (final file
            in Directory('lib')
                .listSync(recursive: true)
                .whereType<File>()
                .where((file) => file.path.endsWith('.dart')))
          file.path.replaceAll(Platform.pathSeparator, '/'): file
              .readAsStringSync(),
      };

      final audioPlayersImports = sources.entries
          .where(
            (entry) =>
                RegExp(r"""['"]package:audioplayers/""").hasMatch(entry.value),
          )
          .map((entry) => entry.key)
          .toList();
      expect(
        audioPlayersImports,
        isEmpty,
        reason: 'Use RecordingPreviewPlayer/Transport instead of audioplayers.',
      );

      final playerConstructors = sources.entries
          .where((entry) => RegExp(r'\bAudioPlayer\s*\(').hasMatch(entry.value))
          .map((entry) => entry.key)
          .toList();
      expect(
        playerConstructors,
        isEmpty,
        reason: 'audioplayers AudioPlayer must not be constructed in lib/.',
      );
    },
  );
}
