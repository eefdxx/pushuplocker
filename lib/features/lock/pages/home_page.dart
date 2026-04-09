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
  // ── Dialogs ────────────────────────────────────────────────────────────────

  void _showPermissionDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
            isSuccess ? Colors.green.shade700 : Colors.blueGrey.shade700,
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
            Icon(Icons.fitness_center_rounded, size: 22, color: cs.primary),
            const SizedBox(width: 8),
            const Text('PushUpLocker',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Setup guide',
            icon: Badge(
              isLabelVisible: !setupComplete,
              child: const Icon(Icons.settings_suggest_rounded),
            ),
            onPressed: () =>
                setState(() => _showSetupGuide = !_showSetupGuide),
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
                  const SizedBox(height: 20),
                ],

                // ── Hero Header ─────────────────────────────────
                _buildHeroHeader(cs),
                const SizedBox(height: 28),

                // ── App Selector ────────────────────────────────
                _buildSectionLabel('Pilih aplikasi yang akan dikunci'),
                const SizedBox(height: 12),
                _buildAppSelector(cs),
                const SizedBox(height: 28),

                // ── Target Card ─────────────────────────────────
                _buildTargetCard(cs),
                const SizedBox(height: 28),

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

  /// Step-by-step setup checklist shown when permissions are incomplete.
  Widget _buildSetupGuide(ColorScheme cs, bool setupComplete) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: cs.surfaceContainerHighest.withOpacity(0.5),
        border: Border.all(
          color: cs.outlineVariant.withOpacity(0.5),
        ),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Icon(Icons.checklist_rounded, color: cs.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Setup Wajib',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: cs.primary,
                  ),
                ),
                const Spacer(),
                if (setupComplete)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            size: 13, color: Colors.green.shade700),
                        const SizedBox(width: 4),
                        Text('Selesai',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Step 1: Usage Access
          _buildSetupStep(
            step: '1',
            icon: Icons.bar_chart_rounded,
            title: 'Usage Access',
            subtitle: 'Wajib untuk deteksi app di foreground',
            isDone: _hasUsagePermission,
            actionLabel: 'Aktifkan',
            onAction: () => NativeBridge.openUsageSettings(),
          ),

          // Step 2: Overlay Permission
          _buildSetupStep(
            step: '2',
            icon: Icons.layers_rounded,
            title: 'Tampil di Atas Aplikasi Lain',
            subtitle: 'Wajib untuk menampilkan lock screen',
            isDone: _hasOverlayPermission,
            actionLabel: 'Izinkan',
            onAction: () => NativeBridge.requestOverlayPermission(),
          ),

          // Step 3: Battery Optimization
          _buildSetupStep(
            step: '3',
            icon: Icons.battery_saver_rounded,
            title: 'Battery Optimization',
            subtitle: 'Mencegah sistem mematikan monitoring',
            isDone: !_isBatteryOptimized,
            actionLabel: 'Nonaktifkan',
            onAction: () => NativeBridge.requestBatteryExemption(),
            isLast: true,
          ),

          // Universal Background Permission tip
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 16, color: Colors.blue.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Penting untuk Background Monitoring:\n'
                        '1. Buka Info Aplikasi di bawah\n'
                        '2. Izinkan "Mulai Otomatis" (AutoStart) jika ada\n'
                        '3. Bagian Izin Lainnya/Latar Belakang → Izinkan "Tampilkan jendela pop-up saat berjalan di latar belakang"',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.blue.shade900,
                            fontWeight: FontWeight.w600,
                            height: 1.4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () => NativeBridge.openAppInfoSettings(),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue.shade200,
                      foregroundColor: Colors.blue.shade900,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Buka Info Aplikasi',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Step indicator
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isDone ? Colors.green.shade100 : Colors.grey.shade100,
                  shape: BoxShape.circle,
                ),
                child: isDone
                    ? Icon(Icons.check_rounded,
                        size: 16, color: Colors.green.shade700)
                    : Center(
                        child: Text(step,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13))),
              ),
              const SizedBox(width: 12),
              Icon(icon,
                  size: 20, color: isDone ? Colors.green.shade600 : Colors.grey),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: isDone
                                ? Colors.green.shade700
                                : Colors.black87)),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black54)),
                  ],
                ),
              ),
              if (!isDone)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(actionLabel, style: const TextStyle(fontSize: 12)),
                )
              else
                Icon(Icons.verified_rounded,
                    color: Colors.green.shade600, size: 20),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1, indent: 60),
      ],
    );
  }

  Widget _buildHeroHeader(ColorScheme cs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [
            cs.primary,
            cs.primaryContainer.withOpacity(0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_person_rounded,
                  size: 40, color: Colors.white),
              const Spacer(),
              // Live monitoring badge
              if (_isMonitoringActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                            color: Colors.greenAccent,
                            shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      const Text('Live',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Setup Lock',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            'Pilih aplikasi & target push up untuk mengunci akses.',
            style: TextStyle(
                fontSize: 13, color: Colors.white.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(label,
        style:
            const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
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
                // If it's already locked, pre-fill the target
                final config = widget.appLockService.getLockConfig(app.packageName);
                if (config != null) {
                  _targetController.text = config.targetPushUps.toString();
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 90,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: isSelected ? cs.primary : Colors.white,
                border: Border.all(
                  color: isSelected ? cs.primary : Colors.black12,
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                            color: cs.primary.withOpacity(0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4))
                      ]
                    : [],
              ),
              child: Stack(
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_getIcon(app.iconName),
                          size: 30,
                          color: isSelected ? Colors.white : Colors.black87),
                      const SizedBox(height: 8),
                      Text(app.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              color:
                                  isSelected ? Colors.white : Colors.black87)),
                    ],
                  ),
                  if (isLocked)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: isSelected ? Colors.white : Colors.green,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTargetCard(ColorScheme cs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Target Push Up',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _targetController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Jumlah push up',
                hintText: 'Contoh: 10',
                prefixIcon: Icon(Icons.fitness_center_rounded),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Target push up wajib diisi';
                }
                final n = int.tryParse(v.trim());
                if (n == null || n <= 0) {
                  return 'Masukkan angka yang valid (minimal 1)';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saveLockConfig,
                icon: const Icon(Icons.lock_rounded),
                label: const Text('Simpan & Mulai Monitor'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveLocksList(ColorScheme cs) {
    final activeLocks = widget.appLockService.allActiveLocks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildSectionLabel('Aplikasi Terkunci Saat Ini'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${activeLocks.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: cs.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (activeLocks.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withOpacity(0.3),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
            ),
            child: Column(
              children: [
                Icon(Icons.lock_open_rounded, size: 32, color: cs.onSurfaceVariant.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text(
                  'Belum ada aplikasi yang dikunci',
                  style: TextStyle(color: cs.onSurfaceVariant.withOpacity(0.7)),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: activeLocks.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final config = activeLocks[index];
              return _buildLockStatusCard(config, cs);
            },
          ),
      ],
    );
  }

  Widget _buildLockStatusCard(LockConfig config, ColorScheme cs) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.lock_rounded,
                color: Colors.red.shade600,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    config.appName,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  Text(
                    '${config.targetPushUps} push up',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (_isMonitoringActive) ...[
              _PulseDot(),
              const SizedBox(width: 12),
            ],
            IconButton(
              tooltip: 'Hapus lock',
              onPressed: () => _removeLock(config.packageName),
              icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade400, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated green pulsing dot for "monitoring active" indicator.
class _PulseDot extends StatefulWidget {
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 8,
        height: 8,
        decoration:
            const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
      ),
    );
  }
}
