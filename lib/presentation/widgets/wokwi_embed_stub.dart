import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/landing_tokens.dart';
import 'landing/landing_button.dart';

/// Native fallback. Wokwi runs in a browser, so outside Flutter Web the lab
/// opens there and the learner answers the checkpoints back in the app.
class WokwiEmbed extends StatelessWidget {
  final String projectUrl;

  const WokwiEmbed({super.key, required this.projectUrl});

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var isOpen = false;
    try {
      isOpen = await launchUrl(
        Uri.parse(projectUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('Wokwi could not be opened: $error');
    }
    if (isOpen) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Open $projectUrl in your browser.')),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.web_rounded, color: LandingTokens.ember, size: 34),
          const SizedBox(height: 12),
          const Text(
            'The simulator runs in your browser. Come back here to answer the '
            'questions.',
            textAlign: TextAlign.center,
            style: TextStyle(color: LandingTokens.textPrimary),
          ),
          const SizedBox(height: 16),
          CinematicOutlineButton(
            label: 'Open simulator',
            icon: Icons.open_in_new,
            compact: true,
            onPressed: () => _open(context),
          ),
        ],
      ),
    ),
  );
}
