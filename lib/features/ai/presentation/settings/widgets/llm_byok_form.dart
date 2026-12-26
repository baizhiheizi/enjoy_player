import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/features/ai/domain/llm_api_spec.dart';
import 'package:enjoy_player/features/ai/presentation/settings/llm_presets.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/byok_api_key_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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

  @override
  State<LlmByokForm> createState() => _LlmByokFormState();
}

class _LlmByokFormState extends State<LlmByokForm> {
  bool _fetchingModels = false;
  String? _fetchModelsError;
  List<String> _fetchedModels = const [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final presets = presetsForSpec(widget.apiSpec);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          icon: EnjoyIcons.hub,
          text: l10n.settingsAiProvidersLlmSpecLabel,
        ),
        SizedBox(height: t.space8),
        SegmentedButton<LlmApiSpec>(
          segments: [
            ButtonSegment(
              value: LlmApiSpec.openAiCompatible,
              label: Text(l10n.settingsAiProvidersLlmSpecOpenAi),
            ),
            ButtonSegment(
              value: LlmApiSpec.anthropicCompatible,
              label: Text(l10n.settingsAiProvidersLlmSpecAnthropic),
            ),
            ButtonSegment(
              value: LlmApiSpec.googleCompatible,
              label: Text(l10n.settingsAiProvidersLlmSpecGoogle),
            ),
          ],
          selected: {widget.apiSpec},
          onSelectionChanged: (selected) {
            final spec = selected.first;
            widget.onSpecChanged?.call(spec);
          },
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.comfortable,
            selectedBackgroundColor: cs.primaryContainer.withValues(
              alpha: 0.55,
            ),
            selectedForegroundColor: cs.onPrimaryContainer,
            foregroundColor: cs.onSurfaceVariant,
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.32)),
          ),
        ),
        SizedBox(height: t.space16),
        if (presets.isNotEmpty) ...[
          SectionLabel(
            icon: EnjoyIcons.bolt,
            text: l10n.settingsAiProvidersPresetsLabel,
          ),
          SizedBox(height: t.space8),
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
          SizedBox(height: t.space16),
        ],
        TextFormField(
          key: const Key('llm_byok_base_url'),
          controller: widget.baseUrlController,
          decoration: InputDecoration(
            labelText: l10n.settingsAiProvidersBaseUrlLabel,
            hintText: l10n.settingsAiProvidersBaseUrlHint,
          ),
          keyboardType: TextInputType.url,
          autofillHints: const [AutofillHints.url],
        ),
        SizedBox(height: t.space12),
        ByokApiKeyField(
          controller: widget.apiKeyController,
          hasExistingKey: widget.hasExistingKey,
          labelText: l10n.settingsAiProvidersApiKeyLabel,
          maskedPreview: widget.maskedApiKeyPreview,
        ),
        SizedBox(height: t.space12),
        TextFormField(
          controller: widget.modelController,
          decoration: InputDecoration(
            labelText: l10n.settingsAiProvidersModelLabel,
          ),
        ),
        if (widget.apiSpec == LlmApiSpec.openAiCompatible) ...[
          SizedBox(height: t.space12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(t.radiusMd),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.18),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(t.space12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.settingsAiProvidersFetchedModelsLabel,
                      style: tt.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space12),
                  EnjoyButton.secondary(
                    size: EnjoyButtonSize.small,
                    onPressed: _fetchingModels || widget.onFetchModels == null
                        ? null
                        : _fetchModels,
                    icon: _fetchingModels ? null : EnjoyIcons.list,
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
                  ),
                ],
              ),
            ),
          ),
          if (_fetchModelsError != null) ...[
            SizedBox(height: t.space8),
            Text(
              _fetchModelsError!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          if (_fetchedModels.isNotEmpty) ...[
            SizedBox(height: t.space12),
            EnjoyDropdownField<String>(
              label: l10n.settingsAiProvidersFetchedModelsLabel,
              value: _fetchedModels.contains(widget.modelController.text)
                  ? widget.modelController.text
                  : null,
              items: [for (final id in _fetchedModels) (id, id)],
              onChanged: (value) => widget.modelController.text = value,
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _fetchModels() async {
    final fetchModels = widget.onFetchModels;
    if (fetchModels == null) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _fetchingModels = true;
      _fetchModelsError = null;
    });

    try {
      final models = await fetchModels(
        baseUrl: widget.baseUrlController.text,
        apiKey: widget.apiKeyController.text,
      );
      if (!mounted) return;
      setState(() {
        _fetchedModels = models;
        if (models.isEmpty) {
          _fetchModelsError = l10n.settingsAiProvidersFetchModelsEmpty;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _fetchModelsError = l10n.settingsAiProvidersFetchModelsFailed;
        _fetchedModels = const [];
      });
    } finally {
      if (mounted) {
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
    return EnjoyPressable(
      onTap: onTap,
      selected: selected,
      shape: const StadiumBorder(),
      pressedScale: 0.96,
      child: AnimatedContainer(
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
      ),
    );
  }
}
