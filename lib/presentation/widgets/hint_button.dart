import 'package:flutter/material.dart';

import '../../core/session/level_session.dart';
import '../theme/landing_tokens.dart';
import 'landing/landing_button.dart';

/// Unlocks the next hint of a level.
class HintButton extends StatelessWidget {
  final LevelSession session;

  /// What the learner has so far, for the tutor to look at.
  final ValueGetter<String> currentWork;
  final bool iconOnly;

  const HintButton({
    super.key,
    required this.session,
    required this.currentWork,
    this.iconOnly = false,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final label = !session.hasHintsLeft
          ? 'No more hints'
          : session.canGetHint
          ? 'Hint ${session.hints.length + 1}/${LevelSession.maxHints} (Ad)'
          : 'Getting hint';
      final onPressed = session.canGetHint
          ? () => session.getHint(currentWork)
          : null;

      if (!iconOnly) {
        return CinematicOutlineButton(
          label: label,
          onPressed: onPressed,
          icon: Icons.lightbulb,
          compact: true,
        );
      }
      return IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: const Icon(Icons.lightbulb, size: 16),
        style: IconButton.styleFrom(
          foregroundColor: LandingTokens.textPrimary,
          disabledForegroundColor: LandingTokens.textFaint,
          shape: const RoundedRectangleBorder(
            borderRadius: LandingTokens.smallRadius,
            side: BorderSide(color: LandingTokens.hairlineStrong),
          ),
        ),
      );
    },
  );
}
