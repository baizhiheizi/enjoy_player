import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_icon_tile.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/ai/application/ai_modality_config_controller.dart';
import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/byok_config_validator.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/domain/modality_kind.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:enjoy_player/features/ai/presentation/settings/byok_validation_messages.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/llm_byok_form.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/modality_byok_config_builder.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/speech_byok_form.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'modality_provider_card_sections.dart';

class ModalityProviderCard extends ConsumerStatefulWidget {
  const ModalityProviderCard({
    super.key,
    required this.modality,
    required this.title,
    required this.subtitle,
    required this.config,
    this.paneWidth,
  });

  final ModalityKind modality;
  final String title;
  final String subtitle;
  final AIServiceConfig config;
  final double? paneWidth;

  @override
  ConsumerState<ModalityProviderCard> createState() =>
      _ModalityProviderCardState();
}

class _ModalityProviderCardState extends ConsumerState<ModalityProviderCard> {
  late AIProvider _provider;
  late LlmApiSpec _apiSpec;
  late SpeechByokKind _speechKind;
  String? _presetId;
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _modelController = TextEditingController();
  final _regionController = TextEditingController();
  bool _hasExistingKey = false;
  String? _maskedApiKeyPreview;
  bool _saving = false;
  bool _testing = false;
  String? _typedKeyOrigin;
  List<ByokValidationError> _validationErrors = const [];

  bool get _supportsByokForm =>
      widget.modality == ModalityKind.llm ||
      widget.modality == ModalityKind.assessment ||
      widget.modality == ModalityKind.asr ||
      widget.modality == ModalityKind.tts;

  SpeechByokFormMode? get _speechFormMode => switch (widget.modality) {
    ModalityKind.assessment => SpeechByokFormMode.assessment,
    ModalityKind.asr || ModalityKind.tts => SpeechByokFormMode.speech,
    _ => null,
  };

  IconData get _modalityIcon => switch (widget.modality) {
    ModalityKind.llm => EnjoyIcons.sparkle,
    ModalityKind.asr => EnjoyIcons.waveform,
    ModalityKind.tts => EnjoyIcons.speak,
    ModalityKind.assessment => EnjoyIcons.verified,
  };

  @override
  void initState() {
    super.initState();
    _applyConfig(widget.config);
    unawaited(_loadKeyHint());
  }

  @override
  void didUpdateWidget(covariant ModalityProviderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config != widget.config) {
      _applyConfig(widget.config);
      unawaited(_loadKeyHint());
    }
  }

  void _applyConfig(AIServiceConfig config) {
    _provider = config.provider;
    final llm = config.llmByok;
    _apiSpec = llm?.apiSpec ?? LlmApiSpec.openAiCompatible;
    _presetId = llm?.presetId;
    _baseUrlController.text = llm?.baseUrl ?? '';
    _modelController.text = llm?.model ?? '';

    final speech = config.speechByok;
    _speechKind = speech?.kind ?? SpeechByokKind.openAiCompatible;
    if (speech != null && speech.baseUrl != null) {
      _baseUrlController.text = speech.baseUrl!;
    }
    if (speech != null && speech.model != null) {
      _modelController.text = speech.model!;
    }
    _regionController.text = speech?.region ?? '';
    _clearTypedApiKey();
    _validationErrors = const [];
  }

  String? _currentDraftOrigin() => _draftByokOrigin(
    modality: widget.modality,
    speechKind: _speechKind,
    baseUrl: _baseUrlController.text,
    region: _regionController.text,
  );

  void _clearTypedApiKey() {
    _apiKeyController.clear();
    _typedKeyOrigin = null;
  }

  Future<void> _loadKeyHint() async {
    final hint = await ref
        .read(aiModalityConfigCtrlProvider.notifier)
        .loadKeyHint(widget.modality);
    if (mounted) {
      setState(() {
        _hasExistingKey = hint.hasKey;
        _maskedApiKeyPreview = hint.maskedPreview;
      });
    }
  }

  void _onDraftChanged() {
    final hasTypedKey = _apiKeyController.text.trim().isNotEmpty;
    final origin = _currentDraftOrigin();
    if (!hasTypedKey) {
      _typedKeyOrigin = null;
    } else if (_typedKeyOrigin == null) {
      _typedKeyOrigin = origin;
    } else if (origin != null && origin != _typedKeyOrigin) {
      _clearTypedApiKey();
    }
    setState(() => _validationErrors = const []);
  }

  bool get _canReuseSavedKey =>
      _hasExistingKey &&
      canReuseSavedByokKey(
        modality: widget.modality,
        saved: widget.config,
        candidate: _currentDraftConfig(),
      );

  String? _fieldError(AppLocalizations l10n, List<ByokValidationError> kinds) =>
      _firstByokFieldError(l10n, _validationErrors, kinds);

  AIServiceConfig _currentDraftConfig() => _provider == AIProvider.enjoy
      ? const AIServiceConfig(provider: AIProvider.enjoy)
      : buildModalityByokConfig(
          modality: widget.modality,
          apiSpec: _apiSpec,
          speechKind: _speechKind,
          baseUrl: _baseUrlController.text,
          model: _modelController.text,
          region: _regionController.text,
          presetId: _presetId,
        );

  @override
  void dispose() {
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _regionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final speechMode = _speechFormMode;

    final byok = _provider == AIProvider.byok;
    final showFooter = byok || _provider != widget.config.provider;
    final rawInnerWidth =
        (widget.paneWidth ?? MediaQuery.sizeOf(context).width) - t.space20 * 2;
    final cardInnerWidth = rawInnerWidth > 0 ? rawInnerWidth : 0.0;
    final stackedHeader = cardInnerWidth < _kToggleInlineMinWidth;
    final twoColumnForm = cardInnerWidth >= _kTwoColumnFormMinWidth;
    final busy = _saving || _testing;

    final baseUrlError = _fieldError(l10n, const [
      ByokValidationError.baseUrlRequired,
      ByokValidationError.baseUrlInvalid,
    ]);
    final apiKeyError = _fieldError(l10n, const [
      ByokValidationError.apiKeyRequired,
    ]);
    final modelError = _fieldError(l10n, const [
      ByokValidationError.modelRequired,
    ]);
    final regionError = _fieldError(l10n, const [
      ByokValidationError.regionRequired,
    ]);

    return AnimatedContainer(
      duration: t.motionFast,
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusCard),
          side: BorderSide(
            color: byok ? t.brandInk : t.line,
            width: byok ? 1.5 : 1,
          ),
        ),
        shadows: byok ? t.shadowLift : null,
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ModalityCardHeader(
              icon: _modalityIcon,
              title: widget.title,
              subtitle: widget.subtitle,
              provider: _provider,
              busy: busy,
              stacked: stackedHeader,
              onProviderChanged: (next) => setState(() {
                if (next != _provider) _clearTypedApiKey();
                _provider = next;
                _validationErrors = const [];
              }),
            ),
            AnimatedSwitcher(
              duration: t.motionFast,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: byok
                  ? Column(
                      key: const ValueKey('byok-form'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: t.space16),
                        Divider(height: 1, thickness: 1, color: t.line),
                        SizedBox(height: t.space16),
                        if (widget.modality == ModalityKind.llm)
                          LlmByokForm(
                            apiSpec: _apiSpec,
                            baseUrlController: _baseUrlController,
                            apiKeyController: _apiKeyController,
                            modelController: _modelController,
                            hasExistingKey: _canReuseSavedKey,
                            presetId: _presetId,
                            maskedApiKeyPreview: _canReuseSavedKey
                                ? _maskedApiKeyPreview
                                : null,
                            baseUrlError: baseUrlError,
                            apiKeyError: apiKeyError,
                            modelError: modelError,
                            twoColumn: twoColumnForm,
                            availableWidth: cardInnerWidth,
                            onFieldChanged: _onDraftChanged,
                            onFetchModels:
                                ({required baseUrl, required apiKey}) => ref
                                    .read(aiModalityConfigCtrlProvider.notifier)
                                    .fetchModels(
                                      baseUrl: baseUrl,
                                      apiKey: apiKey,
                                      modality: widget.modality,
                                      apiSpec: _apiSpec,
                                    ),
                            onSpecChanged: (spec) {
                              if (spec == _apiSpec) return;
                              setState(() {
                                _apiSpec = spec;
                                _presetId = null;
                                _baseUrlController.clear();
                                _modelController.clear();
                                _clearTypedApiKey();
                                _validationErrors = const [];
                              });
                            },
                            onPresetSelected: (preset) => setState(() {
                              final originChanged =
                                  preset.id != _presetId ||
                                  normalizedByokOrigin(preset.baseUrl) !=
                                      normalizedByokOrigin(
                                        _baseUrlController.text,
                                      );
                              if (originChanged) _clearTypedApiKey();
                              _apiSpec = preset.apiSpec;
                              _presetId = preset.id;
                              _baseUrlController.text = preset.baseUrl;
                              _modelController.text = preset.model;
                              _validationErrors = const [];
                            }),
                          ),
                        if (speechMode != null)
                          SpeechByokForm(
                            mode: speechMode,
                            kind: _speechKind,
                            apiKeyController: _apiKeyController,
                            regionController: _regionController,
                            baseUrlController: _baseUrlController,
                            modelController: _modelController,
                            hasExistingKey: _canReuseSavedKey,
                            maskedApiKeyPreview: _canReuseSavedKey
                                ? _maskedApiKeyPreview
                                : null,
                            baseUrlError: baseUrlError,
                            apiKeyError: apiKeyError,
                            modelError: modelError,
                            regionError: regionError,
                            twoColumn: twoColumnForm,
                            onFieldChanged: _onDraftChanged,
                            onKindChanged: (kind) => setState(() {
                              if (kind != _speechKind) _clearTypedApiKey();
                              _speechKind = kind;
                              _validationErrors = const [];
                            }),
                            openAiKindLabel: widget.modality == ModalityKind.tts
                                ? l10n.settingsAiProvidersSpeechKindOpenAiTts
                                : null,
                            modelLabelText: widget.modality == ModalityKind.tts
                                ? l10n.settingsAiProvidersSpeechTtsModelLabel
                                : null,
                            modelHintText: widget.modality == ModalityKind.tts
                                ? l10n.settingsAiProvidersSpeechTtsModelHint
                                : null,
                          ),
                        if (!_supportsByokForm)
                          Text(
                            l10n.settingsAiProvidersComingSoon,
                            style: tt.bodySmall?.copyWith(color: t.ink3),
                          ),
                      ],
                    )
                  : const SizedBox.shrink(key: ValueKey('enjoy-empty')),
            ),
            if (showFooter) ...[
              SizedBox(height: t.space16),
              _ModalityCardFooter(
                byok: byok,
                hasStoredByok: widget.config.provider == AIProvider.byok,
                saving: _saving,
                testing: _testing,
                onRemove: _confirmRemove,
                onTestConnection: byok && _supportsByokForm
                    ? _testConnection
                    : null,
                onSave: _save,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _testConnection() async {
    if (_saving || _testing) return;
    final l10n = AppLocalizations.of(context)!;
    final config = _currentDraftConfig();
    final apiKey = _apiKeyController.text.trim();
    final validation = const ByokConfigValidator().validate(
      modality: widget.modality,
      config: config,
      hasExistingApiKey: _canReuseSavedKey,
      apiKey: apiKey.isEmpty ? null : apiKey,
    );
    if (!validation.isValid) {
      setState(() => _validationErrors = validation.errors);
      AppNotice.error(
        context,
        formatByokValidationErrors(l10n, validation.errors),
      );
      return;
    }

    setState(() {
      _testing = true;
      _validationErrors = const [];
    });
    try {
      final ok = await ref
          .read(aiModalityConfigCtrlProvider.notifier)
          .testConnection(
            modality: widget.modality,
            config: config,
            apiKey: apiKey,
          );
      if (!mounted) return;
      if (ok) {
        AppNotice.success(
          context,
          l10n.settingsAiProvidersTestConnectionSuccess,
        );
      } else {
        AppNotice.error(context, l10n.settingsAiProvidersTestConnectionFailed);
      }
    } catch (_) {
      if (!mounted) return;
      AppNotice.error(context, l10n.settingsAiProvidersTestConnectionFailed);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _testing) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _saving = true);
    try {
      final config = _currentDraftConfig();
      final apiKey = _apiKeyController.text.trim();
      final result = await ref
          .read(aiModalityConfigCtrlProvider.notifier)
          .saveModality(
            modality: widget.modality,
            config: config,
            apiKey: apiKey.isEmpty ? null : apiKey,
          );

      if (!mounted) return;
      if (!result.isValid) {
        setState(() => _validationErrors = result.errors);
        AppNotice.error(
          context,
          formatByokValidationErrors(l10n, result.errors),
        );
        return;
      }

      setState(() => _validationErrors = const []);
      _apiKeyController.clear();
      await _loadKeyHint();
      if (!mounted) return;
      AppNotice.success(context, l10n.settingsAiProvidersSaveSuccess);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmRemove() async {
    if (_saving || _testing) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showEnjoyConfirmDialog(
      context: context,
      title: l10n.settingsAiProvidersRemoveByokTitle,
      message: l10n.settingsAiProvidersRemoveByokBody,
      confirmLabel: l10n.settingsAiProvidersRemoveByok,
      cancelLabel: l10n.settingsAiProvidersCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(aiModalityConfigCtrlProvider.notifier)
          .removeByok(widget.modality);
      if (!mounted) return;
      setState(() {
        _provider = AIProvider.enjoy;
        _apiKeyController.clear();
        _regionController.clear();
        _hasExistingKey = false;
        _maskedApiKeyPreview = null;
        _validationErrors = const [];
      });
      AppNotice.success(context, l10n.settingsAiProvidersRemoveByokSuccess);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
