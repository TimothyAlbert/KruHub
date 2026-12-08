import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/admin_ui.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoadingUsers = true;
  List<dynamic> _allUsers = [];
  Map<String, dynamic> _summary = {};
  List<dynamic> _recentProjects = [];
  List<dynamic> _recentTasks = [];
  List<dynamic> _recentAssets = [];

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    if (mounted) setState(() => _isLoadingUsers = true);
    try {
      final users = await ApiService.getAllUsers();
      final summary = await ApiService.getAdminDashboardSummary();
      if (mounted) {
        setState(() {
          _allUsers = users;
          _summary = summary;
          _recentProjects = summary['projects'] is List
              ? summary['projects'] as List<dynamic>
              : [];
          _recentTasks = summary['recent_tasks'] is List
              ? summary['recent_tasks'] as List<dynamic>
              : [];
          _recentAssets = summary['recent_assets'] is List
              ? summary['recent_assets'] as List<dynamic>
              : [];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat data admin: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingUsers = false);
    }
  }

  Future<void> _openUserDialog({Map<String, dynamic>? user}) async {
    final isEdit = user != null;
    final nameCtrl = TextEditingController(text: user?['name'] ?? '');
    final emailCtrl = TextEditingController(text: user?['email'] ?? '');
    final passwordCtrl = TextEditingController();
    final positionCtrl = TextEditingController(text: user?['position'] ?? '');
    final phoneCtrl = TextEditingController(text: user?['phone'] ?? '');
    final bioCtrl = TextEditingController(text: user?['bio'] ?? '');
    String role = (user?['role'] ?? 'user').toString();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1C1C1E),
              title: Text(
                isEdit ? 'Edit User' : 'Tambah User Baru',
                style: const TextStyle(color: Colors.white),
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Nama',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: emailCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: passwordCtrl,
                        obscureText: true,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: isEdit
                              ? 'Password Baru (opsional)'
                              : 'Password',
                          labelStyle: const TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: ['admin', 'user'].contains(role)
                            ? role
                            : 'user',
                        dropdownColor: const Color(0xFF1C1C1E),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'user', child: Text('User')),
                          DropdownMenuItem(
                            value: 'admin',
                            child: Text('Admin'),
                          ),
                        ],
                        onChanged: (value) =>
                            setDialogState(() => role = value ?? 'user'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: positionCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Position',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: phoneCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Phone',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: bioCtrl,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Bio',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    isEdit ? 'Simpan' : 'Buat akun',
                    style: const TextStyle(color: Colors.black),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) return;

    final payload = {
      'name': nameCtrl.text.trim(),
      'email': emailCtrl.text.trim(),
      'password': passwordCtrl.text.trim(),
      'role': role,
      'position': positionCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'bio': bioCtrl.text.trim(),
    };

    final name = (payload['name'] ?? '').toString();
    final email = (payload['email'] ?? '').toString();
    final password = (payload['password'] ?? '').toString();

    if (name.isEmpty || email.isEmpty || (!isEdit && password.isEmpty)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nama, email, dan password wajib diisi.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (isEdit) {
      final selectedUser = user;

      final response = await ApiService.updateUser(
        userId: (selectedUser['id'] as num).toInt(),
        name: name,
        email: email,
        password: password.isEmpty ? null : password,
        role: payload['role']?.toString(),
        position: payload['position']?.toString(),
        phone: payload['phone']?.toString(),
        bio: payload['bio']?.toString(),
      );
      if (mounted) {
        if (response['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('User berhasil diperbarui.'),
              backgroundColor: Colors.green,
            ),
          );
          _loadAdminData();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message'] ?? 'Gagal memperbarui user'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      return;
    }

    final response = await ApiService.createUser(
      name: name,
      email: email,
      password: password,
      role: payload['role']?.toString() ?? 'user',
      position: payload['position']?.toString(),
      phone: payload['phone']?.toString(),
      bio: payload['bio']?.toString(),
    );

    if (mounted) {
      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Akun user/admin baru berhasil dibuat.'),
            backgroundColor: Colors.green,
          ),
        );
        _loadAdminData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Gagal membuat user'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('Hapus User', style: TextStyle(color: Colors.white)),
        content: Text(
          'Yakin ingin menghapus ${user['name']} dari sistem?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final response = await ApiService.deleteUser((user['id'] as num).toInt());
    if (mounted) {
      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'User berhasil dihapus'),
            backgroundColor: Colors.green,
          ),
        );
        _loadAdminData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Gagal menghapus user'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _viewUserProjects(Map<String, dynamic> user) async {
    try {
      final projects = await ApiService.getAdminUserProjects(
        (user['id'] as num).toInt(),
      );
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1C1C1E),
          title: Text(
            'Project ${user["name"] ?? "user"}',
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 420,
            child: projects.isEmpty
                ? const Text(
                    'User ini belum memiliki atau mengikuti project.',
                    style: TextStyle(color: Colors.grey),
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: projects.length,
                      separatorBuilder: (_, _) =>
                          const Divider(color: Color(0xFF2C2C2E)),
                      itemBuilder: (context, index) {
                        final project = Map<String, dynamic>.from(
                          projects[index] as Map,
                        );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            (project['name'] ?? '-').toString(),
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            '${project['role'] ?? 'member'} • ${project['project_status'] ?? 'Tanpa status'}',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat project user: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _changeUserPassword(Map<String, dynamic> user) async {
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final password = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: Text(
          'Ubah password ${user["name"] ?? "user"}',
          style: const TextStyle(color: Colors.white),
        ),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: passwordController,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Password baru',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  validator: (value) => (value ?? '').trim().length < 6
                      ? 'Password minimal 6 karakter.'
                      : null,
                ),
                TextFormField(
                  controller: confirmationController,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Konfirmasi password',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  validator: (value) => value != passwordController.text
                      ? 'Konfirmasi password tidak cocok.'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(context, passwordController.text.trim());
              }
            },
            child: const Text('Simpan password'),
          ),
        ],
      ),
    );

    passwordController.dispose();
    confirmationController.dispose();
    if (password == null) return;

    final response = await ApiService.updateUser(
      userId: (user['id'] as num).toInt(),
      password: password,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          response['success'] == true
              ? 'Password user berhasil diubah.'
              : response['message'] ?? 'Gagal mengubah password user.',
        ),
        backgroundColor: response['success'] == true
            ? Colors.green
            : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statsData = _summary['stats'] is Map
        ? _summary['stats'] as Map
        : const <String, dynamic>{};
    final stats = [
      StatCard(
        label: 'Total project',
        value: '${statsData['total_projects'] ?? 0}',
        color: Colors.white,
        icon: Icons.folder_open_rounded,
      ),
      StatCard(
        label: 'Project aktif',
        value: '${statsData['active_projects'] ?? 0}',
        color: AdminPalette.success,
        icon: Icons.play_circle_outline_rounded,
      ),
      StatCard(
        label: 'Anggota',
        value: '${statsData['total_members'] ?? _allUsers.length}',
        color: AdminPalette.warning,
        icon: Icons.groups_rounded,
      ),
      StatCard(
        label: 'Task tertunda',
        value: '${statsData['pending_tasks'] ?? 0}',
        color: AdminPalette.warning,
        icon: Icons.pending_actions_rounded,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _loadAdminData,
      color: AdminPalette.accent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1000 ? 4 : 2;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const AdminPageHeader(
                title: 'Kelola pengguna',
                subtitle: 'Ringkasan aktivitas dan akun seluruh platform.',
              ),
              const AdminSectionHeader(
                title: 'Ringkasan',
                subtitle: 'Statistik terbaru platform',
              ),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: columns,
                childAspectRatio: columns == 2 ? 1.65 : 2.4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                physics: const NeverScrollableScrollPhysics(),
                children: stats
                    .map((item) => StatCardView(item: item))
                    .toList(),
              ),
              const SizedBox(height: 24),
              AdminSectionHeader(
                title: 'Akun pengguna',
                subtitle: '${_allUsers.length} akun terdaftar',
                trailing: FilledButton.icon(
                  onPressed: () => _openUserDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AdminPalette.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Tambah'),
                ),
              ),
              if (_isLoadingUsers)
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
              else if (_allUsers.isEmpty)
                const AdminSurface(
                  child: Center(
                    child: Text(
                      'Belum ada akun pengguna.',
                      style: TextStyle(color: AdminPalette.muted),
                    ),
                  ),
                )
              else
                AdminSurface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < _allUsers.length;
                        index++
                      ) ...[
                        _buildUserRow(_allUsers[index]),
                        if (index < _allUsers.length - 1)
                          const Divider(color: AdminPalette.border, height: 1),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              _buildActivitySection(
                title: 'Project terbaru',
                items: _recentProjects,
                emptyMessage: 'Belum ada project.',
                titleOf: (item) => (item['name'] ?? 'Project').toString(),
                subtitleOf: (item) => '${item['members_count'] ?? 0} anggota',
                statusOf: (item) =>
                    (item['project_status'] ?? 'Planning').toString(),
                icon: Icons.folder_open_rounded,
              ),
              const SizedBox(height: 20),
              _buildActivitySection(
                title: 'Task terbaru',
                items: _recentTasks,
                emptyMessage: 'Belum ada task.',
                titleOf: (item) => (item['title'] ?? 'Task').toString(),
                subtitleOf: (item) =>
                    (item['team']?['name'] ?? 'Project').toString(),
                statusOf: (item) => (item['status'] ?? '-').toString(),
                icon: Icons.task_alt_rounded,
              ),
              const SizedBox(height: 20),
              _buildActivitySection(
                title: 'Asset terbaru',
                items: _recentAssets,
                emptyMessage: 'Belum ada asset.',
                titleOf: (item) => (item['name'] ?? 'Asset').toString(),
                subtitleOf: (item) =>
                    (item['category'] ?? 'Tanpa kategori').toString(),
                statusOf: (item) => (item['status'] ?? '-').toString(),
                icon: Icons.inventory_2_outlined,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUserRow(dynamic rawUser) {
    final user = Map<String, dynamic>.from(rawUser as Map);
    final name = (user['name'] ?? '-').toString();
    final role = (user['role'] ?? 'member').toString();
    final initial = name.trim().isEmpty ? 'U' : name.trim()[0].toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: AdminPalette.elevated,
            child: Text(
              initial,
              style: const TextStyle(
                color: AdminPalette.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AdminPalette.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (user['email'] ?? '-').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AdminPalette.muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _roleColor(role).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _roleLabel(role),
                    style: const TextStyle(
                      color: AdminPalette.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Aksi akun',
            color: AdminPalette.elevated,
            onSelected: (value) {
              switch (value) {
                case 'projects':
                  _viewUserProjects(user);
                  break;
                case 'password':
                  _changeUserPassword(user);
                  break;
                case 'edit':
                  _openUserDialog(user: user);
                  break;
                case 'delete':
                  _deleteUser(user);
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'projects', child: Text('Lihat project')),
              PopupMenuItem(value: 'password', child: Text('Ubah password')),
              PopupMenuItem(value: 'edit', child: Text('Edit akun')),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Hapus akun',
                  style: TextStyle(color: AdminPalette.danger),
                ),
              ),
            ],
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AdminPalette.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitySection({
    required String title,
    required List<dynamic> items,
    required String emptyMessage,
    required String Function(dynamic) titleOf,
    required String Function(dynamic) subtitleOf,
    required String Function(dynamic) statusOf,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(title: title, subtitle: '${items.length} item'),
        if (items.isEmpty)
          AdminSurface(
            child: Text(
              emptyMessage,
              style: const TextStyle(color: AdminPalette.muted),
            ),
          )
        else
          AdminSurface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AdminPalette.elevated,
                      child: Icon(icon, size: 19, color: AdminPalette.muted),
                    ),
                    title: Text(
                      titleOf(items[index]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AdminPalette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      subtitleOf(items[index]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AdminPalette.muted),
                    ),
                    trailing: AdminStatusBadge(status: statusOf(items[index])),
                  ),
                  if (index < items.length - 1)
                    const Divider(color: AdminPalette.border, height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return AdminPalette.accent;
      case 'project_lead':
      case 'owner':
        return AdminPalette.warning;
      case 'division_lead':
        return AdminPalette.success;
      default:
        return AdminPalette.muted;
    }
  }

  String _roleLabel(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return 'Admin';
      case 'owner':
        return 'Owner';
      case 'project_lead':
        return 'Project Lead';
      case 'division_lead':
        return 'Division Lead';
      case 'user':
        return 'User';
      case 'member':
        return 'Member';
      default:
        return role.replaceAll('_', ' ');
    }
  }
}

class StatCard {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
}

class StatCardView extends StatelessWidget {
  final StatCard item;

  const StatCardView({required this.item, super.key});

  @override
  Widget build(BuildContext context) {
    return AdminMetricCard(
      label: item.label,
      value: item.value,
      icon: item.icon,
      accent: item.color,
    );
  }
}
