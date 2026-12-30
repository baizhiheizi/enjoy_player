part of 'embedded_subtitle_service.dart';

final RegExp _kSubtitleStreamDetail = RegExp(
  r'Stream #0:\d+(?:\[[^\]]*\])?(?:\(([^)]*)\))?\s*:\s*Subtitle\s*:\s*([^\s,(\r\n]+)',
  caseSensitive: false,
  multiLine: true,
);

List<EmbeddedSubtitleStreamInfo> parseSubtitleStreamsFromStderr(String stderr) {
  final matches = _kSubtitleStreamDetail.allMatches(stderr).toList();
  if (matches.isNotEmpty) {
    return [
      for (var i = 0; i < matches.length; i++)
        () {
          final rawLang = matches[i].group(1)?.trim().toLowerCase();
          final language =
              rawLang == null ||
                  rawLang.isEmpty ||
                  rawLang == 'und' ||
                  rawLang == 'unknown'
              ? null
              : rawLang;
          final codec = matches[i].group(2)?.trim().toLowerCase();
          return EmbeddedSubtitleStreamInfo(
            index: i,
            language: language,
            codec: codec,
            isTextSubtitle: isTextSubtitleCodec(codec),
          );
        }(),
    ];
  }
  final hints = FfmpegMediaProbe.subtitleLanguageHints(stderr);
  return List.generate(
    FfmpegMediaProbe.countSubtitleStreams(stderr),
    (i) => EmbeddedSubtitleStreamInfo(
      index: i,
      language: i < hints.length ? hints[i] : null,
    ),
  );
}

extension _EmbeddedSubtitleFfmpeg on EmbeddedSubtitleService {
  Future<List<EmbeddedSubtitleStreamInfo>> _probeSubtitleStreams(
    String mediaInput,
  ) async {
    final override = probeStreams;
    if (override != null) return override(mediaInput);
    if (!_useFfmpegKit) {
      final stderr = await _loadFfmpegIdentifyStderr(mediaInput);
      if (stderr == null || stderr.isEmpty) return const [];
      return parseSubtitleStreamsFromStderr(stderr);
    }

    try {
      final session = await FFprobeKit.getMediaInformation(mediaInput);
      final mediaInformation = session.getMediaInformation();
      if (mediaInformation == null) {
        _log.warning(
          'Embedded subtitle probe failed: ${await session.getOutput()}',
        );
        return const [];
      }
      final streams = mediaInformation.getStreams();
      final subtitleStreams = streams
          .where((s) => s.getType() == 'subtitle')
          .toList();
      if (subtitleStreams.isEmpty) {
        final types = streams.map((s) => s.getType() ?? 'unknown').join(', ');
        _log.fine(
          'Embedded subtitle probe: 0 subtitle streams (container has [$types])',
        );
      }
      return [
        for (var i = 0; i < subtitleStreams.length; i++)
          () {
            final s = subtitleStreams[i];
            final tags = s.getTags();
            final raw = tags?['language']?.toString().trim().toLowerCase();
            final language =
                raw == null || raw.isEmpty || raw == 'und' || raw == 'unknown'
                ? null
                : raw;
            final title = tags?['title']?.toString().trim();
            final codec = s.getCodec()?.trim().toLowerCase();
            return EmbeddedSubtitleStreamInfo(
              index: i,
              language: language,
              codec: codec,
              title: title == null || title.isEmpty ? null : title,
              isTextSubtitle: isTextSubtitleCodec(codec),
            );
          }(),
      ];
    } on Object catch (e, st) {
      _log.warning('FFprobe subtitle probe failed', e, st);
      return const [];
    }
  }

  Future<String?> _loadFfmpegIdentifyStderr(String mediaInput) async {
    final ffmpegExe =
        await (resolveFfmpegExecutable ??
            FfmpegMediaProbe.resolveFfmpegExecutable)();
    if (ffmpegExe != null) {
      return (loadIdentifyStderr ?? FfmpegMediaProbe.loadIdentifyStderr)(
        ffmpegExe,
        mediaInput,
      );
    }
    if (_useFfmpegKit) {
      try {
        final session = await FFmpegKit.executeWithArguments([
          '-hide_banner',
          ...ffmpegNetworkProtocolArgs(mediaInput),
          '-i',
          mediaInput,
        ]);
        final logs = await session.getLogs();
        return logs.map((l) => l.getMessage()).join('\n');
      } on Object catch (e, st) {
        _log.fine('FFmpegKit identify failed', e, st);
      }
    }
    return null;
  }

  Future<Map<int, String?>> _extractManyAsSrt({
    required String? ffmpegExe,
    required String mediaInput,
    required List<int> streamIndices,
  }) async {
    if (streamIndices.isEmpty || (cancellation?.isCancelled ?? false)) {
      return const {};
    }
    if (streamIndices.length == 1) {
      final idx = streamIndices.first;
      return {
        idx: _useFfmpegKit
            ? await _extractTrackAsSrtFfmpegKit(mediaInput, idx)
            : await _extractTrackAsSrtProcess(ffmpegExe!, mediaInput, idx),
      };
    }

    final batch = _useFfmpegKit
        ? await _extractBatchAsSrtFfmpegKit(mediaInput, streamIndices)
        : await _extractBatchAsSrtProcess(
            ffmpegExe!,
            mediaInput,
            streamIndices,
          );
    if (batch != null) return batch;
    if (cancellation?.isCancelled ?? false) return const {};

    final fallback = <int, String?>{};
    for (final streamIndex in streamIndices) {
      if (cancellation?.isCancelled ?? false) break;
      fallback[streamIndex] = _useFfmpegKit
          ? await _extractTrackAsSrtFfmpegKit(mediaInput, streamIndex)
          : await _extractTrackAsSrtProcess(
              ffmpegExe!,
              mediaInput,
              streamIndex,
            );
    }
    return fallback;
  }

  Future<Map<int, String?>?> _extractBatchAsSrtProcess(
    String ffmpegExecutable,
    String filePath,
    List<int> streamIndices,
  ) => _runBatchExtractAsSrt(
    createBatchDir: () => Directory.systemTemp.createTemp('enjoy_subs_batch_'),
    filePath: filePath,
    streamIndices: streamIndices,
    includeNoStdin: true,
    executeBatch: (args) async {
      final runner = runFfmpegProcess;
      if (runner != null) {
        final result = await runner(ffmpegExecutable, args);
        if (result.exitCode != 0) {
          _log.fine(
            'ffmpeg batch subtitle extract failed (exit ${result.exitCode}): '
            '${result.stderr}',
          );
          return false;
        }
        return true;
      }
      final result = await runFfmpegArgv(
        args: args,
        failLabel: 'batch subtitle extract',
        cliBackend: FfmpegCliBackend.processStart,
        timeout: timeout,
        cancellation: cancellation,
      );
      if (!result.succeeded) {
        _log.fine(
          'ffmpeg batch subtitle extract failed (${result.outcome.name}): '
          '${result.stderr}',
        );
        return false;
      }
      return true;
    },
  );

  Future<Map<int, String?>?> _extractBatchAsSrtFfmpegKit(
    String filePath,
    List<int> streamIndices,
  ) => _runBatchExtractAsSrt(
    createBatchDir: () async {
      final tmpRoot = await getTemporaryDirectory();
      final dir = Directory(
        p.join(
          tmpRoot.path,
          'enjoy_subs_batch_${DateTime.now().microsecondsSinceEpoch}',
        ),
      );
      await dir.create(recursive: true);
      return dir;
    },
    filePath: filePath,
    streamIndices: streamIndices,
    includeNoStdin: false,
    executeBatch: (args) async {
      final result = await (runFfmpegKit ?? runFfmpegKitAsync)(
        args: args,
        failLabel: 'batch subtitle extract',
        timeout: timeout,
        cancellation: cancellation,
      );
      if (!result.succeeded) {
        _log.warning(
          'ffmpeg batch subtitle extract failed (${result.outcome.name}): '
          '${result.stderr}',
        );
        return false;
      }
      return true;
    },
  );

  Future<Map<int, String?>?> _runBatchExtractAsSrt({
    required Future<Directory> Function() createBatchDir,
    required String filePath,
    required List<int> streamIndices,
    required bool includeNoStdin,
    required Future<bool> Function(List<String> args) executeBatch,
  }) async {
    final batchDir = await createBatchDir();
    final outPaths = <int, String>{
      for (final idx in streamIndices)
        idx: p.join(batchDir.path, 'stream_$idx.srt'),
    };
    try {
      final args = <String>[
        '-hide_banner',
        if (includeNoStdin) '-nostdin',
        '-y',
        ...ffmpegNetworkProtocolArgs(filePath),
        '-i',
        filePath,
        for (final idx in streamIndices) ...[
          '-map',
          '0:s:$idx',
          '-f',
          'srt',
          outPaths[idx]!,
        ],
      ];
      if (!await executeBatch(args)) return null;
      return await _readDecodedBatchFiles(streamIndices, outPaths);
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Batch embedded subtitle extraction failed',
        error,
        stackTrace,
      );
      return null;
    } finally {
      try {
        if (await batchDir.exists()) await batchDir.delete(recursive: true);
      } on Object catch (e, st) {
        _log.fine('failed to delete temp dir ${batchDir.path}', e, st);
      }
    }
  }

  Future<Map<int, String?>> _readDecodedBatchFiles(
    List<int> streamIndices,
    Map<int, String> outPaths,
  ) async {
    final out = <int, String?>{};
    for (final idx in streamIndices) {
      final f = File(outPaths[idx]!);
      out[idx] = await f.exists() && await f.length() > 0
          ? (await decodeSubtitleBytesGated(await f.readAsBytes())).text
          : null;
    }
    return out;
  }

  Future<String?> _extractTrackAsSrtProcess(
    String ffmpegExecutable,
    String filePath,
    int streamIndex,
  ) async {
    try {
      final args = [
        '-hide_banner',
        '-nostdin',
        ...ffmpegNetworkProtocolArgs(filePath),
        '-i',
        filePath,
        '-map',
        '0:s:$streamIndex',
        '-f',
        'srt',
        '-',
      ];
      final runner = runFfmpegProcess;
      if (runner != null) {
        final result = await runner(ffmpegExecutable, args);
        if (result.exitCode != 0) {
          _log.fine(
            'ffmpeg subtitle extract failed (stream $streamIndex, exit ${result.exitCode}): '
            '${result.stderr}',
          );
          return null;
        }
        final stdout = result.stdout;
        if (stdout is Uint8List) {
          return (await decodeSubtitleBytesGated(stdout)).text;
        }
        if (stdout is List<int>) {
          return (await decodeSubtitleBytesGated(
            Uint8List.fromList(stdout),
          )).text;
        }
        return stdout as String?;
      }
      final result = await runFfmpegArgv(
        args: args,
        failLabel: 'subtitle extract',
        cliBackend: FfmpegCliBackend.processStart,
        timeout: timeout,
        cancellation: cancellation,
        captureStdout: true,
      );
      if (!result.succeeded) {
        _log.fine(
          'ffmpeg subtitle extract failed (stream $streamIndex, ${result.outcome.name}): '
          '${result.stderr}',
        );
        return null;
      }
      final bytes = result.stdoutBytes;
      if (bytes == null || bytes.isEmpty) return null;
      // Decode raw FFmpeg stdout bytes through the gated detector so legacy
      // GBK/Shift-JIS/Windows-1252 streams are not mangled by forced UTF-8.
      return (await decodeSubtitleBytesGated(bytes)).text;
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Embedded subtitle extraction failed for stream $streamIndex',
        error,
        stackTrace,
      );
      return null;
    }
  }

  /// FFmpegKit [Session.getOutput] is log text, not process stdout; `-f srt -`
  /// would be lost on Android/iOS. Write to a temp file and read it back.
  Future<String?> _extractTrackAsSrtFfmpegKit(
    String filePath,
    int streamIndex,
  ) async {
    final tmpDir = await getTemporaryDirectory();
    if (!await tmpDir.exists()) {
      await tmpDir.create(recursive: true);
    }
    final outPath = p.join(
      tmpDir.path,
      'enjoy_subs_${DateTime.now().microsecondsSinceEpoch}_$streamIndex.srt',
    );
    try {
      final result = await (runFfmpegKit ?? runFfmpegKitAsync)(
        args: [
          '-hide_banner',
          '-y',
          ...ffmpegNetworkProtocolArgs(filePath),
          '-i',
          filePath,
          '-map',
          '0:s:$streamIndex',
          '-f',
          'srt',
          outPath,
        ],
        failLabel: 'subtitle extract',
        timeout: timeout,
        cancellation: cancellation,
      );
      if (!result.succeeded) {
        _log.warning(
          'ffmpeg subtitle extract failed (stream $streamIndex, ${result.outcome.name}): '
          '${result.stderr}',
        );
        return null;
      }
      final f = File(outPath);
      if (!await f.exists() || await f.length() == 0) return null;
      return (await decodeSubtitleBytesGated(await f.readAsBytes())).text;
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Embedded subtitle extraction failed for stream $streamIndex',
        error,
        stackTrace,
      );
      return null;
    } finally {
      try {
        final f = File(outPath);
        if (await f.exists()) await f.delete();
      } on Object catch (e, st) {
        _log.fine('failed to delete temp subtitle $outPath', e, st);
      }
    }
  }
}
