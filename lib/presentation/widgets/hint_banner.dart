import 'package:flutter/material.dart';

import '../../core/session/level_session.dart';
import '../theme/landing_tokens.dart';

/// Shows the hints that were unlocked in a level. The newest is in front, and
/// the arrows go back to the earlier ones.
class HintBanner extends StatelessWidget {
  final LevelSession session;

  const HintBanner({super.key, required this.session});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      if (session.isLoadingHint) {
        return const _BannerCard(
          leading: SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: LandingTokens.signal,
            ),
          ),
          heading: 'AI tutor',
          message: 'Looking at your work...',
        );
      }
      if (session.hints.isEmpty) return const SizedBox.shrink();
      // A new key for every new hint, so that the banner jumps to it.
      return _HintPager(
        key: ValueKey(session.hints.length),
        hints: session.hints,
      );
    },
  );
}

class _HintPager extends StatefulWidget {
  final List<LevelHint> hints;

  const _HintPager({super.key, required this.hints});

  @override
  State<_HintPager> createState() => _HintPagerState();
}

class _HintPagerState extends State<_HintPager> {
  late int _index = widget.hints.length - 1;

  @override
  Widget build(BuildContext context) {
    final hint = widget.hints[_index];
    return _BannerCard(
      leading: Icon(
        hint.isAi ? Icons.smart_toy : Icons.lightbulb,
        color: LandingTokens.signal,
        size: 16,
      ),
      heading: 'Hint ${_index + 1}: ${hint.title}',
      message: hint.message,
      trailing: widget.hints.length == 1
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _arrow('Earlier hint', Icons.chevron_left, _index - 1),
                _arrow('Later hint', Icons.chevron_right, _index + 1),
              ],
            ),
    );
  }

  Widget _arrow(String tooltip, IconData icon, int target) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    color: LandingTokens.signal,
    disabledColor: LandingTokens.textFaint,
    onPressed: target < 0 || target >= widget.hints.length
        ? null
        : () => setState(() => _index = target),
    icon: Icon(icon, size: 18),
  );
}

class _BannerCard extends StatelessWidget {
  final Widget leading;
  final String heading;
  final String message;
  final Widget? trailing;

  const _BannerCard({
    required this.leading,
    required this.heading,
    required this.message,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: LandingTokens.motionFor(context, LandingTokens.motionSlow),
    curve: Curves.easeOut,
    builder: (context, shown, child) => Opacity(
      opacity: shown,
      child: Transform.translate(
        offset: Offset(0, 20 * (1 - shown)),
        child: child,
      ),
    ),
    child: Container(
      width: double.infinity,
      color: LandingTokens.voidBlack,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Container(
        // Long hints scroll, so that they never push the game off the screen.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.25,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: LandingTokens.signal.withValues(alpha: 0.07),
          borderRadius: LandingTokens.mediumRadius,
          border: Border.all(
            color: LandingTokens.signal.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: leading),
            const SizedBox(width: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: LandingTokens.mono(
                          fontSize: 12,
                          color: LandingTokens.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(message, style: LandingTokens.mono()),
                    ],
                  ),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );
}
