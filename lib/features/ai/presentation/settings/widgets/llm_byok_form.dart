import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/presentation/settings/llm_presets.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/byok_api_key_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kInlineFetchButtonMinWidth = 380;

class LlmByokForm extends StatefulWidget {
  const LlmByokForm({
    super.key,
    required this.apiSpec,
    required this.baseUrlController,
    required this.apiKeyController,
    required this.modelController,
    required this.hasExistingKey,
    this.presetId,
    this.onSpecChanged,
    this.onPresetSelected,
    this.maskedApiKeyPreview,
    this.onFetchModels,
    this.baseUrlError,
    this.apiKeyError,
    this.modelError,
    this.onFieldChanged,
    this.twoColumn = false,
    this.availableWidth,
  });

  final LlmApiSpec apiSpec;
  final TextEditingController baseUrlController;
  final TextEditingController apiKeyController;
  final TextEditingController modelController;
  final bool hasExistingKey;
  final String? presetId;
  final ValueChanged<LlmApiSpec>? onSpecChanged;
  final ValueChanged<LlmPreset>? onPresetSelected;
  final String? maskedApiKeyPreview;
  final Future<List<String>> Function({
    required String baseUrl,
    required String apiKey,
  })?
  onFetchModels;
  final String? baseUrlError;
  final String? apiKeyError;
  final String? modelError;
  final VoidCallback? onFieldChanged;
  final bool twoColumn;
  final double? availableWidth;

  @override
  State<LlmByokForm> createState() => _LlmByokFormState();
}

class _LlmByokFormState extends State<LlmByokForm> {
  bool _fetchingModels = false;
  String? _fetchModelsError;
  List<String> _fetchedModels = const [];
  int _fetchGeneration = 0;
  late String _lastBaseUrl;
  late String _lastApiKey;

  @override
  void initState() {
    super.initState();
    _lastBaseUrl = widget.baseUrlController.text;
    _lastApiKey = widget.apiKeyController.text;
    widget.baseUrlController.addListener(_onCredentialInputChanged);
    widget.apiKeyController.addListener(_onCredentialInputChanged);
  }

  @override
  void didUpdateWidget(covariant LlmByokForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baseUrlController != widget.baseUrlController) {
      oldWidget.baseUrlController.removeListener(_onCredentialInputChanged);
      _lastBaseUrl = widget.baseUrlController.text;
      widget.baseUrlController.addListener(_onCredentialInputChanged);
    }
    if (oldWidget.apiKeyController != widget.apiKeyController) {
      oldWidget.apiKeyController.removeListener(_onCredentialInputChanged);
      _lastApiKey = widget.apiKeyController.text;
      widget.apiKeyController.addListener(_onCredentialInputChanged);
    }
    if (oldWidget.apiSpec != widget.apiSpec ||
        oldWidget.presetId != widget.presetId) {
      _invalidateFetchedModels(notify: false);
    }
  }

  @override
  void dispose() {
    widget.baseUrlController.removeListener(_onCredentialInputChanged);
    widget.apiKeyController.removeListener(_onCredentialInputChanged);
    super.dispose();
  }

  void _onCredentialInputChanged() {
    final nextBaseUrl = widget.baseUrlController.text;
    final nextApiKey = widget.apiKeyController.text;
    if (nextBaseUrl == _lastBaseUrl && nextApiKey == _lastApiKey) return;
    _lastBaseUrl = nextBaseUrl;
    _lastApiKey = nextApiKey;
    _invalidateFetchedModels();
  }

  void _invalidateFetchedModels({bool notify = true}) {
    _fetchGeneration++;
    final hadState =
        _fetchedModels.isNotEmpty ||
        _fetchModelsError != null ||
        _fetchingModels;
    if (!hadState) return;
    if (notify && mounted) {
      setState(() {
        _fetchedModels = const [];
        _fetchModelsError = null;
        _fetchingModels = false;
      });
    } else {
      _fetchedModels = const [];
      _fetchModelsError = null;
      _fetchingModels = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final presets = presetsForSpec(widget.apiSpec);
    final monoStyle = enjoyMonoStyle(context, size: 13.5, color: t.ink);
    final isOpenAi = widget.apiSpec == LlmApiSpec.openAiCompatible;

    final protocolField = EnjoyDropdownField<LlmApiSpec>(
      label: l10n.settingsAiProvidersLlmSpecLabel,
      value: widget.apiSpec,
      items: [
        (LlmApiSpec.openAiCompatible, l10n.settingsAiProvidersLlmSpecOpenAi),
        (
          LlmApiSpec.anthropicCompatible,
          l10n.settingsAiProvidersLlmSpecAnthropic,
        ),
        (LlmApiSpec.googleCompatible, l10n.settingsAiProvidersLlmSpecGoogle),
      ],
      onChanged: (spec) => widget.onSpecChanged?.call(spec),
    );

    final baseUrlField = EnjoyLabeledField(
      label: l10n.settingsAiProvidersBaseUrlLabel,
      child: TextFormField(
        key: const Key('llm_byok_base_url'),
        controller: widget.baseUrlController,
        style: monoStyle,
        onChanged: (_) => widget.onFieldChanged?.call(),
        decoration: InputDecoration(
          hintText: l10n.settingsAiProvidersBaseUrlHint,
          errorText: widget.baseUrlError,
        ),
        keyboardType: TextInputType.url,
        autofillHints: const [AutofillHints.url],
      ),
    );

    final apiKeyField = ByokApiKeyField(
      controller: widget.apiKeyController,
      hasExistingKey: widget.hasExistingKey,
      labelText: l10n.settingsAiProvidersApiKeyLabel,
      maskedPreview: widget.maskedApiKeyPreview,
      errorText: widget.apiKeyError,
      onChanged: (_) => widget.onFieldChanged?.call(),
    );

    final fetchButton = EnjoyButton.secondary(
      onPressed: _fetchingModels || widget.onFetchModels == null
          ? null
          : _fetchModels,
      child: _fetchingModels
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LoadingIcon(size: 14),
                SizedBox(width: t.space8),
                Text(l10n.settingsAiProvidersFetchModels),
              ],
            )
          : Text(l10n.settingsAiProvidersFetchModels),
    );

    final availableWidth = widget.availableWidth;
    final modelColumnWidth = availableWidth == null
        ? null
        : (widget.twoColumn
              ? (availableWidth - t.space12) / 2
              : availableWidth);
    final stackFetchButton = modelColumnWidth == null
        ? MediaQuery.sizeOf(context).width < t.breakpointCompact
        : modelColumnWidth < _kInlineFetchButtonMinWidth;
    final inputTheme = Theme.of(context).inputDecorationTheme;
    final modelInput = TextFormField(
      key: const Key('llm_byok_model'),
      controller: widget.modelController,
      style: monoStyle,
      onChanged: (_) => widget.onFieldChanged?.call(),
      decoration: widget.modelError == null
          ? const InputDecoration()
          : InputDecoration(
              enabledBorder: inputTheme.errorBorder,
              focusedBorder: inputTheme.focusedErrorBorder,
            ),
      autocorrect: false,
    );
    final modelErrorText = widget.modelError == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(top: 6, start: 12),
            child: Text(
              widget.modelError!,
              style:
                  inputTheme.errorStyle ??
                  tt.bodySmall?.copyWith(color: t.danger),
            ),
          );

    final modelField = EnjoyLabeledField(
      label: l10n.settingsAiProvidersModelLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isOpenAi && !stackFetchButton)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: modelInput),
                SizedBox(width: t.space8),
                fetchButton,
              ],
            )
          else
            modelInput,
          ?modelErrorText,
          if (isOpenAi && stackFetchButton) ...[
            SizedBox(height: t.space8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: fetchButton,
            ),
          ],
          if (_fetchModelsError != null) ...[
            SizedBox(height: t.space8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(EnjoyIcons.error, size: 15, color: t.danger),
                SizedBox(width: t.space8),
                Expanded(
                  child: Text(
                    _fetchModelsError!,
                    style: tt.bodySmall?.copyWith(color: t.danger),
                  ),
                ),
              ],
            ),
          ],
          if (isOpenAi && _fetchedModels.isNotEmpty) ...[
            SizedBox(height: t.space8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.modelController,
              builder: (context, value, _) {
                final current = value.text.trim();
                return EnjoyDropdownField<String>(
                  label: l10n.settingsAiProvidersFetchedModelsLabel,
                  hint: l10n.settingsAiProvidersSelectModelHint,
                  value: _fetchedModels.contains(current) ? current : null,
                  items: [for (final id in _fetchedModels) (id, id)],
                  onChanged: (selected) {
                    setState(() => widget.modelController.text = selected);
                    widget.onFieldChanged?.call();
                  },
                );
              },
            ),
          ],
        ],
      ),
    );

    final presetsBlock = presets.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.settingsAiProvidersPresetsLabel,
                style: tt.labelMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.ink2,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                children: [
                  for (final preset in presets)
                    _PresetPill(
                      label: preset.label,
                      selected: widget.presetId == preset.id,
                      onTap: () => widget.onPresetSelected?.call(preset),
                    ),
                ],
              ),
            ],
          );

    if (widget.twoColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (presetsBlock != null) ...[
            presetsBlock,
            SizedBox(height: t.space16),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: protocolField),
              SizedBox(width: t.space12),
              Expanded(child: baseUrlField),
            ],
          ),
          SizedBox(height: t.space12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: apiKeyField),
              SizedBox(width: t.space12),
              Expanded(child: modelField),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (presetsBlock != null) ...[
          presetsBlock,
          SizedBox(height: t.space12),
        ],
        protocolField,
        SizedBox(height: t.space12),
        baseUrlField,
        SizedBox(height: t.space12),
        apiKeyField,
        SizedBox(height: t.space12),
        modelField,
      ],
    );
  }

  Future<void> _fetchModels() async {
    final fetchModels = widget.onFetchModels;
    if (fetchModels == null) return;
    final l10n = AppLocalizations.of(context)!;
    final gen = ++_fetchGeneration;
    setState(() {
      _fetchingModels = true;
      _fetchModelsError = null;
    });

    try {
      final models = await fetchModels(
        baseUrl: widget.baseUrlController.text,
        apiKey: widget.apiKeyController.text,
      );
      if (!mounted || gen != _fetchGeneration) return;
      setState(() {
        _fetchedModels = models;
        if (models.isEmpty) {
          _fetchModelsError = l10n.settingsAiProvidersFetchModelsEmpty;
        }
      });
    } catch (_) {
      if (!mounted || gen != _fetchGeneration) return;
      setState(() {
        _fetchModelsError = l10n.settingsAiProvidersFetchModelsFailed;
        _fetchedModels = const [];
      });
    } finally {
      if (mounted && gen == _fetchGeneration) {
        setState(() => _fetchingModels = false);
      }
    }
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final visualPill = AnimatedContainer(
      duration: t.motionFast,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: ShapeDecoration(
        color: selected ? t.ink : t.paper,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? t.ink : t.line),
        ),
      ),
      child: Text(
        label,
        style: tt.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? t.ground : t.ink2,
        ),
      ),
    );
    return EnjoyPressable(
      onTap: onTap,
      selected: selected,
      shape: const StadiumBorder(),
      pressedScale: 0.96,
      child: compact
          ? ConstrainedBox(
              constraints: BoxConstraints(minHeight: t.iconButtonSizePhone),
              child: Center(widthFactor: 1, child: visualPill),
            )
          : visualPill,
    );
  }
}
