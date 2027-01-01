/// Subscribe to a YouTube channel by URL or handle.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/domain/worker_feed_exception.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showDiscoverSubscribeSheet(BuildContext context) {
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => const _DiscoverSubscribeSheet(),
  );
}

class _DiscoverSubscribeSheet extends ConsumerStatefulWidget {
  const _DiscoverSubscribeSheet();

  @override
  ConsumerState<_DiscoverSubscribeSheet> createState() =>
      _DiscoverSubscribeSheetState();
}

class _DiscoverSubscribeSheetState
    extends ConsumerState<_DiscoverSubscribeSheet> {
  late final TextEditingController _controller;
  var _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController()..addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTextChanged)
      ..dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final input = _controller.text.trim();
    if (input.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(discoverRepositoryProvider).subscribeFromUserInput(input);
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      await ref
          .read(discoverRefreshStateProvider.notifier)
          .refresh(force: true);
      if (!mounted) return;
      Navigator.pop(context);
      AppNotice.success(context, l10n.discoverSubscribed);
    } on FormatException {
      if (mounted) {
        setState(() => _errorText = l10n.discoverSubscribeInvalidUrl);
      }
    } on WorkerFeedException catch (e) {
      if (mounted && e.message != null) {
        AppNotice.error(context, e.message!);
      }
    } catch (_) {
      if (mounted) {
        AppNotice.error(context, l10n.discoverSubscribeFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final mediaQuery = MediaQuery.of(context);
    final compact = mediaQuery.size.width < t.breakpointCompact;
    final bottomInset = compact
        ? math.max(mediaQuery.viewInsets.bottom, mediaQuery.padding.bottom)
        : 0.0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact ? double.infinity : t.modalMaxWidth,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: bottomInset + t.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              SheetHeader(
                title: l10n.discoverSubscribeTitle,
                style: SheetHeaderStyle.large,
              )
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space16,
                  t.space8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.discoverSubscribeTitle,
                        style: enjoyDisplayStyle(
                          context,
                          size: 22,
                          color: t.ink,
                        ),
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space24),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, _) {
                  final hasText = value.text.trim().isNotEmpty;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.discoverSubscribeHint,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: t.ink2),
                      ),
                      SizedBox(height: t.space16),
                      TextField(
                        controller: _controller,
                        autofocus: true,
                        enabled: !_submitting,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: l10n.discoverSubscribePlaceholder,
                          errorText: _errorText,
                          suffixIcon: hasText
                              ? EnjoyIconButton(
                                  icon: EnjoyIcons.close,
                                  variant: EnjoyButtonVariant.ghost,
                                  size: compact ? 44 : 36,
                                  tooltip: MaterialLocalizations.of(context)
                                      .closeButtonLabel,
                                  onPressed: _submitting
                                      ? null
                                      : _controller.clear,
                                )
                              : null,
                        ),
                        onSubmitted: _submitting || !hasText
                            ? null
                            : (_) => unawaited(_submit()),
                      ),
                      SizedBox(height: t.space16),
                      Wrap(
                        spacing: t.space8,
                        runSpacing: t.space8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          EnjoyButton.ghost(
                            icon: EnjoyIcons.paste,
                            onPressed: _submitting
                                ? null
                                : () => unawaited(_pasteFromClipboard()),
                            child: Text(
                              l10n.youtubePasteFromClipboard,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          EnjoyButton.brand(
                            key: const ValueKey('discover-subscribe-submit'),
                            onPressed: _submitting || !hasText
                                ? null
                                : () => unawaited(_submit()),
                            child: _submitting
                                ? Builder(
                                    builder: (ctx) => LoadingIcon(
                                      size: 16,
                                      strokeWidth: 2,
                                      color:
                                          IconTheme.of(ctx).color ??
                                          Colors.white,
                                    ),
                                  )
                                : Text(
                                    l10n.discoverSubscribeAction,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
