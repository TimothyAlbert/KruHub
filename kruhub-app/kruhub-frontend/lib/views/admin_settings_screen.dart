import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/admin_ui.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  bool _allowRegistrations = true;
  bool _requireJoinApproval = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final settings = await ApiService.getAdminSettings();
      if (mounted) {
        setState(() {
          _allowRegistrations = settings['allow_registrations'] == true;
          _requireJoinApproval = settings['require_join_approval'] == true;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    try {
      final result = await ApiService.updateAdminSettings({
        'allow_registrations': _allowRegistrations,
        'require_join_approval': _requireJoinApproval,
      });
      if (!mounted) return;
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan berhasil disimpan.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Gagal menyimpan pengaturan.'),
            backgroundColor: AdminPalette.danger,
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengaturan: $error'),
          backgroundColor: AdminPalette.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadSettings,
      color: AdminPalette.accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          const AdminPageHeader(
            title: 'Pengaturan',
            subtitle: 'Atur kebijakan akses dan aktivitas platform.',
          ),
          if (_isLoading)
            const AdminSurface(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(
                    color: AdminPalette.accent,
                  ),
                ),
              ),
            )
          else if (_error != null)
            AdminSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pengaturan gagal dimuat.',
                    style: TextStyle(
                      color: AdminPalette.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style: const TextStyle(color: AdminPalette.muted),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _loadSettings,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else ...[
            const AdminSectionHeader(
              title: 'Akses platform',
              subtitle: 'Perubahan berlaku untuk seluruh pengguna.',
            ),
            AdminSurface(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    value: _allowRegistrations,
                    onChanged: _isSaving
                        ? null
                        : (value) =>
                              setState(() => _allowRegistrations = value),
                    activeThumbColor: AdminPalette.accent,
                    activeTrackColor: AdminPalette.warning,
                    secondary: const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: AdminPalette.muted,
                    ),
                    title: const Text(
                      'Pendaftaran akun',
                      style: TextStyle(
                        color: AdminPalette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Izinkan pengguna baru membuat akun.',
                      style: TextStyle(color: AdminPalette.muted),
                    ),
                  ),
                  const Divider(color: AdminPalette.border, height: 1),
                  SwitchListTile.adaptive(
                    value: _requireJoinApproval,
                    onChanged: _isSaving
                        ? null
                        : (value) =>
                              setState(() => _requireJoinApproval = value),
                    activeThumbColor: AdminPalette.accent,
                    activeTrackColor: AdminPalette.warning,
                    secondary: const Icon(
                      Icons.verified_user_outlined,
                      color: AdminPalette.muted,
                    ),
                    title: const Text(
                      'Persetujuan permintaan project',
                      style: TextStyle(
                        color: AdminPalette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Owner atau project leader meninjau permintaan anggota.',
                      style: TextStyle(color: AdminPalette.muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _saveSettings,
                style: FilledButton.styleFrom(
                  backgroundColor: AdminPalette.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isSaving ? 'Menyimpan...' : 'Simpan pengaturan'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
