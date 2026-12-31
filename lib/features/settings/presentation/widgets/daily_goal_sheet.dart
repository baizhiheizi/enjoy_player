/// Adaptive instant-save daily learning goal picker shared by Profile and Settings.
library;

import 'dart:async';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const List<int> kDailyGoalPresets = [10, 15, 30, 60];
const int kMinDailyGoalMinutes = 1;
const int kMaxDailyGoalMinutes = 480;
const Duration _kCustomGoalAutoSaveDelay = Duration(milliseconds: 600);

Future<void> showDailyGoalSheet(
  BuildContext context,
  WidgetRef ref, {
  required int? currentGoal,
}) {
  final fallbackErrorMessage = AppLocalizations.of(context)!
      .errorGenericLoadFailed;
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => _DailyGoalSheetBody(
      initialGoal: currentGoal,
      hostContext: context,
      fallbackErrorMessage: fallbackErrorMessage,
    ),
  );
}

void _showGoalSaveError(
  Object error, {
  required BuildContext hostContext,
  required String fallbackMessage,
}) {
  final target = appScaffoldMessengerKey.currentContext ?? hostContext;
  if (!target.mounted) return;
  final message = error is AuthFailure && error.message.isNotEmpty
      ? error.message
      : fallbackMessage;
  AppNotice.error(target, message);
  WidgetsBinding.instance.scheduleFrame();
}

class _DailyGoalSheetBody extends ConsumerStatefulWidget {
  const _DailyGoalSheetBody({
    required this.initialGoal,
    required this.hostContext,
    required this.fallbackErrorMessage,
  });

  final int? initialGoal;
  final BuildContext hostContext;
  final String fallbackErrorMessage;

  @override
  ConsumerState<_DailyGoalSheetBody> createState() =>
      _DailyGoalSheetBodyState();
}

class _DailyGoalSheetBodyState extends ConsumerState<_DailyGoalSheetBody> {
  late final TextEditingController _controller;
  late final AuthCtrl _authNotifier;
  late final void Function(Object error) _onSaveError;
  Timer? _debounce;
  int? _savedGoal;
  int? _pendingGoal;
  int? _inFlightGoal;
  String? _errorText;
  bool _saving = false;
  int _saveToken = 0;

  @override
  void initState() {
    super.initState();
    _authNotifier = ref.read(authCtrlProvider.notifier);
    final hostContext = widget.hostContext;
    final fallbackMessage = widget.fallbackErrorMessage;
    _onSaveError = (error) => _showGoalSaveError(
      error,
      hostContext: hostContext,
      fallbackMessage: fallbackMessage,
    );
    _savedGoal = widget.initialGoal;
    _controller = TextEditingController(
      text: widget.initialGoal?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _flushPendingOnDismiss();
    _controller.dispose();
    super.dispose();
  }

  int? _parseValidGoal(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null ||
        parsed < kMinDailyGoalMinutes ||
        parsed > kMaxDailyGoalMinutes) {
      return null;
    }
    return parsed;
  }

  void _flushPendingOnDismiss() {
    _debounce?.cancel();
    _debounce = null;
    final goal = _pendingGoal;
    _pendingGoal = null;
    if (goal == null || goal == _savedGoal || goal == _inFlightGoal) return;
    _inFlightGoal = goal;
    try {
      unawaited(
        _authNotifier
            .updateProfile(UpdateProfileRequest(goal: goal))
            .catchError(_onSaveError),
      );
    } on Object catch (e) {
      _onSaveError(e);
    }
  }

  void _popIfCurrent() {
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  void _onCustomChanged(String raw, AppLocalizations l10n) {
    _debounce?.cancel();
    _pendingGoal = null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = null);
      return;
    }
    final parsed = _parseValidGoal(trimmed);
    if (parsed == null) {
      setState(() => _errorText = l10n.profileGoalRangeError);
      return;
    }
    setState(() => _errorText = null);
    if (parsed == _savedGoal || parsed == _inFlightGoal) return;
    _pendingGoal = parsed;
    _debounce = Timer(_kCustomGoalAutoSaveDelay, () {
      _pendingGoal = null;
      if (!mounted) return;
      unawaited(_persist(parsed, closeOnSuccess: false));
    });
  }

  Future<void> _onCustomSubmitted(String raw, AppLocalizations l10n) async {
    _debounce?.cancel();
    _pendingGoal = null;
    final parsed = _parseValidGoal(raw);
    if (parsed == null) {
      setState(() => _errorText = l10n.profileGoalRangeError);
      return;
    }
    setState(() => _errorText = null);
    if (parsed == _savedGoal) {
      _popIfCurrent();
      return;
    }
    await _persist(parsed, closeOnSuccess: true);
  }

  Future<void> _selectPreset(int minutes) async {
    _debounce?.cancel();
    _pendingGoal = null;
    Haptics.selection(context);
    setState(() {
      _controller.text = '$minutes';
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
      _errorText = null;
    });
    if (minutes == _savedGoal) {
      _popIfCurrent();
      return;
    }
    await _persist(minutes, closeOnSuccess: true);
  }

  Future<void> _persist(int minutes, {required bool closeOnSuccess}) async {
    final l10n = AppLocalizations.of(context)!;
    final token = ++_saveToken;
    _inFlightGoal = minutes;
    setState(() => _saving = true);
    try {
      await _authNotifier.updateProfile(UpdateProfileRequest(goal: minutes));
      if (!mounted || token != _saveToken) return;
      setState(() {
        _savedGoal = minutes;
        _inFlightGoal = null;
      });
      AppNotice.success(context, l10n.dailyGoalUpdatedNotice(minutes));
      if (closeOnSuccess) {
        _popIfCurrent();
      }
    } on AuthFailure catch (e) {
      if (token != _saveToken) return;
      if (mounted) {
        _inFlightGoal = null;
      }
      _onSaveError(e);
    } on Object catch (e) {
      if (token != _saveToken) return;
      if (mounted) {
        _inFlightGoal = null;
      }
      _onSaveError(e);
    } finally {
      if (mounted && token == _saveToken) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < t.breakpointCompact;
    final bottomInset = compact ? mq.padding.bottom : 0.0;
    final keyboardInset = compact ? mq.viewInsets.bottom : 0.0;
    final activeMinutes = _parseValidGoal(_controller.text) ?? _savedGoal;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _flushPendingOnDismiss();
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact ? double.infinity : t.modalMaxWidth,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: t.space20 + bottomInset + keyboardInset,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (compact)
                SheetHeader(
                  title: l10n.profileSectionGoal,
                  subtitle: l10n.dailyGoalInstantSaveHint,
                )
              else
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    t.space24,
                    t.space20,
                    t.space16,
                    t.space12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.profileSectionGoal,
                              style: enjoyDisplayStyle(
                                context,
                                size: 22,
                                color: t.ink,
                              ),
                            ),
                            SizedBox(height: t.space4),
                            Text(
                              l10n.dailyGoalInstantSaveHint,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: t.ink2),
                            ),
                          ],
                        ),
                      ),
                      if (_saving) ...[
                        Padding(
                          padding: EdgeInsets.all(t.space8),
                          child: LoadingIcon(
                            size: 16,
                            strokeWidth: 2,
                            color: t.ink3,
                          ),
                        ),
                      ],
                      EnjoyIconButton(
                        icon: EnjoyIcons.close,
                        variant: EnjoyButtonVariant.ghost,
                        size: 36,
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonLabel,
                        onPressed: _popIfCurrent,
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? t.space16 : t.space24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 2; i++) ...[
                          if (i > 0) SizedBox(width: t.space8),
                          Expanded(
                            child: _GoalPresetTile(
                              key: ValueKey<String>(
                                'goal-preset-${kDailyGoalPresets[i]}',
                              ),
                              label: l10n.profileGoalPresetMinutes(
                                kDailyGoalPresets[i],
                              ),
                              selected: activeMinutes == kDailyGoalPresets[i],
                              enabled: !_saving,
                              onTap: () => unawaited(
                                _selectPreset(kDailyGoalPresets[i]),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: t.space8),
                    Row(
                      children: [
                        for (var i = 2; i < 4; i++) ...[
                          if (i > 2) SizedBox(width: t.space8),
                          Expanded(
                            child: _GoalPresetTile(
                              key: ValueKey<String>(
                                'goal-preset-${kDailyGoalPresets[i]}',
                              ),
                              label: l10n.profileGoalPresetMinutes(
                                kDailyGoalPresets[i],
                              ),
                              selected: activeMinutes == kDailyGoalPresets[i],
                              enabled: !_saving,
                              onTap: () => unawaited(
                                _selectPreset(kDailyGoalPresets[i]),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: t.space16),
                    EnjoyLabeledField(
                      label: l10n.profileFieldGoal,
                      child: TextFormField(
                        key: const ValueKey<String>('daily-goal-input'),
                        controller: _controller,
                        enabled: !_saving,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          errorText: _errorText,
                          suffixIcon: _saving
                              ? Padding(
                                  padding: EdgeInsets.all(t.space12),
                                  child: LoadingIcon(
                                    size: 16,
                                    strokeWidth: 2,
                                    color: t.brandInk,
                                  ),
                                )
                              : null,
                        ),
                        onChanged: (v) => _onCustomChanged(v, l10n),
                        onFieldSubmitted: (v) =>
                            unawaited(_onCustomSubmitted(v, l10n)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalPresetTile extends StatelessWidget {
  const _GoalPresetTile({
    super.key,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final radius = BorderRadius.circular(t.radiusControl);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? t.brandSoft : t.sunk,
        shape: RoundedSuperellipseBorder(borderRadius: radius),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: EnjoyPressable(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          selected: selected,
          semanticsLabel: label,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: Text(
                label,
                style: enjoyMonoStyle(
                  context,
                  size: 14,
                  weight: FontWeight.w600,
                  color: selected ? t.brandInk : t.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
