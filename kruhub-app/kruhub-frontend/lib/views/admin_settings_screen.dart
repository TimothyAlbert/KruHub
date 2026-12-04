import 'package:flutter/material.dart';

import '../services/api_service.dart';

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
    final result = await ApiService.updateAdminSettings({
      'allow_registrations': _allowRegistrations,
      'require_join_approval': _requireJoinApproval,
    });
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan berhasil disimpan.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Gagal menyimpan pengaturan.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadSettings,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Pengaturan platform',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                value: _allowRegistrations,
                onChanged: _isSaving
                    ? null
                    : (value) => setState(() => _allowRegistrations = value),
                activeThumbColor: Colors.white,
                title: const Text(
                  'Pendaftaran akun',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Izinkan pengguna baru membuat akun.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              const Divider(color: Color(0xFF2C2C2E), height: 1),
              SwitchListTile.adaptive(
                value: _requireJoinApproval,
                onChanged: _isSaving
                    ? null
                    : (value) => setState(() => _requireJoinApproval = value),
                activeThumbColor: Colors.white,
                title: const Text(
                  'Persetujuan permintaan project',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Owner atau project leader meninjau permintaan anggota.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveSettings,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan pengaturan'),
        ),
      ],
    );
  }
}
