import 'package:flutter/material.dart';

import '../services/api_service.dart';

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
              onPressed: _loadReport,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    final stats = Map<String, dynamic>.from(_report?['stats'] ?? {});
    final projects = List<dynamic>.from(_report?['projects'] ?? []);
    final tasks = List<dynamic>.from(_report?['recent_tasks'] ?? []);
    final assets = List<dynamic>.from(_report?['recent_assets'] ?? []);
    return RefreshIndicator(
      onRefresh: _loadReport,
      color: Colors.white,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Ringkasan Operasional',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.65,
            children: [
              _stat('Project', stats['total_projects']),
              _stat('Project aktif', stats['active_projects']),
              _stat('Anggota', stats['total_members']),
              _stat('Task', stats['total_tasks']),
              _stat('Task menunggu', stats['pending_tasks']),
              _stat('Asset', stats['total_assets']),
            ],
          ),
          _section(
            'Project terbaru',
            projects,
            (item) =>
                '${item['name'] ?? 'Project'} · ${item['project_status'] ?? 'No status'} · ${item['members_count'] ?? 0} anggota',
          ),
          _section(
            'Task terbaru',
            tasks,
            (item) =>
                '${item['title'] ?? 'Task'} · ${item['team']?['name'] ?? 'Project'} · ${item['status'] ?? ''}',
          ),
          _section(
            'Asset terbaru',
            assets,
            (item) =>
                '${item['name'] ?? 'Asset'} · ${item['team']?['name'] ?? 'Project'} · ${item['status'] ?? ''}',
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, dynamic value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value?.toString() ?? '0',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _section(
    String title,
    List<dynamic> items,
    String Function(dynamic) label,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text('Belum ada data.', style: TextStyle(color: Colors.grey))
          else
            ...items.map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  label(item),
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
