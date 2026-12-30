import 'package:flutter_test/flutter_test.dart';

import '_arch_scanner.dart';

const List<String> _bannedDomainPackagePrefixes = [
  'package:material_ui',
  'package:cupertino_ui',
  'package:flutter/widgets.dart',
  'package:drift',
  'package:flutter_riverpod',
];

const Set<String> _domainLegacyEdges = {
  'lib/features/ai/domain/prompts/dictionary_prompt.dart -> lib/core/application/app_language_catalog.dart',
  'lib/features/ai/domain/prompts/translation_prompt.dart -> lib/core/application/app_language_catalog.dart',
  'lib/features/asr/domain/asr_timeline_builder.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/auth/domain/auth_callback.dart -> lib/core/application/app_links.dart',
  'lib/features/auth/domain/auth_platform_support.dart -> lib/core/application/app_links.dart',
  'lib/features/cloud/domain/remote_library_item.dart -> lib/data/db/app_database.dart',
  'lib/features/craft/domain/craft_entry.dart -> lib/data/db/app_database.dart',
  'lib/features/craft/domain/word_boundary_segmenter.dart -> lib/core/application/cjk_language.dart',
  'lib/features/dictation/domain/dictation_band_words.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/dictation/domain/dictation_models.dart -> lib/data/db/app_database.dart',
  'lib/features/discover/domain/discover_channel.dart -> lib/core/application/app_language_catalog.dart',
  'lib/features/discover/domain/discover_channel.dart -> lib/data/db/youtube_subscription_source.dart',
  'lib/features/discover/domain/youtube_source.dart -> lib/data/db/youtube_subscription_source.dart',
  'lib/features/pronounce/domain/pronounce_locale.dart -> lib/core/application/app_language_catalog.dart',
  'lib/features/pronounce/domain/pronounce_locale.dart -> lib/core/application/language_descriptor.dart',
  'lib/features/sample/domain/starter_sample.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/share_poster/domain/practice_poster_data.dart -> lib/data/db/app_database.dart',
  'lib/features/share_poster/domain/practice_poster_data.dart -> lib/data/subtitle/subtitle_markup_parser.dart',
  'lib/features/share_poster/domain/practice_poster_data.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/today_five/domain/today_five_plan.dart -> lib/data/db/app_database.dart',
  'lib/features/transcript/domain/auto_translate.dart -> lib/core/application/app_language_catalog.dart',
  'lib/features/transcript/domain/auto_translate.dart -> lib/data/subtitle/subtitle_markup_parser.dart',
  'lib/features/transcript/domain/auto_translate.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/transcript/domain/transcript_blur.dart -> lib/data/subtitle/subtitle_markup_parser.dart',
  'lib/features/transcript/domain/transcript_blur.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/transcript/domain/transcript_content.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/transcript/domain/transcript_line_editing.dart -> lib/data/subtitle/transcript_line.dart',
  'lib/features/transcript/domain/transcript_recording_counts.dart -> lib/data/db/app_database.dart',
  'lib/features/transcript/domain/transcript_recording_counts.dart -> lib/data/subtitle/transcript_line.dart',
};

const Set<String> _dataToFeatureAllowlist = {
  'lib/data/db/app_database_provider.dart -> lib/features/auth/application/auth_controller.dart',
  'lib/data/api/services/ai/ai_api_providers.dart -> lib/features/auth/application/account_session_provider.dart',
};

const Set<String> _coreToFeatureAllowlist = {
  'lib/core/analytics/analytics_bootstrap.dart -> lib/features/auth/application/auth_controller.dart',
  'lib/core/analytics/analytics_bootstrap.dart -> lib/features/auth/domain/auth_state.dart',
  'lib/core/application/app_preferences_provider.dart -> lib/features/auth/application/auth_controller.dart',
  'lib/core/application/app_preferences_provider.dart -> lib/features/auth/domain/auth_state.dart',
  'lib/core/application/app_preferences_provider.dart -> lib/features/auth/domain/update_profile_request.dart',
  'lib/core/application/app_preferences_provider.dart -> lib/features/auth/domain/user_profile.dart',
};

final RegExp _featureDataPattern = RegExp(r'^lib/features/[^/]+/data/');
final RegExp _featureLayerPattern = RegExp(
  r'^lib/features/[^/]+/(?:data|presentation|application)/',
);

bool _isBannedDomainPackage(String uri) =>
    _bannedDomainPackagePrefixes.any(uri.startsWith);

void main() {
  final scanner = ArchScanner();
  final libFiles = scanner.libFiles;

  test('domain/ stays free of UI, Riverpod, Drift, l10n, and outer layers', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      if (!file.contains('/domain/')) continue;
      for (final d in scanner.directivesOf(file)) {
        if (d.kind == 'part of') continue;
        if (_isBannedDomainPackage(d.uri)) {
          offenders.add('$file:${d.line} -> ${d.uri}');
          continue;
        }
        final target = scanner.resolveDirectivePath(file, d.uri);
        if (target == null) continue;
        final isForbiddenLayer =
            target.contains('/presentation/') ||
            target.contains('/application/') ||
            target.contains('/data/') ||
            target.startsWith('lib/l10n/');
        if (!isForbiddenLayer) continue;
        final edge = '$file -> $target';
        if (_domainLegacyEdges.contains(edge)) continue;
        offenders.add('$file:${d.line} -> $target');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test(
    'presentation/ does not import features/*/data/ or lib/data/db/daos/',
    () {
      final offenders = <String>[];
      for (final file in libFiles) {
        if (!file.contains('/presentation/')) continue;
        for (final d in scanner.directivesOf(file)) {
          if (d.kind == 'part of') continue;
          final target = scanner.resolveDirectivePath(file, d.uri);
          if (target == null) continue;
          if (_featureDataPattern.hasMatch(target) ||
              target.startsWith('lib/data/db/daos/')) {
            offenders.add('$file:${d.line} -> $target');
          }
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    },
  );

  test('application/ does not import */presentation/', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      if (!file.contains('/application/')) continue;
      for (final d in scanner.directivesOf(file)) {
        if (d.kind == 'part of') continue;
        final target = scanner.resolveDirectivePath(file, d.uri);
        if (target != null && target.contains('/presentation/')) {
          offenders.add('$file:${d.line} -> $target');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('lib/data/ only imports allowlisted feature layer files', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      if (!file.startsWith('lib/data/')) continue;
      for (final d in scanner.directivesOf(file)) {
        if (d.kind == 'part of') continue;
        final target = scanner.resolveDirectivePath(file, d.uri);
        if (target == null || !_featureLayerPattern.hasMatch(target)) continue;
        if (_dataToFeatureAllowlist.contains('$file -> $target')) continue;
        offenders.add('$file:${d.line} -> $target');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test(
    'lib/core/ (outside routing) only imports allowlisted feature files',
    () {
      final offenders = <String>[];
      for (final file in libFiles) {
        if (!file.startsWith('lib/core/') ||
            file.startsWith('lib/core/routing/')) {
          continue;
        }
        for (final d in scanner.directivesOf(file)) {
          if (d.kind == 'part of') continue;
          final target = scanner.resolveDirectivePath(file, d.uri);
          if (target == null || !target.startsWith('lib/features/')) continue;
          if (_coreToFeatureAllowlist.contains('$file -> $target')) continue;
          offenders.add('$file:${d.line} -> $target');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    },
  );
}
