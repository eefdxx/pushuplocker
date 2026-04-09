import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/user_profile_service.dart';

class MePage extends StatefulWidget {
  const MePage({super.key});

  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  final _service = UserProfileService();
  late UserProfile _profile;
  bool _isLoading = true;

  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _ageController = TextEditingController();
  final _targetController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final profile = await _service.getProfile();
    await _service.getTodayPushUps(); // Ensures notifier is updated
    if (mounted) {
      setState(() {
        _profile = profile;
        _heightController.text = profile.height.toString();
        _weightController.text = profile.weight.toString();
        _ageController.text = profile.age.toString();
        _targetController.text = profile.dailyPushUpTarget.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    final h = double.tryParse(_heightController.text) ?? _profile.height;
    final w = double.tryParse(_weightController.text) ?? _profile.weight;
    final a = int.tryParse(_ageController.text) ?? _profile.age;
    final t = int.tryParse(_targetController.text) ?? _profile.dailyPushUpTarget;

    final newProfile = UserProfile(
      height: h, 
      weight: w, 
      age: a, 
      dailyPushUpTarget: t,
    );
    
    await _service.saveProfile(newProfile);
    if (mounted) {
      setState(() => _profile = newProfile);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil & Target diperbarui!'), 
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final theme = Theme.of(context);
    final darkBg = theme.scaffoldBackgroundColor;
    final cardBg = theme.cardTheme.color ?? const Color(0xFF1E293B);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120.0,
            floating: false,
            pinned: true,
            backgroundColor: darkBg,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text(
                'My Progress', 
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              centerTitle: false,
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.blue.withOpacity(0.3), darkBg],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Main Progress Ring with Real-time listener ---
                  ValueListenableBuilder<int>(
                    valueListenable: _service.pushUpsNotifier,
                    builder: (context, pushUps, child) {
                      final calories = _service.calculateCalories(pushUps, _profile);
                      return _buildMainDashboard(pushUps, calories);
                    },
                  ),
                  const SizedBox(height: 32),

                  // --- User Profile Inputs ---
                  const Text(
                    'Pengaturan Profil & Target',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildProfileForm(cardBg),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainDashboard(int pushUps, double calories) {
    final target = _profile.dailyPushUpTarget > 0 ? _profile.dailyPushUpTarget : 100;
    final progress = (pushUps / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatItem('Kalori', calories.toStringAsFixed(1), 'kcal', Icons.local_fire_department_rounded, Colors.orange),
              _buildStatItem('Push Ups', pushUps.toString(), 'kali', Icons.fitness_center_rounded, Colors.blue),
            ],
          ),
          const SizedBox(height: 32),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 180,
                height: 180,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 16,
                  backgroundColor: Colors.white.withOpacity(0.05),
                  color: Colors.blueAccent,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$pushUps',
                    style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'DARI $target',
                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12, letterSpacing: 1.5),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Target: $target per hari',
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, String unit, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(width: 2),
                Text(unit, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfileForm(Color cardBg) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          _buildDarkTextField(_targetController, 'Target Push Up Harian', Icons.ads_click_rounded),
          const SizedBox(height: 16),
          _buildDarkTextField(_heightController, 'Tinggi Badan (cm)', Icons.height),
          const SizedBox(height: 16),
          _buildDarkTextField(_weightController, 'Berat Badan (kg)', Icons.monitor_weight_outlined),
          const SizedBox(height: 16),
          _buildDarkTextField(_ageController, 'Usia', Icons.cake_outlined),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saveProfile,
              child: const Text('Simpan Perubahan'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkTextField(TextEditingController controller, String label, IconData icon) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
      ),
    );
  }
}
