/// Loads the bundled starter sample manifest and audio bytes from assets.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:enjoy_player/features/sample/domain/starter_sample.dart';

class StarterSampleLoader {
  StarterSampleLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const manifestAssetPath = 'assets/sample/manifest.json';

  Future<StarterSampleManifest> loadManifest() async {
    final raw = await _bundle.loadString(manifestAssetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return StarterSampleManifest.fromJson(decoded);
  }

  Future<Uint8List> loadAudioBytes(StarterSampleManifest manifest) async {
    final data = await _bundle.load(manifest.audioAsset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}
