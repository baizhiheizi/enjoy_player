/// Edit learning preferences: daily goal, display/learning/native language.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_page.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/profile_form_actions.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/settings/presentation/language_preference_change_flow.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const List<int> _kGoalPresets = [10, 15, 30, 60];
const int _kMinGoalMinutes = 1;
const int _kMaxGoalMinutes = 480;

class ProfilePreferencesScreen extends ConsumerStatefulWidget {
  const ProfilePreferencesScreen({super.key});

  @override
  ConsumerState<ProfilePreferencesScreen> createState() =>
      _ProfilePreferencesScreenState();
}

class _ProfilePreferencesScreenState
    extends ConsumerState<ProfilePreferencesScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _goal;
  bool _saving = false;
  String? _hydratedForProfileId;

  @override
  void initState() {
    super.initState();
    _goal = TextEditingController()..addListener(_onGoalChanged);
  }

  @override
  void dispose() {
    _goal
      ..removeListener(_onGoalChanged)
      ..dispose();
    super.dispose();
  }

  void _onGoalChanged() {
    if (mounted) setState(() {});
  }

  void _applyProfile(UserProfile p) {
    _goal.text = p.goal?.toString() ?? '';
  }

  String? _validateGoal(String? raw, AppLocalizations l10n) {
    final trimmed = (raw ?? '').trim();
    final parsed = int.tryParse(trimmed);
    if (parsed == null ||
        parsed < _kMinGoalMinutes ||
        parsed > _kMaxGoalMinutes) {
      return l10n.profileGoalRangeError;
    }
    return null;
  }

  Future<void> _saveGoal(UserProfile profile, AppLocalizations l10n) async {
    if (!_formKey.currentState!.validate()) return;
    final parsed = int.tryParse(_goal.text.trim());
    if (parsed == null ||
        parsed < _kMinGoalMinutes ||
        parsed > _kMaxGoalMinutes) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(authCtrlProvider.notifier)
          .updateProfile(UpdateProfileRequest(goal: parsed));
      final after = ref.read(authCtrlProvider).value;
      if (after is AuthSignedIn) {
        _applyProfile(after.profile);
      }
      if (!mounted) return;
      AppNotice.success(context, l10n.profileSaveSuccess);
      await Navigator.of(context).maybePop();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      AppNotice.error(
        context,
        e.message.isNotEmpty ? e.message : l10n.errorGenericLoadFailed,
      );
    } on Object {
      if (!mounted) return;
      AppNotice.error(context, l10n.errorGenericLoadFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _languageOptionLabel(AppLocalizations l10n, String tag) =>
      focusLanguageLabel(l10n, tag);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;

    return EnjoyPage(
      kind: EnjoyPageKind.form,
      title: l10n.profileSectionPreferences,
      showBack: true,
      body: (context, metrics) => SignedInGate(
        surface: AuthRequiredSurface.profilePreferences,
        builder: (context, state) {
          final p = state.profile;
          if (_hydratedForProfileId != p.id) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _applyProfile(p);
              setState(() => _hydratedForProfileId = p.id);
            });
          }

          final currentGoalInt = int.tryParse(_goal.text.trim());
          final goalDirty = _goal.text.trim() != (p.goal?.toString() ?? '');
          final cardPad = EdgeInsets.all(compact ? t.space16 : t.space20);

          return SingleChildScrollView(
            padding: metrics.padding(top: t.space16, bottom: t.space32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionLabel(
                  icon: EnjoyIcons.target,
                  text: l10n.profileSectionGoal,
                ),
                SizedBox(height: t.space12),
                EnjoyCard(
                  padding: cardPad,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: t.space8,
                          runSpacing: t.space8,
                          children: [
                            for (final minutes in _kGoalPresets)
                              _GoalPresetChip(
                                key: ValueKey<String>('goal-preset-$minutes'),
                                label: l10n.profileGoalPresetMinutes(minutes),
                                selected: currentGoalInt == minutes,
                                compact: compact,
                                enabled: !_saving,
                                onTap: () {
                                  Haptics.selection(context);
                                  _goal.text = '$minutes';
                                  _formKey.currentState?.validate();
                                },
                              ),
                          ],
                        ),
                        SizedBox(height: t.space16),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SizedBox(
                            width: 220,
                            child: EnjoyLabeledField(
                              label: l10n.profileFieldGoal,
                              child: TextFormField(
                                key: const ValueKey<String>(
                                  'profile-goal-input',
                                ),
                                controller: _goal,
                                enabled: !_saving,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                validator: (v) => _validateGoal(v, l10n),
                                onFieldSubmitted: (_) {
                                  if (!_saving && goalDirty) {
                                    unawaited(_saveGoal(p, l10n));
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: t.space20),
                        ProfileFormActions(
                          saving: _saving,
                          saveEnabled: goalDirty,
                          showCancel: false,
                          saveLabel: l10n.profileSave,
                          onSave: () => _saveGoal(p, l10n),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: t.space24),
                SectionLabel(
                  icon: EnjoyIcons.language,
                  text: l10n.profileSectionLanguages,
                ),
                SizedBox(height: t.space4),
                Text(
                  l10n.profileLanguagesApplyImmediately,
                  style: tt.bodySmall?.copyWith(color: t.ink3),
                ),
                SizedBox(height: t.space12),
                EnjoyCard(
                  padding: cardPad,
                  child: ref
                      .watch(appPreferencesCtrlProvider)
                      .when(
                        data: (pref) {
                          final displayTag = localeToBcp47(
                            pref.effectiveDisplayLocale,
                          );
                          final learnTag = pref.effectiveLearningLanguage;
                          final nativeTag = pref.effectiveNativeLanguage;
                          final nativeAllowed = allowedNativeTags(learnTag);
                          final effectiveNative =
                              nativeAllowed.any(
                                (tag) => tagsEqual(tag, nativeTag),
                              )
                              ? nativeTag
                              : nativeAllowed.first;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EnjoyDropdownField<String>(
                                key: ValueKey<String>(
                                  'profile-locale-$displayTag',
                                ),
                                label: l10n.profileFieldDisplayLanguage,
                                value: displayTag,
                                enabled: !_saving,
                                items: [
                                  for (final loc in kAppDisplayLocales)
                                    (
                                      localeToBcp47(loc),
                                      _languageOptionLabel(
                                        l10n,
                                        localeToBcp47(loc),
                                      ),
                                    ),
                                ],
                                onChanged: (v) => applyDisplayLanguageChange(
                                  context,
                                  ref,
                                  current: pref,
                                  pickedTag: v,
                                ),
                              ),
                              SizedBox(height: t.space20),
                              EnjoyDropdownField<String>(
                                key: ValueKey<String>(
                                  'profile-learn-$learnTag',
                                ),
                                label: l10n.profileFieldLearningLanguage,
                                helperText:
                                    l10n.profileLearningLanguageReadOnly,
                                value: learnTag,
                                enabled: !_saving,
                                items: [
                                  for (final tag in kSupportedFocusLanguageTags)
                                    (tag, _languageOptionLabel(l10n, tag)),
                                ],
                                onChanged: (v) => applyLearningLanguageChange(
                                  context,
                                  ref,
                                  current: pref,
                                  pickedTag: v,
                                ),
                              ),
                              SizedBox(height: t.space20),
                              EnjoyDropdownField<String>(
                                key: ValueKey<String>(
                                  'profile-native-$nativeTag',
                                ),
                                label: l10n.profileFieldNativeLanguage,
                                helperText: l10n.settingsNativeMustDifferHint,
                                value: effectiveNative,
                                enabled: !_saving && nativeAllowed.length > 1,
                                items: [
                                  for (final tag in nativeAllowed)
                                    (tag, _languageOptionLabel(l10n, tag)),
                                ],
                                onChanged: (v) => applyNativeLanguageChange(
                                  context,
                                  ref,
                                  current: pref,
                                  pickedTag: v,
                                ),
                              ),
                            ],
                          );
                        },
                        loading: () => const _LanguageFieldsSkeleton(),
                        error: (_, _) => ErrorState(
                          message: l10n.errorGenericLoadFailed,
                          onRetry: () =>
                              ref.invalidate(appPreferencesCtrlProvider),
                        ),
                      ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GoalPresetChip extends StatelessWidget {
  const _GoalPresetChip({
    required this.label,
    required this.selected,
    required this.compact,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final bool compact;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(t.radiusControl);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? t.brandSoft : t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? t.brandInk : t.line),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: EnjoyPressable(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          semanticsLabel: label,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? t.iconButtonSizePhone : 36,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: 6),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: tt.labelMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? t.brandInk : t.ink2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageFieldsSkeleton extends StatelessWidget {
  const _LanguageFieldsSkeleton();

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return SkeletonTickerHost(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) SizedBox(height: t.space20),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Skeleton.line(width: 112, height: 12),
            ),
            const SizedBox(height: 8),
            Skeleton.box(
              width: double.infinity,
              height: 44,
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
          ],
        ],
      ),
    );
  }
}
