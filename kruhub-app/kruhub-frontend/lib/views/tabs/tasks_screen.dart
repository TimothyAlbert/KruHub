import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../services/project_state.dart';
import '../../widgets/user_greeting_header.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<dynamic> _tasks = [];
  bool _isLoading = true;
  bool _canCreateTask = false;
  bool _canApproveTasks = false;
  bool _canApproveAllDivisions = false;
  String? _currentUserDivision;
  String _defaultDivision = 'General';
  String? _selectedDivision;
  String? _selectedStatus;
  String? _selectedApprovalStatus;
  String _searchQuery = '';

  List<String> _divisionOptions = ['General'];
  final List<String> _statusOptions = const [
    'In Progress',
    'Review',
    'Blocked',
    'Completed',
  ];
  final List<String> _approvalOptions = const [
    'Pending',
    'Approved',
    'Rejected',
  ];

  @override
  void initState() {
    super.initState();
    ProjectState.activeProjectIdNotifier.addListener(_onProjectChanged);
    _fetchTasks();
  }

  @override
  void dispose() {
    ProjectState.activeProjectIdNotifier.removeListener(_onProjectChanged);
    super.dispose();
  }

  void _onProjectChanged() {
    _selectedDivision = null;
    _selectedStatus = null;
    _selectedApprovalStatus = null;
    _searchQuery = '';
    _fetchTasks();
  }

  Future<void> _fetchTasks() async {
    if (ApiService.activeProjectId == null) {
      if (mounted) {
        setState(() {
          _tasks = [];
          _isLoading = false;
          _canCreateTask = false;
          _canApproveTasks = false;
          _canApproveAllDivisions = false;
          _currentUserDivision = null;
          _divisionOptions = ['General'];
          _defaultDivision = 'General';
        });
      }
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      final tasks = await ApiService.getTasks(
        division: _selectedDivision,
        status: _selectedStatus,
        approvalStatus: _selectedApprovalStatus,
        search: _searchQuery,
      );
      final project = await ApiService.getTeamDetails();
      final members = await ApiService.getTeamMembers();
      final selfMember = <dynamic>[];

      for (final member in members) {
        final memberId = member['id'] ?? member['user_id'];
        if (memberId != null &&
            memberId.toString() == ApiService.currentUserId.toString()) {
          selfMember.add(member);
        }
      }

      final member = selfMember.isNotEmpty ? selfMember.first : null;
      final divisions = <String>{'General'};
      final projectDivisions = project['divisions'];
      if (projectDivisions is List) {
        for (final division in projectDivisions) {
          final name = (division['name'] ?? '').toString().trim();
          if (name.isNotEmpty) divisions.add(name);
        }
      }
      for (final task in tasks) {
        final division = (task['division'] ?? '').toString().trim();
        if (division.isNotEmpty) divisions.add(division);
      }
      final role = (member?['role'] ?? member?['pivot']?['role'] ?? 'member')
          .toString()
          .toLowerCase();
      final divisionRole =
          (member?['division_role'] ?? member?['pivot']?['division_role'] ?? '')
              .toString()
              .toLowerCase();
      final canManage =
          member?['can_manage_members'] == true ||
          member?['can_manage_this_member'] == true;
      final canManageAllDivisions =
          role == 'owner' ||
          role == 'project_lead' ||
          member?['can_manage_members'] == true;

      if (mounted) {
        setState(() {
          _tasks = tasks;
          _divisionOptions = divisions.toList()..sort();
          _defaultDivision = (member?['division'] ?? 'General').toString();
          _currentUserDivision = member?['division']?.toString();
          _canCreateTask =
              role == 'owner' ||
              role == 'project_lead' ||
              divisionRole == 'division_lead' ||
              canManage;
          _canApproveTasks =
              canManageAllDivisions || divisionRole == 'division_lead';
          _canApproveAllDivisions = canManageAllDivisions;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat tugas: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  bool _canApproveTask(Map<String, dynamic> task) {
    if (!_canApproveTasks) return false;
    if (_canApproveAllDivisions) return true;
    return (task['division'] ?? 'General').toString() == _currentUserDivision;
  }

  Future<void> _updateTaskStatus(
    Map<String, dynamic> task,
    String status,
  ) async {
    final taskId = int.tryParse(task['id']?.toString() ?? '');
    if (taskId == null) return;
    final result = await ApiService.updateTaskStatus(taskId, status);
    if (!mounted) return;
    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Status task berhasil diperbarui.')),
      );
      await _fetchTasks();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Gagal memperbarui status task.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _openCreateTaskSheet() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final divisionController = TextEditingController(text: _defaultDivision);
    final statusController = TextEditingController(text: 'In Progress');
    final deadlineController = TextEditingController();
    final assigneeController = TextEditingController();

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        bool isSaving = false;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;

              setSheetState(() => isSaving = true);

              final response = await ApiService.createTask(
                title: titleController.text.trim(),
                division: divisionController.text.trim().isNotEmpty
                    ? divisionController.text.trim()
                    : 'General',
                status: statusController.text.trim(),
                deadlineDate: deadlineController.text.trim().isNotEmpty
                    ? deadlineController.text.trim()
                    : null,
                assigneeId: assigneeController.text.trim().isNotEmpty
                    ? int.tryParse(assigneeController.text.trim())
                    : null,
              );

              if (!mounted) return;
              setSheetState(() => isSaving = false);

              if (response['success'] == true) {
                if (context.mounted) Navigator.pop(context, true);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tugas berhasil dibuat'),
                    backgroundColor: Colors.green,
                  ),
                );
                await _fetchTasks();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(response['message'] ?? 'Gagal membuat tugas'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tambah Tugas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        'Judul Tugas',
                        titleController,
                        required: true,
                      ),
                      _buildTextField('Divisi', divisionController),
                      _buildTextField('Status', statusController),
                      _buildTextField(
                        'Deadline (YYYY-MM-DD)',
                        deadlineController,
                      ),
                      _buildTextField('Assignee ID', assigneeController),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isSaving ? null : submit,
                          icon: isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.add_task_rounded),
                          label: Text(isSaving ? 'Menyimpan...' : 'Buat Tugas'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2C2C2E),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result == true) {
      await _fetchTasks();
    }
  }

  Future<void> _openFilterSheet() async {
    final result = await showModalBottomSheet<Map<String, String?>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        String? tempDivision = _selectedDivision;
        String? tempStatus = _selectedStatus;
        String? tempApprovalStatus = _selectedApprovalStatus;
        String tempSearch = _searchQuery;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Filter Tugas',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: TextEditingController(text: tempSearch),
                    onChanged: (value) => tempSearch = value,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Cari tugas',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: tempDivision,
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Divisi',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: ['Semua Divisi', ..._divisionOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value == 'Semua Divisi' ? null : value,
                            child: Text(
                              value == 'Semua Divisi' ? 'Semua Divisi' : value,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => tempDivision = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: tempStatus,
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: ['Semua Status', ..._statusOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value == 'Semua Status' ? null : value,
                            child: Text(
                              value == 'Semua Status' ? 'Semua Status' : value,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => tempStatus = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: tempApprovalStatus,
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Status Approval',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: ['Semua Approval', ..._approvalOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value == 'Semua Approval' ? null : value,
                            child: Text(
                              value == 'Semua Approval'
                                  ? 'Semua Approval'
                                  : value,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => tempApprovalStatus = value),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            tempDivision = null;
                            tempStatus = null;
                            tempApprovalStatus = null;
                            tempSearch = '';
                            Navigator.pop(context, {
                              'division': null,
                              'status': null,
                              'approval_status': null,
                              'search': '',
                            });
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context, {
                            'division': tempDivision,
                            'status': tempStatus,
                            'approval_status': tempApprovalStatus,
                            'search': tempSearch,
                          }),
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      setState(() {
        _selectedDivision = result['division'];
        _selectedStatus = result['status'];
        _selectedApprovalStatus = result['approval_status'];
        _searchQuery = result['search'] ?? '';
      });
      await _fetchTasks();
    }
  }

  Future<void> _approveTask(
    Map<String, dynamic> task,
    String approvalStatus,
  ) async {
    final taskId = task['id'];
    if (taskId == null) return;

    try {
      final result = await ApiService.approveTask(taskId, approvalStatus);
      if (!mounted) return;
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Task ${approvalStatus == 'Approved' ? 'disetujui' : 'ditolak'}.',
            ),
            backgroundColor: approvalStatus == 'Approved'
                ? Colors.green
                : Colors.orange,
          ),
        );
        await NotificationService.show(
          'Task ${approvalStatus == 'Approved' ? 'Disetujui' : 'Ditolak'}',
          '${task['title'] ?? 'Task'} telah ${approvalStatus == 'Approved' ? 'disetujui' : 'ditolak'}.',
        );
        await _fetchTasks();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Gagal mengubah approval task'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghubungi server: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showTaskDetail(Map<String, dynamic> task) {
    final title = task['title'] ?? 'Tanpa judul';
    final status = task['status'] ?? 'In Progress';
    final division = task['division'] ?? 'General';
    final approval = task['approval_status'] ?? 'Pending';
    final assignee = task['assignee'] is Map
        ? task['assignee']['name'] ?? 'Belum ditugaskan'
        : 'Belum ditugaskan';
    final assigneeId = task['assignee_id'] ?? task['assignee']?['id'];
    final isCurrentUserAssignee =
        assigneeId?.toString() == ApiService.currentUserId?.toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Detail Tugas',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _infoRow('Divisi', division),
            _infoRow('Status', status),
            _infoRow('Approval', approval),
            _infoRow('Penanggung Jawab', assignee),
            if (isCurrentUserAssignee) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _statusOptions.contains(status)
                    ? status
                    : _statusOptions.first,
                dropdownColor: const Color(0xFF1B1B1D),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Perbarui status tugas',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                items: _statusOptions
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null || value == status) return;
                  Navigator.pop(context);
                  _updateTaskStatus(Map<String, dynamic>.from(task), value);
                },
              ),
            ],
            if (_canApproveTask(task)) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _approveTask(task, 'Rejected');
                      },
                      icon: const Icon(Icons.close),
                      label: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _approveTask(task, 'Approved');
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: ProjectState.activeProjectIdNotifier,
      builder: (context, activeId, child) {
        if (activeId == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF0F0F10),
            body: Center(
              child: Text(
                'Silakan pilih atau buat project terlebih dahulu di menu Home.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF0F0F10),
          floatingActionButton: _canCreateTask
              ? FloatingActionButton.extended(
                  onPressed: _openCreateTaskSheet,
                  backgroundColor: const Color(0xFF2C2C2E),
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Add Task'),
                )
              : null,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const UserGreetingHeader(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMiniStat(
                          '${_tasks.length}',
                          'Active Tasks',
                          Icons.playlist_add_check,
                          const Color(0xFF2C2C2E),
                          Colors.white,
                          Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_tasks.where((t) => t['status'] == 'Review').length}',
                          'Awaiting Review',
                          Icons.access_time_filled,
                          const Color(0xFFFDE8D0),
                          const Color(0xFFE67E22),
                          const Color(0xFFE67E22),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_tasks.where((t) => t['status'] == 'Completed').length}',
                          'Completed',
                          Icons.check_circle,
                          const Color(0xFFD4F4E2),
                          const Color(0xFF2ECC71),
                          const Color(0xFF2ECC71),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'All Tasks',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openFilterSheet,
                        icon: const Icon(Icons.filter_list, color: Colors.grey),
                        label: const Text(
                          'Filter',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_selectedDivision != null ||
                      _selectedStatus != null ||
                      _selectedApprovalStatus != null ||
                      _searchQuery.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_selectedDivision != null)
                          _buildFilterChip('Divisi: $_selectedDivision'),
                        if (_selectedStatus != null)
                          _buildFilterChip('Status: $_selectedStatus'),
                        if (_selectedApprovalStatus != null)
                          _buildFilterChip(
                            'Approval: $_selectedApprovalStatus',
                          ),
                        if (_searchQuery.isNotEmpty)
                          _buildFilterChip('Cari: $_searchQuery'),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _fetchTasks,
                            color: Colors.white,
                            child: _tasks.isEmpty
                                ? ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children: const [
                                      SizedBox(height: 100),
                                      Center(
                                        child: Text(
                                          'Tidak ada tugas ditemukan di project ini',
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ),
                                    ],
                                  )
                                : ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    itemCount: _tasks.length,
                                    itemBuilder: (context, index) {
                                      final task = _tasks[index];
                                      final title = task['title'] ?? '';
                                      final division =
                                          task['division'] ?? 'General';
                                      final status =
                                          task['status'] ?? 'In Progress';
                                      final approval =
                                          task['approval_status'] ?? 'Pending';
                                      final date = task['deadline_date'] ?? '-';

                                      return GestureDetector(
                                        onTap: () => _showTaskDetail(task),
                                        child: Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1C1C1E),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                          vertical: 6,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFF2C2C2E,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      division,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                  _buildStatusBadge(status),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              Text(
                                                title,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons
                                                        .calendar_today_outlined,
                                                    color: Colors.grey,
                                                    size: 14,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    date,
                                                    style: const TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  _buildApprovalBadge(approval),
                                                  if (_canApproveTask(
                                                    Map<String, dynamic>.from(
                                                      task,
                                                    ),
                                                  ))
                                                    Row(
                                                      children: [
                                                        TextButton(
                                                          onPressed: () =>
                                                              _approveTask(
                                                                Map<
                                                                  String,
                                                                  dynamic
                                                                >.from(task),
                                                                'Rejected',
                                                              ),
                                                          child: const Text(
                                                            'Tolak',
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.orange,
                                                            ),
                                                          ),
                                                        ),
                                                        TextButton(
                                                          onPressed: () =>
                                                              _approveTask(
                                                                Map<
                                                                  String,
                                                                  dynamic
                                                                >.from(task),
                                                                'Approved',
                                                              ),
                                                          child: const Text(
                                                            'Approve',
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.green,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.grey),
          filled: true,
          fillColor: const Color(0xFF18181A),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        validator: required
            ? (value) => (value == null || value.trim().isEmpty)
                  ? '$label wajib diisi'
                  : null
            : null,
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }

  Widget _buildMiniStat(
    String val,
    String label,
    IconData icon,
    Color iconBg,
    Color iconColor,
    Color valColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 8),
          Text(
            val,
            style: TextStyle(
              color: valColor,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 10),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg = const Color(0xFF2C2C2E);
    Color text = Colors.grey;

    if (status == 'Review') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
    } else if (status == 'Blocked') {
      bg = const Color(0xFFFDE8E8);
      text = const Color(0xFFE74C3C);
    } else if (status == 'Completed') {
      bg = const Color(0xFFD4F4E2);
      text = const Color(0xFF2ECC71);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: text,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildApprovalBadge(String approval) {
    Color bg = const Color(0xFF2C2C2E);
    Color text = Colors.white;
    if (approval == 'Approved') {
      bg = const Color(0xFFD4F4E2);
      text = const Color(0xFF2ECC71);
    } else if (approval == 'Rejected') {
      bg = const Color(0xFFFDE8E8);
      text = const Color(0xFFE74C3C);
    } else {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        approval,
        style: TextStyle(
          color: text,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
