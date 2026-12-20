import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/curriculum/module_config.dart';
import '../../core/session/level_session.dart';
import '../theme/landing_tokens.dart';
import '../widgets/hint_banner.dart';
import '../widgets/hint_button.dart';
import '../widgets/landing/landing_button.dart';
import '../widgets/wokwi_embed.dart';

/// Hands-on Arduino lesson hosted by Wokwi. The provider's editor and circuit
/// simulator stay together so learners can change a sketch and immediately
/// see the hardware response. Wokwi cannot tell the app how a run went, so the
/// lab is completed by answering questions about what the simulation shows.
class ArduinoSimulatorScreen extends StatefulWidget {
  final LevelSession session;
  final WinCallback onWin;
  final VoidCallback onBack;

  const ArduinoSimulatorScreen({
    super.key,
    required this.session,
    required this.onWin,
    required this.onBack,
  });

  @override
  State<ArduinoSimulatorScreen> createState() => _ArduinoSimulatorScreenState();
}

class _ArduinoSimulatorScreenState extends State<ArduinoSimulatorScreen> {
  late final ArduinoSimulatorConfig _config =
      widget.session.module.config as ArduinoSimulatorConfig;
  late final List<TextEditingController> _answers = [
    for (final _ in _config.checkpoints) TextEditingController(),
  ];
  final Set<int> _passed = {};
  final Set<int> _wrong = {};
  bool _isSyncing = false;

  bool get _isSolved => _passed.length == _config.checkpoints.length;

  @override
  void dispose() {
    for (final answer in _answers) {
      answer.dispose();
    }
    super.dispose();
  }

  void _check(int index) {
    if (_passed.contains(index)) return;
    final isRight = _config.checkpoints[index].accepts(_answers[index].text);
    setState(() {
      if (isRight) {
        _passed.add(index);
        _wrong.remove(index);
      } else {
        _wrong.add(index);
      }
    });
    if (!isRight) {
      widget.session.recordFailedRun();
    } else if (_isSolved) {
      widget.session.markSolved();
    }
  }

  Future<void> _finish() async {
    setState(() => _isSyncing = true);
    await widget.onWin(
      linesUsed: _config.checkpoints.length,
      executionMs: widget.session.elapsedMs,
    );
  }

  Future<void> _copySketch() async {
    await Clipboard.setData(ClipboardData(text: _config.starterSketch!));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sketch copied. Replace the code in Wokwi with it.'),
      ),
    );
  }

  /// What the tutor gets to see.
  String _currentWork() => [
    for (final (index, checkpoint) in _config.checkpoints.indexed)
      'Checkpoint: ${checkpoint.question}\n'
          'Student answer: ${switch (_answers[index].text.trim()) {
            '' => '(not answered)',
            final answer => answer,
          }}',
  ].join('\n\n');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LandingTokens.voidBlack,
      body: SafeArea(
        child: Column(
          children: [
            _LabHeader(
              title: widget.session.module.title,
              session: widget.session,
              currentWork: _currentWork,
              onBack: widget.onBack,
            ),
            HintBanner(session: widget.session),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 900;
                    // Both stay on screen: a hidden simulator would lose the
                    // learner's sketch.
                    return Flex(
                      direction: isWide ? Axis.horizontal : Axis.vertical,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: _guide()),
                        const SizedBox.square(dimension: 12),
                        Expanded(flex: 3, child: _simulator()),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _simulator() => ClipRRect(
    borderRadius: LandingTokens.mediumRadius,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: LandingTokens.carbon,
        border: Border.all(color: LandingTokens.hairlineStrong),
      ),
      child: WokwiEmbed(projectUrl: _config.projectUrl),
    ),
  );

  Widget _guide() => Container(
    decoration: BoxDecoration(
      color: LandingTokens.carbon,
      borderRadius: LandingTokens.mediumRadius,
      border: Border.all(color: LandingTokens.hairline),
    ),
    child: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          _config.instruction,
          style: const TextStyle(
            color: LandingTokens.textPrimary,
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'You do not need a Wokwi account. Your sketch stays in Wokwi, so '
          'copy it out before you leave if you want to keep it.',
          style: LandingTokens.body(fontSize: 12),
        ),
        if (_config.starterSketch case final sketch?) ...[
          const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: LandingTokens.voidBlack,
              borderRadius: LandingTokens.smallRadius,
              border: Border.all(color: LandingTokens.hairlineStrong),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                sketch.trimRight(),
                style: LandingTokens.mono(fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: CinematicOutlineButton(
              label: 'Copy sketch',
              icon: Icons.copy,
              compact: true,
              onPressed: _copySketch,
            ),
          ),
        ],
        const SizedBox(height: 18),
        for (final (index, checkpoint) in _config.checkpoints.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CheckpointCard(
              checkpoint: checkpoint,
              answer: _answers[index],
              isPassed: _passed.contains(index),
              isWrong: _wrong.contains(index),
              onCheck: () => _check(index),
            ),
          ),
        if (_isSolved)
          Align(
            alignment: Alignment.centerLeft,
            child: GradientButton(
              label: _isSyncing ? 'Syncing...' : 'Complete lab',
              icon: _isSyncing ? Icons.sync : Icons.flag,
              compact: true,
              onPressed: _isSyncing ? null : _finish,
            ),
          ),
      ],
    ),
  );
}

class _CheckpointCard extends StatelessWidget {
  final LabCheckpoint checkpoint;
  final TextEditingController answer;
  final bool isPassed;
  final bool isWrong;
  final VoidCallback onCheck;

  const _CheckpointCard({
    required this.checkpoint,
    required this.answer,
    required this.isPassed,
    required this.isWrong,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: LandingTokens.panel,
      borderRadius: LandingTokens.mediumRadius,
      border: Border.all(
        color: isPassed
            ? LandingTokens.signal.withValues(alpha: 0.45)
            : LandingTokens.hairline,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          checkpoint.question,
          style: const TextStyle(
            color: LandingTokens.textPrimary,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        if (isPassed)
          Text(
            '\u2713 ${answer.text.trim()}. ${checkpoint.explanation}',
            style: LandingTokens.mono(color: LandingTokens.signal),
          )
        else ...[
          TextField(
            controller: answer,
            onSubmitted: (_) => onCheck(),
            style: LandingTokens.mono(),
            cursorColor: LandingTokens.ember,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Your answer',
              hintStyle: LandingTokens.mono(color: LandingTokens.textFaint),
              filled: true,
              fillColor: LandingTokens.voidBlack,
              errorText: isWrong
                  ? 'Not quite. Look at the simulation again.'
                  : null,
              enabledBorder: const OutlineInputBorder(
                borderRadius: LandingTokens.smallRadius,
                borderSide: BorderSide(color: LandingTokens.hairlineStrong),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: LandingTokens.smallRadius,
                borderSide: BorderSide(color: LandingTokens.ember, width: 2),
              ),
              border: const OutlineInputBorder(
                borderRadius: LandingTokens.smallRadius,
              ),
            ),
          ),
          const SizedBox(height: 10),
          GradientButton(
            label: 'Check',
            icon: Icons.check,
            compact: true,
            onPressed: onCheck,
          ),
        ],
      ],
    ),
  );
}

class _LabHeader extends StatelessWidget {
  final String title;
  final LevelSession session;
  final ValueGetter<String> currentWork;
  final VoidCallback onBack;

  const _LabHeader({
    required this.title,
    required this.session,
    required this.currentWork,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: LandingTokens.hairline)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to home',
            onPressed: onBack,
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: LandingTokens.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: LandingTokens.ember.withValues(alpha: 0.12),
              border: Border.all(
                color: LandingTokens.ember.withValues(alpha: 0.55),
              ),
              borderRadius: LandingTokens.smallRadius,
            ),
            child: const Icon(
              Icons.memory_rounded,
              color: LandingTokens.ember,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LandingTokens.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          HintButton(
            session: session,
            currentWork: currentWork,
            iconOnly: constraints.maxWidth < 700,
          ),
        ],
      ),
    ),
  );
}
