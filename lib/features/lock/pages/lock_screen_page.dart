import 'package:flutter/material.dart';
import '../controllers/lock_controller.dart';

class LockScreenPage extends StatefulWidget {
  final LockController controller;

  const LockScreenPage({super.key, required this.controller});

  @override
  State<LockScreenPage> createState() => _LockScreenPageState();
}

class _LockScreenPageState extends State<LockScreenPage>
    with SingleTickerProviderStateMixin {
  late final LockController _controller;
  late AnimationController _animController;
  late Animation<double> _scaleAnim;
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller;
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _onPushUp() async {
    if (_controller.isUnlocked) return;

    // Button press animation
    await _animController.forward();
    await _animController.reverse();

    setState(() {
      _controller.increment();
    });

    if (_controller.isUnlocked) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) {
        setState(() => _canPop = true);
        Navigator.pop(context, true); // true = unlocked
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = _controller.progress;
    final isUnlocked = _controller.isUnlocked;

    return PopScope(
      canPop: _canPop,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                // ── Header ──────────────────────────────────────
                Row(
                  children: [
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isUnlocked
                            ? Colors.green.withOpacity(0.1)
                            : Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isUnlocked
                              ? Colors.green.withOpacity(0.3)
                              : Colors.red.withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        isUnlocked ? 'Unlocked' : 'Locked',
                        style: TextStyle(
                          color: isUnlocked ? Colors.greenAccent : Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // ── Lock icon + App name ──────────────────────────
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Icon(
                    isUnlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_rounded,
                    key: ValueKey(isUnlocked),
                    size: 80,
                    color: isUnlocked ? Colors.greenAccent : Colors.white.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _controller.appName,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isUnlocked
                      ? 'Akses dibuka! Kembali ke beranda...'
                      : 'Selesaikan push up untuk membuka akses',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 48),

                // ── Progress Ring Area ────────────────────────────
                SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 14,
                          backgroundColor: Colors.white.withOpacity(0.05),
                          color: isUnlocked ? Colors.greenAccent : colorScheme.primary,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_controller.currentCount}',
                            style: TextStyle(
                              fontSize: 52,
                              fontWeight: FontWeight.w800,
                              color: isUnlocked ? Colors.greenAccent : Colors.white,
                            ),
                          ),
                          Text(
                            'DARI ${_controller.target}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.5),
                              fontSize: 12,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  isUnlocked
                      ? '🎉 Target Tercapai!'
                      : '${_controller.remaining} push up lagi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isUnlocked ? Colors.greenAccent : Colors.white,
                  ),
                ),
                const Spacer(),

                // ── Push Up Button ────────────────────────────────
                AnimatedBuilder(
                  animation: _scaleAnim,
                  builder: (context, child) => Transform.scale(
                    scale: _scaleAnim.value,
                    child: child,
                  ),
                  child: GestureDetector(
                    onTap: isUnlocked ? null : _onPushUp,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: double.infinity,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: isUnlocked ? Colors.greenAccent : colorScheme.primary,
                        boxShadow: [
                          BoxShadow(
                            color: (isUnlocked ? Colors.greenAccent : colorScheme.primary)
                                .withOpacity(0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isUnlocked
                                ? Icons.check_circle_rounded
                                : Icons.fitness_center_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isUnlocked ? 'Unlocked!' : 'Push Up!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    setState(() => _canPop = true);
                    Navigator.pop(context, false);
                  },
                  child: Text(
                    'Batal',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
