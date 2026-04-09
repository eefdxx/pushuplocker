import 'package:flutter/material.dart';
import '../data/dummy_apps.dart';
import '../models/lock_app_item.dart';
import '../models/lock_config.dart';
import '../services/app_lock_service.dart';
import '../../../../core/platform/native_bridge.dart';

class HomePage extends StatefulWidget {
  final AppLockService appLockService;
  const HomePage({super.key, required this.appLockService});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _targetController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  LockAppItem? _selectedApp;

  // Permission & status state
  bool _hasUsagePermission = false;
  bool _isBatteryOptimized = false; // true = still optimized (bad)
  bool _hasOverlayPermission = false;
  bool _isMonitoringActive = false;

  // UI state
  bool _showSetupGuide = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedApp = dummyApps.first;

    // Load permission status and restore monitoring if lock was active
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeStatus());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check permissions when returning from Settings
    if (state == AppLifecycleState.resumed) _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _targetController.dispose();
    super.dispose();
  }

  // ── Init & Permissions ────────────────────────────────────────────────────

  Future<void> _initializeStatus() async {
    await _refreshPermissions();

    // Auto-resume monitoring if there are active lock configs
    await widget.appLockService.loadFromNative();
    if (widget.appLockService.hasActiveLock() && _hasUsagePermission) {
      await NativeBridge.startMonitoring();
      if (mounted) setState(() => _isMonitoringActive = true);
    }
  }

  Future<void> _refreshPermissions() async {
    final usage = await NativeBridge.hasUsagePermission();
    final battery = await NativeBridge.isBatteryOptimized();
    final overlay = await NativeBridge.hasOverlayPermission();
    if (mounted) {
      setState(() {
        _hasUsagePermission = usage;
        _isBatteryOptimized = battery;
        _hasOverlayPermission = overlay;
      });
    }
  }

  // ── Lock Config ───────────────────────────────────────────────────────────

  Future<void> _saveLockConfig() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedApp == null) return;

    if (!_hasUsagePermission || !_hasOverlayPermission) {
      _showPermissionDialog();
      return;
    }

    final config = LockConfig(
      appName: _selectedApp!.name,
      packageName: _selectedApp!.packageName,
      targetPushUps: int.parse(_targetController.text.trim()),
    );

    await widget.appLockService.saveLockConfig(config);
    setState(() => _isMonitoringActive = true);

    _showSnackBar(
      '🔒 ${config.appName} dikunci — ${config.targetPushUps} push up',
      isSuccess: true,
    );
  }

  Future<void> _removeLock(String packageName) async {
    await widget.appLockService.clearLock(packageName);
    if (!widget.appLockService.hasActiveLock()) {
      setState(() => _isMonitoringActive = false);
    } else {
      setState(() {});
    }
    _showSnackBar('🔓 Lock dihapus untuk $packageName', isSuccess: false);
  }

  // ── Dialogs ────────────────────────────────────────────────────────────────

  void _showPermissionDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.security_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Text('Izin Diperlukan'),
          ],
        ),
        content: const Text(
          'PushUpLocker memerlukan akses:\n'
          '1. Usage Stats (Deteksi aplikasi)\n'
          '2. Draw Over Other Apps (Menampilkan lock screen instan)\n\n'
          'Silakan lengkapi Setup Wajib di atas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _showSetupGuide = true);
            },
            child: const Text('Buka Setup'),
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _showSnackBar(String message, {required bool isSuccess}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor:
            isSuccess ? Colors.green.shade800 : Colors.blueGrey.shade800,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  IconData _getIcon(String iconName) {
    switch (iconName) {
      case 'camera':
        return Icons.camera_alt_rounded;
      case 'music_note':
        return Icons.music_note_rounded;
      case 'play_circle':
        return Icons.play_circle_fill_rounded;
      case 'chat_bubble':
        return Icons.chat_bubble_rounded;
      case 'group':
        return Icons.groups_rounded;
      default:
        return Icons.apps_rounded;
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final setupComplete = _hasUsagePermission && !_isBatteryOptimized && _hasOverlayPermission;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fitness_center_rounded, size: 24, color: Colors.blueAccent),
            const SizedBox(width: 10),
            const Text('PushUpLocker', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Setup guide',
            icon: Badge(
              isLabelVisible: !setupComplete,
              child: const Icon(Icons.settings_suggest_rounded),
            ),
            onPressed: () => setState(() => _showSetupGuide = !_showSetupGuide),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_showSetupGuide || !setupComplete) ...[
                  _buildSetupGuide(cs, setupComplete),
                  const SizedBox(height: 24),
                ],

                // ── Hero Header ─────────────────────────────────
                _buildHeroHeader(cs),
                const SizedBox(height: 32),

                // ── App Selector ────────────────────────────────
                _buildSectionLabel('Pilih Aplikasi'),
                const SizedBox(height: 16),
                _buildAppSelector(cs),
                const SizedBox(height: 32),

                // ── Target Card ─────────────────────────────────
                _buildTargetCard(cs),
                const SizedBox(height: 32),

                // ── Status List ─────────────────────────────────
                _buildActiveLocksList(cs),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Widget Builders ────────────────────────────────────────────────────────

  Widget _buildSetupGuide(ColorScheme cs, bool setupComplete) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: cs.surfaceContainerHighest.withOpacity(0.3),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                const Icon(Icons.checklist_rounded, color: Colors.orange, size: 24),
                const SizedBox(width: 12),
                const Text('Setup Wajib', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                if (setupComplete)
                  const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
              ],
            ),
          ),
          const Divider(height: 1),
          _buildSetupStep(
            step: '1',
            icon: Icons.bar_chart_rounded,
            title: 'Usage Access',
            subtitle: 'Deteksi aplikasi aktif',
            isDone: _hasUsagePermission,
            actionLabel: 'Aktifkan',
            onAction: () => NativeBridge.openUsageSettings(),
          ),
          _buildSetupStep(
            step: '2',
            icon: Icons.layers_rounded,
            title: 'Izin Overlay',
            subtitle: 'Menampilkan lock screen',
            isDone: _hasOverlayPermission,
            actionLabel: 'Izinkan',
            onAction: () => NativeBridge.requestOverlayPermission(),
          ),
          _buildSetupStep(
            step: '3',
            icon: Icons.battery_saver_rounded,
            title: 'Optimasi Baterai',
            subtitle: 'Bypass mode hemat daya',
            isDone: !_isBatteryOptimized,
            actionLabel: 'Disable',
            onAction: () => NativeBridge.requestBatteryExemption(),
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSetupStep({
    required String step,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDone,
    required String actionLabel,
    required VoidCallback onAction,
    bool isLast = false,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: isDone ? Colors.green.withOpacity(0.1) : Colors.white.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: isDone 
              ? const Icon(Icons.check_rounded, size: 18, color: Colors.green)
              : Center(child: Text(step, style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isDone ? Colors.green : null)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
          trailing: isDone ? null : TextButton(onPressed: onAction, child: Text(actionLabel)),
        ),
        if (!isLast) const Divider(height: 1, indent: 70),
      ],
    );
  }

  Widget _buildHeroHeader(ColorScheme cs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(color: Colors.blue.withOpacity(0.2), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.security_rounded, size: 36, color: Colors.white),
              const Spacer(),
              if (_isMonitoringActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      CircleAvatar(radius: 3, backgroundColor: Colors.greenAccent),
                      SizedBox(width: 8),
                      Text('Aktif', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Atur Kunci Aplikasi', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text('Paksa dirimu push up sebelum main HP!', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold));
  }

  Widget _buildAppSelector(ColorScheme cs) {
    return SizedBox(
      height: 110,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dummyApps.length,
        separatorBuilder: (i, j) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final app = dummyApps[index];
          final isSelected = _selectedApp == app;
          final isLocked = widget.appLockService.shouldBlockPackage(app.packageName);

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedApp = app;
                final config = widget.appLockService.getLockConfig(app.packageName);
                if (config != null) _targetController.text = config.targetPushUps.toString();
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 100,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: isSelected ? Colors.blueAccent : const Color(0xFF1E293B),
                border: Border.all(color: isSelected ? Colors.blueAccent : Colors.white.withOpacity(0.05)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_getIcon(app.iconName), size: 32, color: Colors.white),
                  const SizedBox(height: 10),
                  Text(app.name, textAlign: TextAlign.center, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  if (isLocked) const Icon(Icons.lock_rounded, size: 14, color: Colors.orangeAccent),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTargetCard(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Target Push Up', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _targetController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Jumlah Push Up',
              prefixIcon: Icon(Icons.fitness_center_rounded),
            ),
            validator: (v) => (v == null || v.isEmpty) ? 'Wajib diisi' : null,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _saveLockConfig,
            child: const Text('Aktifkan Kunci'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveLocksList(ColorScheme cs) {
    final activeLocks = widget.appLockService.allActiveLocks;
    if (activeLocks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('Daftar Terkunci'),
        const SizedBox(height: 16),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: activeLocks.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final config = activeLocks[index];
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const CircleAvatar(backgroundColor: Colors.redAccent, child: Icon(Icons.lock_rounded, color: Colors.white, size: 20)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(config.appName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                        Text('${config.targetPushUps} Push Up', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                    onPressed: () => _removeLock(config.packageName),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
