import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/app_language.dart';
import '../../services/api_service.dart';
import '../../services/project_state.dart';
import '../../widgets/user_greeting_header.dart';
import '../../widgets/kruhub_visuals.dart';
import '../admin_shell_screen.dart';
import '../auth/login_screen.dart';
import '../feature_center_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _isLoading = true;
  String _language = 'en';
  final ValueNotifier<bool> _notificationsEnabled = ValueNotifier(true);
  final ValueNotifier<bool> _keyboardSafeMode = ValueNotifier(true);
  final ValueNotifier<bool> _locationTracking = ValueNotifier(false);
  final ValueNotifier<bool> _darkMode = ValueNotifier(true);

  String _text(String english, String indonesian) =>
      AppLanguage.text(context, english, indonesian);

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    try {
      final user = await ApiService.getUserProfile();
      if (mounted) {
        setState(() {
          _user = user;
          final preferences = user?['preferences'];
          if (preferences is Map) {
            _notificationsEnabled.value =
                preferences['notifications_enabled'] as bool? ?? true;
            _keyboardSafeMode.value =
                preferences['keyboard_safe_mode'] as bool? ?? true;
            _locationTracking.value =
                preferences['location_tracking'] as bool? ?? false;
            _darkMode.value = preferences['dark_mode'] as bool? ?? true;
            _language = preferences['language']?.toString() == 'id'
                ? 'id'
                : 'en';
            AppLanguage.setLanguage(_language);
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat profil: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _updatePreference(
    String key,
    ValueNotifier<bool> notifier,
    bool value,
  ) async {
    final previous = notifier.value;
    notifier.value = value;
    final result = await ApiService.updatePreferences({key: value});
    if (!mounted) return;
    if (result['success'] == true) {
      final preferences = Map<String, dynamic>.from(
        _user?['preferences'] as Map? ?? {},
      )..[key] = value;
      setState(() {
        _user = {...?_user, 'preferences': preferences};
      });
      return;
    }

    notifier.value = previous;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result['message'] ?? 'Gagal menyimpan preferensi.'),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  Future<void> _updateLanguage(String languageCode) async {
    final previous = _language;
    setState(() => _language = languageCode);
    final result = await ApiService.updatePreferences({
      'language': languageCode,
    });
    if (!mounted) return;
    if (result['success'] == true) {
      final preferences = Map<String, dynamic>.from(
        _user?['preferences'] as Map? ?? {},
      )..['language'] = languageCode;
      setState(() {
        _language = languageCode;
        _user = {...?_user, 'preferences': preferences};
      });
      AppLanguage.setLanguage(languageCode);
      return;
    }

    setState(() => _language = previous);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['message'] ?? 'Unable to save language preference.',
        ),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _user?['name']?.toString() ?? '');
    final email = TextEditingController(
      text: _user?['email']?.toString() ?? '',
    );
    final position = TextEditingController(
      text: _user?['position']?.toString() ?? '',
    );
    final phone = TextEditingController(
      text: _user?['phone']?.toString() ?? '',
    );
    final bio = TextEditingController(text: _user?['bio']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('Edit profil', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _profileField(name, 'Nama', required: true),
                  _profileField(email, 'Email', required: true),
                  _profileField(position, 'Posisi'),
                  _profileField(phone, 'Telepon'),
                  _profileField(bio, 'Bio', maxLines: 3),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (shouldSave == true) {
      final result = await ApiService.updateProfile(
        name: name.text.trim(),
        email: email.text.trim(),
        position: position.text.trim(),
        phone: phone.text.trim(),
        bio: bio.text.trim(),
      );
      if (!mounted) return;
      if (result['success'] == true) {
        setState(() => _user = Map<String, dynamic>.from(result['data']));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Gagal memperbarui profil.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }

    name.dispose();
    email.dispose();
    position.dispose();
    phone.dispose();
    bio.dispose();
  }

  Widget _profileField(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.grey),
        ),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                  ? '$label wajib diisi.'
                  : null
            : null,
      ),
    );
  }

  void _handleLogout() async {
    await ApiService.logout();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _notificationsEnabled.dispose();
    _keyboardSafeMode.dispose();
    _locationTracking.dispose();
    _darkMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F10),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : RefreshIndicator(
                onRefresh: _fetchProfile,
                color: Colors.white,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const UserGreetingHeader(),
                      const SizedBox(height: 20),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: KruHubVisuals.cardDecoration(),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                UserAvatar(
                                  name: _user?['name']?.toString(),
                                  radius: 32,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _user?['name'] ?? '-',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _user?['role'] ?? 'Member',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: _editProfile,
                                  tooltip: 'Edit profil',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // KARTU ACTIVE PROJECT ID (OTOMATIS MENDENGARKAN DROPDOWN HOME)
                            ValueListenableBuilder<String?>(
                              valueListenable:
                                  ProjectState.activeProjectIdNotifier,
                              builder: (context, activeId, child) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C2C2E),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Active Project ID',
                                            style: TextStyle(
                                              color: Colors.grey,
                                              fontSize: 11,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            activeId ?? 'No Project Selected',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (activeId != null)
                                        InkWell(
                                          onTap: () {
                                            Clipboard.setData(
                                              ClipboardData(text: activeId),
                                            );
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Project ID berhasil disalin!',
                                                ),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1C1C1E),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              children: const [
                                                Icon(
                                                  Icons.copy,
                                                  color: Colors.white,
                                                  size: 14,
                                                ),
                                                SizedBox(width: 6),
                                                Text(
                                                  'Copy',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      const SizedBox(height: 12),
                      if ((_user?['role'] ?? '').toString().toLowerCase() ==
                          'admin')
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const AdminShellScreen(),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.dashboard_customize_rounded,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'Admin Dashboard',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E88E5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      if ((_user?['role'] ?? '').toString().toLowerCase() ==
                          'admin')
                        const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const FeatureCenterScreen(),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.smart_toy_outlined,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Smart Tools',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2C2C2E),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      Text(
                        _text('Settings', 'Pengaturan'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: KruHubVisuals.cardDecoration(),
                        child: Column(
                          children: [
                            _buildSettingSwitch(
                              _text('Task notifications', 'Notifikasi tugas'),
                              Icons.notifications_active_outlined,
                              _notificationsEnabled,
                              onChanged: (value) => _updatePreference(
                                'notifications_enabled',
                                _notificationsEnabled,
                                value,
                              ),
                            ),
                            const Divider(color: Color(0xFF2C2C2E), height: 1),
                            _buildSettingSwitch(
                              _text('Keyboard safe mode', 'Mode keyboard aman'),
                              Icons.keyboard_alt_outlined,
                              _keyboardSafeMode,
                              onChanged: (value) => _updatePreference(
                                'keyboard_safe_mode',
                                _keyboardSafeMode,
                                value,
                              ),
                            ),
                            const Divider(color: Color(0xFF2C2C2E), height: 1),
                            _buildSettingSwitch(
                              _text(
                                'Share location checkpoints',
                                'Bagikan checkpoint lokasi',
                              ),
                              Icons.location_on_outlined,
                              _locationTracking,
                              onChanged: (value) => _updatePreference(
                                'location_tracking',
                                _locationTracking,
                                value,
                              ),
                            ),
                            const Divider(color: Color(0xFF2C2C2E), height: 1),
                            _buildSettingSwitch(
                              _text('Dark theme', 'Tema gelap'),
                              Icons.dark_mode_outlined,
                              _darkMode,
                              onChanged: (value) => _updatePreference(
                                'dark_mode',
                                _darkMode,
                                value,
                              ),
                            ),
                            const Divider(color: Color(0xFF2C2C2E), height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.language,
                                    color: Colors.white70,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _text('Language', 'Bahasa'),
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  DropdownButton<String>(
                                    value: _language,
                                    dropdownColor: const Color(0xFF1C1C1E),
                                    style: const TextStyle(color: Colors.white),
                                    underline: const SizedBox.shrink(),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'en',
                                        child: Text('English'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'id',
                                        child: Text('Bahasa Indonesia'),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        _updateLanguage(value);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      Text(
                        _text('Account Details', 'Detail akun'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: KruHubVisuals.cardDecoration(),
                        child: Column(
                          children: [
                            _buildAccountRow(
                              Icons.person_outline,
                              'Full Name',
                              _user?['name'] ?? '-',
                            ),
                            const SizedBox(height: 16),
                            _buildAccountRow(
                              Icons.verified_user_outlined,
                              'Role',
                              _user?['role'] ?? 'Member',
                            ),
                            const SizedBox(height: 16),
                            _buildAccountRow(
                              Icons.movie_creation_outlined,
                              'Position',
                              _user?['position'] ?? '-',
                            ),
                            const SizedBox(height: 16),
                            _buildAccountRow(
                              Icons.email_outlined,
                              'Email',
                              _user?['email'] ?? '-',
                            ),
                            const SizedBox(height: 16),
                            _buildAccountRow(
                              Icons.phone_outlined,
                              'Phone',
                              _user?['phone'] ?? '-',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _handleLogout,
                          icon: const Icon(Icons.logout, color: Colors.white),
                          label: Text(
                            _text('Log out', 'Keluar'),
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent.withValues(
                              alpha: 0.8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSettingSwitch(
    String label,
    IconData icon,
    ValueNotifier<bool> notifier, {
    required ValueChanged<bool> onChanged,
  }) {
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, value, child) {
        return SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 2,
          ),
          value: value,
          onChanged: onChanged,
          title: Row(
            children: [
              Icon(icon, color: Colors.white70, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ],
          ),
          activeThumbColor: Colors.blueAccent,
        );
      },
    );
  }

  Widget _buildAccountRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF2C2C2E),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.grey, size: 20),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
