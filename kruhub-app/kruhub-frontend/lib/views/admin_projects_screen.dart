import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/admin_ui.dart';

class AdminProjectsScreen extends StatefulWidget {
  const AdminProjectsScreen({super.key});

  @override
  State<AdminProjectsScreen> createState() => _AdminProjectsScreenState();
}

class _AdminProjectsScreenState extends State<AdminProjectsScreen> {
  List<dynamic> _projects = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final projects = await ApiService.getAdminProjects();
      if (mounted) setState(() => _projects = projects);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _editProject(Map<String, dynamic> project) async {
    final name = TextEditingController(text: project['name']?.toString() ?? '');
    final status = TextEditingController(
      text: project['project_status']?.toString() ?? '',
    );
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AdminPalette.surface,
        title: const Text(
          'Edit project',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [_field(name, 'Nama project'), _field(status, 'Status')],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Batal',
              style: TextStyle(color: AdminPalette.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AdminPalette.accent,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(context, {
              'name': name.text.trim(),
              'project_status': status.text.trim(),
            }),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    name.dispose();
    status.dispose();
    if (result == null) return;

    final id = int.tryParse(project['id']?.toString() ?? '');
    if (id == null) return;
    final response = await ApiService.updateAdminProject(id, result);
    if (!mounted) return;
    if (response['success'] == true) {
      await _loadProjects();
    } else {
      _showError(
        response['message']?.toString() ?? 'Gagal memperbarui project.',
      );
    }
  }

  Widget _field(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: AdminPalette.muted),
          filled: true,
          fillColor: AdminPalette.elevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Future<void> _archiveProject(Map<String, dynamic> project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AdminPalette.surface,
        title: const Text(
          'Arsipkan project?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Project "${project['name']}" tidak lagi ditampilkan kepada anggota.',
          style: const TextStyle(color: AdminPalette.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AdminPalette.muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Arsipkan',
              style: TextStyle(color: AdminPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final id = int.tryParse(project['id']?.toString() ?? '');
    if (id == null) return;
    final result = await ApiService.deleteAdminProject(id);
    if (!mounted) return;
    if (result['success'] == true) {
      await _loadProjects();
    } else {
      _showError(
        result['message']?.toString() ?? 'Gagal mengarsipkan project.',
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AdminPalette.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadProjects,
      color: AdminPalette.accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          AdminPageHeader(
            title: 'Project',
            subtitle: '${_projects.length} project terdaftar',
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
                    'Data project gagal dimuat.',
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
                    onPressed: _loadProjects,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else if (_projects.isEmpty)
            const AdminSurface(
              child: Center(
                child: Text(
                  'Belum ada project.',
                  style: TextStyle(color: AdminPalette.muted),
                ),
              ),
            )
          else
            ..._projects.map((rawProject) {
              final project = Map<String, dynamic>.from(rawProject as Map);
              final owner = project['owner'] is Map
                  ? project['owner']['name']?.toString()
                  : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AdminSurface(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              project['name']?.toString() ?? 'Project',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AdminPalette.accent,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Aksi project',
                            iconColor: AdminPalette.muted,
                            color: AdminPalette.elevated,
                            onSelected: (action) {
                              if (action == 'edit') _editProject(project);
                              if (action == 'archive') _archiveProject(project);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit project'),
                              ),
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(
                                  'Arsipkan',
                                  style: TextStyle(color: AdminPalette.danger),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AdminStatusBadge(
                            status:
                                project['project_status']?.toString() ??
                                'Tanpa status',
                          ),
                          _projectInfo(
                            Icons.people_outline_rounded,
                            '${project['members_count'] ?? 0} anggota',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 16,
                            color: AdminPalette.muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              owner ?? 'Owner tidak diketahui',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AdminPalette.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _projectInfo(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AdminPalette.muted),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: AdminPalette.muted)),
      ],
    );
  }
}
