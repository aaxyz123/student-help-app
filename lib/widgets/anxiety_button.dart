import 'package:flutter/material.dart';

typedef AnxietyBreakCallback = Future<void> Function(int breakMinutes);

class AnxietyButton extends StatelessWidget {
  const AnxietyButton({
    super.key,
    this.onBreakDone,
  });

  final AnxietyBreakCallback? onBreakDone;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () async {
        final minutes = await showDialog<int>(
          context: context,
          builder: (_) => const _BreathingDialog(),
        );

        if (minutes != null && onBreakDone != null) {
          await onBreakDone!(minutes);
        }
      },
      backgroundColor: const Color(0xFF0FA3B1),
      icon: const Icon(Icons.self_improvement),
      label: const Text('Anxiety Break'),
    );
  }
}

class _BreathingDialog extends StatefulWidget {
  const _BreathingDialog();

  @override
  State<_BreathingDialog> createState() => _BreathingDialogState();
}

class _BreathingDialogState extends State<_BreathingDialog> {
  int _phase = 0;
  int _cycle = 1;

  static const List<String> _phases = [
    'Inhale slowly for 4 seconds',
    'Hold for 4 seconds',
    'Exhale slowly for 6 seconds',
  ];

  static const List<String> _tips = [
    'Relax your shoulders.',
    'Unclench your jaw.',
    'Focus on one calm thought.',
  ];

  @override
  Widget build(BuildContext context) {
    final done = _cycle > 3;

    return AlertDialog(
      backgroundColor: const Color(0xFF222222),
      title: const Text('Mini Reset', style: TextStyle(color: Colors.white)),
      content: SizedBox(
        width: 320,
        child: done
            ? const Text(
                'Nice work. You took a 10-minute mental reset.\n\nYour planner can now adapt with extra breaks.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cycle $_cycle of 3',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _phases[_phase],
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _tips[_phase],
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
      ),
      actions: [
        if (!done)
          TextButton(
            onPressed: () {
              setState(() {
                if (_phase < 2) {
                  _phase += 1;
                } else {
                  _phase = 0;
                  _cycle += 1;
                }
              });
            },
            child: const Text('Next Breath'),
          ),
        if (done)
          TextButton(
            onPressed: () => Navigator.pop(context, 10),
            child: const Text('Done'),
          ),
      ],
    );
  }
}
