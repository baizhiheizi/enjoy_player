part of 'email_otp_sign_in_flow.dart';

class _SignInBrandHeader extends StatelessWidget {
  const _SignInBrandHeader({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final size = compact ? 56.0 : 72.0;

    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(t.radiusXl),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 12),
          child: SvgPicture.asset('assets/logo-light.svg', fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _SignInStepCard extends StatelessWidget {
  const _SignInStepCard({
    required this.title,
    required this.children,
    this.compactHeader = false,
    this.prompt,
  });

  final bool compactHeader;
  final String title;
  final String? prompt;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return EnjoyCard(
      padding: EdgeInsets.all(t.space24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SignInBrandHeader(compact: compactHeader),
          SizedBox(height: t.space24),
          Text(
            title,
            textAlign: TextAlign.center,
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (prompt case final prompt?) ...[
            SizedBox(height: t.space8),
            Text(
              prompt,
              textAlign: TextAlign.center,
              style: tt.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            SizedBox(height: t.space24),
          ] else
            SizedBox(height: t.space16),
          ...children,
        ],
      ),
    );
  }
}
