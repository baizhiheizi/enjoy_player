import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';
import 'package:enjoy_player/features/update/presentation/update_prompt_dialog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _releaseOptional = AppRelease(
  currentVersion: '1.0.0',
  severity: UpdateSeverity.optional,
  manifest: ReleaseManifest(
    version: '1.1.0',
    build: 2,
    minSupportedVersion: '1.0.0',
    notes: 'Bug fixes',
    assets: {},
  ),
);

const _releaseMandatory = AppRelease(
  currentVersion: '0.9.0',
  severity: UpdateSeverity.mandatory,
  manifest: ReleaseManifest(
    version: '1.1.0',
    build: 2,
    minSupportedVersion: '1.0.0',
    notes: 'Security fix',
    assets: {},
  ),
);

Widget _harness({
  required AppRelease release,
  required UpdateApplyStreamFactory onApply,
  UpdateCancelCallback? onCancelApply,
  VoidCallback? onLater,
  VoidCallback? onDismiss,
}) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
  return MaterialApp(
    theme: ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      extensions: [EnjoyThemeTokens.build(scheme)],
    ),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(
      body: Builder(
        builder: (context) {
          return Center(
            child: ElevatedButton(
              onPressed: () {
                unawaited(
                  showUpdatePromptDialog(
                    context: context,
                    release: release,
                    onApply: onApply,
                    onCancelApply: onCancelApply,
                    onLater: onLater ?? () {},
                    onDismiss: onDismiss,
                  ),
                );
              },
              child: const Text('open'),
            ),
          );
        },
      ),
    ),
  );
}

Future<void> _openPrompt(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

StreamController<UpdateInstallProgress> _broadcast() {
  return StreamController<UpdateInstallProgress>.broadcast();
}

void main() {
  testWidgets('shows preparing feedback immediately after Update now', (
    tester,
  ) async {
    final controller = _broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });

    await tester.pumpWidget(
      _harness(release: _releaseOptional, onApply: () => controller.stream),
    );
    await _openPrompt(tester);

    expect(find.text('Update available'), findsOneWidget);
    final logo = tester.widget<EnjoyLogo>(find.byType(EnjoyLogo));
    expect(logo.size, 44);
    await tester.tap(find.text('Update now'));
    await tester.pump();

    expect(find.text('Preparing download…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(LoadingIcon), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);

    controller.add(const UpdateInstallProgress.downloading(0.25));
    await tester.pump();
    expect(find.text('Downloading update…'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('update-determinate-bar')),
      findsOneWidget,
    );
  });

  testWidgets('shows determinate progress and closes after handoff', (
    tester,
  ) async {
    final controller = _broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });

    await tester.pumpWidget(
      _harness(release: _releaseOptional, onApply: () => controller.stream),
    );
    await _openPrompt(tester);
    await tester.tap(find.text('Update now'));
    await tester.pump();

    controller.add(const UpdateInstallProgress.downloading(0.8));
    await tester.pump();
    expect(find.text('Downloading update…'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('update-determinate-bar')),
      findsOneWidget,
    );

    controller.add(const UpdateInstallProgress.openingInstaller());
    await tester.pump();
    expect(find.text('Opening installer…'), findsOneWidget);

    controller.add(const UpdateInstallProgress.completed());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Update available'), findsNothing);
  });

  testWidgets('shows inline error and retry', (tester) async {
    var attempts = 0;
    final controllers = <StreamController<UpdateInstallProgress>>[];
    addTearDown(() async {
      for (final c in controllers) {
        if (!c.isClosed) await c.close();
      }
    });

    await tester.pumpWidget(
      _harness(
        release: _releaseOptional,
        onApply: () {
          attempts++;
          final controller = _broadcast();
          controllers.add(controller);
          return controller.stream;
        },
      ),
    );

    await _openPrompt(tester);
    await tester.tap(find.text('Update now'));
    await tester.pump();

    controllers.last.add(
      const UpdateInstallProgress.failed(
        reason: UpdateInstallFailureReason.download,
      ),
    );
    await tester.pump();

    expect(
      find.text('Download failed. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.byIcon(EnjoyIcons.error), findsOneWidget);
    expect(find.byKey(const ValueKey('update-progress-well')), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(attempts, 2);
    expect(find.text('Preparing download…'), findsOneWidget);
  });

  testWidgets('optional cancel closes the dialog', (tester) async {
    final controller = _broadcast();
    var canceled = false;
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });

    await tester.pumpWidget(
      _harness(
        release: _releaseOptional,
        onApply: () => controller.stream,
        onCancelApply: () async {
          canceled = true;
        },
      ),
    );
    await _openPrompt(tester);
    await tester.tap(find.text('Update now'));
    await tester.pump();

    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(canceled, isTrue);
    expect(find.text('Update available'), findsNothing);
  });

  testWidgets('mandatory cancel returns to blocking prompt', (tester) async {
    final controller = _broadcast();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });

    await tester.pumpWidget(
      _harness(
        release: _releaseMandatory,
        onApply: () => controller.stream,
        onCancelApply: () async {},
      ),
    );
    await _openPrompt(tester);

    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);

    await tester.tap(find.text('Update now'));
    await tester.pump();
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);
  });

  testWidgets('mandatory dialog is not dismissible via barrier', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        release: _releaseMandatory,
        onApply: () => const Stream<UpdateInstallProgress>.empty(),
      ),
    );
    await _openPrompt(tester);

    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Update required'), findsOneWidget);
  });

  testWidgets(
    'optional update places dismiss in the top-right close button while keeping 2 footer actions',
    (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        _harness(
          release: _releaseOptional,
          onApply: () => const Stream<UpdateInstallProgress>.empty(),
          onDismiss: () {
            dismissed = true;
          },
        ),
      );
      await _openPrompt(tester);

      expect(find.text('Later'), findsOneWidget);
      expect(find.text('Update now'), findsOneWidget);
      expect(find.text("Don't remind me"), findsNothing);
      final dismissBtn = find.byKey(const ValueKey('update-prompt-dismiss'));
      expect(dismissBtn, findsOneWidget);

      await tester.tap(dismissBtn);
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(find.text('Update available'), findsNothing);
    },
  );

  testWidgets('dismiss close button meets 44x44 touch target on phone widths', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _harness(
        release: _releaseOptional,
        onApply: () => const Stream<UpdateInstallProgress>.empty(),
        onDismiss: () {},
      ),
    );
    await _openPrompt(tester);

    final dismissBtn = find.byKey(const ValueKey('update-prompt-dismiss'));
    expect(dismissBtn, findsOneWidget);
    final size = tester.getSize(dismissBtn);
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });
}
