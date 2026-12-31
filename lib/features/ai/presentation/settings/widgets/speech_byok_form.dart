import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_dropdown_field.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:enjoy_player/features/ai/presentation/settings/widgets/byok_api_key_field.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum SpeechByokFormMode {
  /// Azure subscription key + region only (assessment).
  assessment,

  /// OpenAI-compatible or Azure Speech (ASR / TTS).
  speech,
}

/// Speech BYOK fields for assessment (Azure) or ASR/TTS (OpenAI vs Azure).
class SpeechByokForm extends StatefulWidget {
  const SpeechByokForm({
    super.key,
    required this.mode,
    required this.apiKeyController,
    required this.regionController,
    required this.hasExistingKey,
    this.kind = SpeechByokKind.openAiCompatible,
    this.baseUrlController,
    this.modelController,
    this.maskedApiKeyPreview,
    this.onKindChanged,
    this.openAiKindLabel,
    this.modelLabelText,
    this.modelHintText,
    this.baseUrlError,
    this.apiKeyError,
    this.modelError,
    this.regionError,
    this.onFieldChanged,
    this.twoColumn = false,
  });

  final SpeechByokFormMode mode;
  final SpeechByokKind kind;
  final TextEditingController apiKeyController;
  final TextEditingController regionController;
  final TextEditingController? baseUrlController;
  final TextEditingController? modelController;
  final bool hasExistingKey;
  final String? maskedApiKeyPreview;
  final ValueChanged<SpeechByokKind>? onKindChanged;
  final String? openAiKindLabel;
  final String? modelLabelText;
  final String? modelHintText;
  final String? baseUrlError;
  final String? apiKeyError;
  final String? modelError;
  final String? regionError;
  final VoidCallback? onFieldChanged;
  final bool twoColumn;

  bool get _isAzure =>
      mode == SpeechByokFormMode.assessment ||
      (mode == SpeechByokFormMode.speech && kind == SpeechByokKind.azureSpeech);

  @override
  State<SpeechByokForm> createState() => _SpeechByokFormState();
}

class _SpeechByokFormState extends State<SpeechByokForm> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final apiKeyLabel = widget._isAzure
        ? l10n.settingsAiProvidersSpeechSubscriptionKeyLabel
        : l10n.settingsAiProvidersApiKeyLabel;
    final monoStyle = enjoyMonoStyle(context, size: 13.5, color: t.ink);

    final apiKeyField = ByokApiKeyField(
      controller: widget.apiKeyController,
      hasExistingKey: widget.hasExistingKey,
      labelText: apiKeyLabel,
      maskedPreview: widget.maskedApiKeyPreview,
      errorText: widget.apiKeyError,
      onChanged: (_) => widget.onFieldChanged?.call(),
    );

    final baseUrlField = (!widget._isAzure && widget.baseUrlController != null)
        ? EnjoyLabeledField(
            label: l10n.settingsAiProvidersBaseUrlLabel,
            child: TextField(
              controller: widget.baseUrlController,
              style: monoStyle,
              onChanged: (_) => widget.onFieldChanged?.call(),
              decoration: InputDecoration(
                hintText: l10n.settingsAiProvidersBaseUrlHint,
                errorText: widget.baseUrlError,
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
            ),
          )
        : null;

    final modelField = (!widget._isAzure && widget.modelController != null)
        ? EnjoyLabeledField(
            label:
                widget.modelLabelText ??
                l10n.settingsAiProvidersSpeechWhisperModelLabel,
            child: TextField(
              controller: widget.modelController,
              style: monoStyle,
              onChanged: (_) => widget.onFieldChanged?.call(),
              decoration: InputDecoration(
                hintText:
                    widget.modelHintText ??
                    l10n.settingsAiProvidersSpeechWhisperModelHint,
                errorText: widget.modelError,
              ),
              autocorrect: false,
            ),
          )
        : null;

    final regionField = widget._isAzure
        ? EnjoyLabeledField(
            label: l10n.settingsAiProvidersSpeechRegionLabel,
            child: TextField(
              controller: widget.regionController,
              style: monoStyle,
              onChanged: (_) => widget.onFieldChanged?.call(),
              decoration: InputDecoration(
                hintText: l10n.settingsAiProvidersSpeechRegionHint,
                errorText: widget.regionError,
              ),
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
            ),
          )
        : null;

    final vendorControl = widget.mode == SpeechByokFormMode.speech
        ? EnjoyLabeledField(
            label: l10n.settingsAiProvidersSpeechKindLabel,
            child: EnjoySegmentedControl<SpeechByokKind>(
              expand: true,
              segments: [
                EnjoySegment(
                  value: SpeechByokKind.openAiCompatible,
                  label:
                      widget.openAiKindLabel ??
                      l10n.settingsAiProvidersSpeechKindOpenAi,
                ),
                EnjoySegment(
                  value: SpeechByokKind.azureSpeech,
                  label: l10n.settingsAiProvidersSpeechKindAzure,
                ),
              ],
              value: widget.kind,
              onChanged: (next) => widget.onKindChanged?.call(next),
            ),
          )
        : null;

    if (widget.twoColumn) {
      if (widget._isAzure) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (vendorControl != null) ...[
              vendorControl,
              SizedBox(height: t.space12),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: apiKeyField),
                if (regionField != null) ...[
                  SizedBox(width: t.space12),
                  Expanded(child: regionField),
                ],
              ],
            ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vendorControl != null) ...[
            vendorControl,
            SizedBox(height: t.space12),
          ],
          if (baseUrlField != null) ...[
            baseUrlField,
            SizedBox(height: t.space12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: apiKeyField),
              if (modelField != null) ...[
                SizedBox(width: t.space12),
                Expanded(child: modelField),
              ],
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vendorControl != null) ...[
          vendorControl,
          SizedBox(height: t.space12),
        ],
        if (baseUrlField != null) ...[
          baseUrlField,
          SizedBox(height: t.space12),
        ],
        apiKeyField,
        if (modelField != null) ...[SizedBox(height: t.space12), modelField],
        if (regionField != null) ...[SizedBox(height: t.space12), regionField],
      ],
    );
  }
}
