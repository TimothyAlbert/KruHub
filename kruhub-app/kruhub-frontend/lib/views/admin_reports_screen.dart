import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/admin_ui.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  Map<String, dynamic>? _report;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final report = await ApiService.getAdminDashboardSummary();
      if (mounted) setState(() => _report = report);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = Map<String, dynamic>.from(_report?['stats'] ?? {});
    final projects = List<dynamic>.from(_report?['projects'] ?? []);
    final tasks = List<dynamic>.from(_report?['recent_tasks'] ?? []);
    final assets = List<dynamic>.from(_report?['recent_assets'] ?? []);
    return RefreshIndicator(
      onRefresh: _loadReport,
      color: AdminPalette.accent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900 ? 3 : 2;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const AdminPageHeader(
                title: 'Laporan',
                subtitle: 'Ringkasan aktivitas dan kondisi platform.',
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
                        'Laporan gagal dimuat.',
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
                        onPressed: _loadReport,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                )
              else ...[
                const AdminSectionHeader(
                  title: 'Ringkasan operasional',
                  subtitle: 'Data terkini dari seluruh project',
                ),
                GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: columns == 2 ? 1.65 : 2.2,
                  children: [
                    _stat(
                      'Project',
                      stats['total_projects'],
                      Icons.folder_open_rounded,
                    ),
                    _stat(
                      'Project aktif',
                      stats['active_projects'],
                      Icons.play_circle_outline_rounded,
                      accent: AdminPalette.success,
                    ),
                    _stat(
                      'Anggota',
                      stats['total_members'],
                      Icons.groups_rounded,
                    ),
                    _stat(
                      'Task',
                      stats['total_tasks'],
                      Icons.task_alt_rounded,
                    ),
                    _stat(
                      'Task menunggu',
                      stats['pending_tasks'],
                      Icons.pending_actions_rounded,
                      accent: AdminPalette.warning,
                    ),
                    _stat(
                      'Asset',
                      stats['total_assets'],
                      Icons.inventory_2_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _activitySection(
                  title: 'Project terbaru',
                  items: projects,
                  emptyMessage: 'Belum ada project.',
                  icon: Icons.folder_open_rounded,
                  titleOf: (item) => (item['name'] ?? 'Project').toString(),
                  detailOf: (item) =>
                      '${item['members_count'] ?? 0} anggota',
                  statusOf: (item) =>
                      (item['project_status'] ?? 'Tanpa status').toString(),
                ),
                const SizedBox(height: 18),
                _activitySection(
                  title: 'Task terbaru',
                  items: tasks,
                  emptyMessage: 'Belum ada task.',
                  icon: Icons.task_alt_rounded,
                  titleOf: (item) => (item['title'] ?? 'Task').toString(),
                  detailOf: (item) =>
                      (item['team']?['name'] ?? 'Project').toString(),
                  statusOf: (item) => (item['status'] ?? '-').toString(),
                ),
                const SizedBox(height: 18),
                _activitySection(
                  title: 'Asset terbaru',
                  items: assets,
                  emptyMessage: 'Belum ada asset.',
                  icon: Icons.inventory_2_outlined,
                  titleOf: (item) => (item['name'] ?? 'Asset').toString(),
                  detailOf: (item) =>
                      '${item['team']?['name'] ?? 'Project'} · ${item['category'] ?? 'Tanpa kategori'}',
                  statusOf: (item) => (item['status'] ?? '-').toString(),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _stat(
    String label,
    dynamic value,
    IconData icon, {
    Color accent = AdminPalette.accent,
  }) {
    return AdminMetricCard(
      label: label,
      value: value?.toString() ?? '0',
      icon: icon,
      accent: accent,
    );
  }

  Widget _activitySection({
    required String title,
    required List<dynamic> items,
    required String emptyMessage,
    required IconData icon,
    required String Function(dynamic) titleOf,
    required String Function(dynamic) detailOf,
    required String Function(dynamic) statusOf,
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
                      detailOf(items[index]),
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
}
