import 'package:flutter/material.dart';

import '../services/api_service.dart';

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
        backgroundColor: const Color(0xFF1C1C1E),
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
            child: const Text('Batal'),
          ),
          ElevatedButton(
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
          labelStyle: const TextStyle(color: Colors.grey),
        ),
      ),
    );
  }

  Future<void> _archiveProject(Map<String, dynamic> project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text(
          'Arsipkan project?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Project "${project['name']}" tidak lagi ditampilkan kepada anggota.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Arsipkan'),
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
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator(color: Colors.white))
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _loadProjects,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          )
        : RefreshIndicator(
            onRefresh: _loadProjects,
            color: Colors.white,
            child: _projects.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 180),
                      Center(
                        child: Text(
                          'Belum ada project.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _projects.length,
                    itemBuilder: (context, index) {
                      final project = Map<String, dynamic>.from(
                        _projects[index],
                      );
                      final owner = project['owner'] is Map
                          ? project['owner']['name']?.toString()
                          : null;
                      return Card(
                        color: const Color(0xFF1C1C1E),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          title: Text(
                            project['name']?.toString() ?? 'Project',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${project['project_status'] ?? 'No status'} · ${project['members_count'] ?? 0} anggota · ${owner ?? 'Owner tidak diketahui'}',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          trailing: PopupMenuButton<String>(
                            iconColor: Colors.white70,
                            color: const Color(0xFF2C2C2E),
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
                                child: Text('Arsipkan'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          );
  }
}
