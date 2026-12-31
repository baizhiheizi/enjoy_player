import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:enjoy_player/shell/profile/profile_edit_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fakes/fakes.dart';

const _profile = UserProfile(
  id: '24000001',
  email: 'reader@example.com',
  name: 'Reader',
  mixinId: null,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget harness(FakeAuthCtrl auth) {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF));
    return ProviderScope(
      overrides: [authCtrlProvider.overrideWith(() => auth)],
      child: MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          useMaterial3: true,
          extensions: [EnjoyThemeTokens.build(scheme)],
        ),
        locale: const Locale('en', 'US'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ProfileEditScreen(),
      ),
    );
  }

  testWidgets('shows read-only identity and editable username', (tester) async {
    final auth = FakeAuthCtrl.signedIn(profile: _profile);
    await tester.pumpWidget(harness(auth));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));

    expect(find.text(l10n.profileEditTitle), findsOneWidget);
    expect(find.text('2400 0001'), findsOneWidget);
    expect(find.text('reader@example.com'), findsOneWidget);
    expect(find.text(l10n.profileMixinNotLinked), findsOneWidget);
    expect(find.text(l10n.profileFieldName), findsOneWidget);
    expect(find.text(l10n.profileAvatarFormatHint), findsOneWidget);
    expect(find.byType(EnjoyIconButton), findsNWidgets(2));
    expect(
      find.byTooltip(l10n.profileCopyField(l10n.profileFieldEnjoyId)),
      findsOneWidget,
    );
    final saveButton = tester.widget<EnjoyButton>(
      find.widgetWithText(EnjoyButton, l10n.profileSave),
    );
    expect(saveButton.onPressed, isNull);

    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('saves username via updateProfile', (tester) async {
    final auth = FakeAuthCtrl.signedIn(profile: _profile);
    await tester.pumpWidget(harness(auth));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));

    await tester.enterText(find.byType(TextFormField), 'NewName');
    await tester.pump();
    await tester.tap(find.text(l10n.profileSave));
    await tester.pumpAndSettle();

    expect(auth.lastUpdateRequest()?.name, 'NewName');
  });

  testWidgets('username save failure shows generic error, not avatar error', (
    tester,
  ) async {
    final auth = FakeAuthCtrl.signedIn(
      profile: _profile,
      updateProfileError: Exception('network'),
    );
    await tester.pumpWidget(harness(auth));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en', 'US'));

    await tester.enterText(find.byType(TextFormField), 'NewName');
    await tester.pump();
    await tester.tap(find.text(l10n.profileSave));
    await tester.pumpAndSettle();

    expect(find.text(l10n.errorGenericLoadFailed), findsOneWidget);
    expect(find.text(l10n.profileAvatarUploadFailed), findsNothing);
  });
}
