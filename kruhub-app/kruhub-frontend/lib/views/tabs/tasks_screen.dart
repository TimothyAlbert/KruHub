import 'package:flutter/material.dart';

import '../../services/app_language.dart';

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../services/project_state.dart';
import '../../widgets/user_greeting_header.dart';
import '../../widgets/kruhub_visuals.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<dynamic> _tasks = [];
  List<dynamic> _members = [];
  bool _isLoading = true;
  bool _canCreateTask = false;
  bool _canApproveTasks = false;
  bool _isProjectOwner = false;
  bool _isDivisionLead = false;
  String? _currentUserDivision;
  String _defaultDivision = 'General';
  String? _selectedDivision;
  String? _selectedStatus;
  String? _selectedApprovalStatus;
  String _searchQuery = '';

  List<String> _divisionOptions = ['General'];
  final List<String> _statusOptions = const ['Assigned', 'On Progress', 'Done'];
  final List<String> _approvalOptions = const [
    'Not Submitted',
    'Pending',
    'Approved',
    'Rejected',
  ];

  String _text(String english, String indonesian) =>
      AppLanguage.text(context, english, indonesian);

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
          _members = [];
          _isLoading = false;
          _canCreateTask = false;
          _canApproveTasks = false;
          _isProjectOwner = false;
          _isDivisionLead = false;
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
      final divisions = <String>{};
      final projectDivisions = project['divisions'];
      if (projectDivisions is List) {
        for (final division in projectDivisions) {
          final name = (division['name'] ?? '').toString().trim();
          if (name.isNotEmpty) divisions.add(name);
        }
      }
      final divisionOptions = divisions.toList()..sort();
      final role = (member?['role'] ?? member?['pivot']?['role'] ?? 'member')
          .toString()
          .toLowerCase();
      final currentUserId = ApiService.currentUserId?.toString();
      final isProjectOwner =
          role == 'owner' ||
          (currentUserId != null &&
              project['owner_id']?.toString() == currentUserId);
      final divisionRole =
          (member?['division_role'] ?? member?['pivot']?['division_role'] ?? '')
              .toString()
              .toLowerCase();
      final isDivisionLead = divisionRole == 'division_lead';
      final currentUserDivision = member?['division']?.toString();
      final canCreateTask = isProjectOwner
          ? divisionOptions.isNotEmpty
          : isDivisionLead && divisionOptions.contains(currentUserDivision);

      if (mounted) {
        setState(() {
          _tasks = tasks;
          _members = members;
          _divisionOptions = divisionOptions;
          _defaultDivision = isProjectOwner
              ? (divisionOptions.isEmpty ? '' : divisionOptions.first)
              : (currentUserDivision ?? '');
          _currentUserDivision = currentUserDivision;
          _isProjectOwner = isProjectOwner;
          _isDivisionLead = isDivisionLead;
          _canCreateTask = canCreateTask;
          _canApproveTasks = isProjectOwner || isDivisionLead;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_text('Unable to load tasks', 'Gagal memuat tugas')}: $e',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  bool _canApproveTask(Map<String, dynamic> task) {
    if (!_canApproveTasks ||
        task['status'] != 'Done' ||
        task['approval_status'] != 'Pending') {
      return false;
    }

    final isTaskDivisionLead =
        _isDivisionLead &&
        (task['division'] ?? 'General').toString() == _currentUserDivision;
    final ownerApprovalPending =
        task['owner_approved_by'] == null && _isProjectOwner;
    final divisionApprovalPending =
        task['division_approved_by'] == null && isTaskDivisionLead;
    return ownerApprovalPending || divisionApprovalPending;
  }

  String _approvalLabel(Map<String, dynamic> task) {
    final approvalStatus = (task['approval_status'] ?? 'Not Submitted')
        .toString();
    if (approvalStatus == 'Rejected') {
      return _text('Changes requested', 'Perlu diperbaiki');
    }
    if (approvalStatus == 'Approved') return _text('Approved', 'Disetujui');
    if (approvalStatus != 'Pending') {
      return _text('Not submitted', 'Belum dikirim');
    }

    final ownerApproved = task['owner_approved_by'] != null;
    final divisionApproved = task['division_approved_by'] != null;
    if (ownerApproved) {
      return _text(
        'Waiting for division lead',
        'Menunggu persetujuan kepala divisi',
      );
    }
    if (divisionApproved) {
      return _text(
        'Waiting for project owner',
        'Menunggu persetujuan pemilik project',
      );
    }
    return _text('Awaiting approval', 'Menunggu persetujuan');
  }

  String _statusLabel(String status) => switch (status) {
    'Assigned' => _text('Assigned', 'Ditugaskan'),
    'On Progress' => _text('On Progress', 'Sedang dikerjakan'),
    'Done' => _text('Done', 'Selesai'),
    _ => status,
  };

  String _approvalStatusLabel(String status) => switch (status) {
    'Not Submitted' => _text('Not Submitted', 'Belum dikirim'),
    'Pending' => _text('Pending', 'Menunggu'),
    'Approved' => _text('Approved', 'Disetujui'),
    'Rejected' => _text('Rejected', 'Ditolak'),
    _ => status,
  };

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
        SnackBar(
          content: Text(_text('Task marked as On Progress.', 'Tugas dimulai.')),
        ),
      );
      await _fetchTasks();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ??
                _text(
                  'Unable to update task status.',
                  'Gagal memperbarui status tugas.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _openCreateTaskSheet() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final deadlineController = TextEditingController();
    var selectedDivision = _isProjectOwner
        ? _defaultDivision
        : (_currentUserDivision ?? _defaultDivision);
    String? selectedAssigneeId;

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
            final eligibleMembers = _members
                .where((member) {
                  final memberDivision =
                      (member['division'] ??
                              member['pivot']?['division'] ??
                              'General')
                          .toString();
                  return memberDivision == selectedDivision;
                })
                .where((member) => member['id'] != null)
                .toList();

            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;
              final assigneeId = int.tryParse(selectedAssigneeId ?? '');
              if (assigneeId == null) return;

              setSheetState(() => isSaving = true);

              final response = await ApiService.createTask(
                title: titleController.text.trim(),
                division: selectedDivision,
                deadlineDate: deadlineController.text.trim().isNotEmpty
                    ? deadlineController.text.trim()
                    : null,
                assigneeId: assigneeId,
              );

              if (!mounted || !context.mounted) return;

              if (response['success'] == true) {
                Navigator.pop(context, true);
              } else {
                setSheetState(() => isSaving = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      response['message'] ??
                          _text(
                            'Unable to create task.',
                            'Gagal membuat tugas.',
                          ),
                    ),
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
                          Text(
                            _text('Create task', 'Buat tugas'),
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
                        _text('Task title', 'Judul tugas'),
                        titleController,
                        required: true,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedDivision,
                        dropdownColor: const Color(0xFF1B1B1D),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: _text('Division', 'Divisi'),
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                        items: _divisionOptions
                            .map(
                              (division) => DropdownMenuItem<String>(
                                value: division,
                                enabled:
                                    _isProjectOwner ||
                                    division == _currentUserDivision,
                                child: Text(division),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setSheetState(() {
                            selectedDivision = value;
                            selectedAssigneeId = null;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue:
                            eligibleMembers.any(
                              (member) =>
                                  member['id']?.toString() ==
                                  selectedAssigneeId,
                            )
                            ? selectedAssigneeId
                            : null,
                        dropdownColor: const Color(0xFF1B1B1D),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: _text('Assignee', 'Penanggung jawab'),
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                        items: eligibleMembers
                            .map(
                              (member) => DropdownMenuItem<String>(
                                value: member['id']?.toString(),
                                child: Text(
                                  '${member['name'] ?? 'Team member'}'
                                  '${member['email'] == null ? '' : ' (${member['email']})'}',
                                ),
                              ),
                            )
                            .toList(),
                        validator: (value) => value == null
                            ? _text(
                                'Select an assignee from this division.',
                                'Pilih penanggung jawab dari divisi ini.',
                              )
                            : null,
                        onChanged: (value) =>
                            setSheetState(() => selectedAssigneeId = value),
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        _text(
                          'Deadline (YYYY-MM-DD, optional)',
                          'Tenggat (YYYY-MM-DD, opsional)',
                        ),
                        deadlineController,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _text(
                          'New tasks start as Assigned. The assignee marks the task On Progress when they begin.',
                          'Tugas baru berstatus Ditugaskan. Penanggung jawab menandai Sedang dikerjakan saat mulai.',
                        ),
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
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
                          label: Text(
                            isSaving
                                ? _text('Creating...', 'Membuat...')
                                : _text('Create task', 'Buat tugas'),
                          ),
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

    titleController.dispose();
    deadlineController.dispose();

    if (result == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text('Task created and assigned.', 'Tugas dibuat dan ditugaskan.'),
          ),
        ),
      );
      await _fetchTasks();
    }
  }

  Future<void> _openFilterSheet() async {
    final searchController = TextEditingController(text: _searchQuery);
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
                      Text(
                        _text('Filter tasks', 'Filter tugas'),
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
                    controller: searchController,
                    onChanged: (value) => tempSearch = value,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: _text('Search tasks', 'Cari tugas'),
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: _text('Division', 'Divisi'),
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    initialValue: tempDivision ?? '__all__',
                    items: ['__all__', ..._divisionOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value,
                            child: Text(
                              value == '__all__'
                                  ? _text('All divisions', 'Semua divisi')
                                  : value,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setSheetState(
                      () => tempDivision = value == '__all__' ? null : value,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: _text('Task status', 'Status tugas'),
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    initialValue: tempStatus ?? '__all__',
                    items: ['__all__', ..._statusOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value,
                            child: Text(
                              value == '__all__'
                                  ? _text('All statuses', 'Semua status')
                                  : _statusLabel(value),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setSheetState(
                      () => tempStatus = value == '__all__' ? null : value,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    dropdownColor: const Color(0xFF1B1B1D),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: _text('Approval status', 'Status persetujuan'),
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    initialValue: tempApprovalStatus ?? '__all__',
                    items: ['__all__', ..._approvalOptions]
                        .map(
                          (value) => DropdownMenuItem<String>(
                            value: value,
                            child: Text(
                              value == '__all__'
                                  ? _text(
                                      'All approval statuses',
                                      'Semua status persetujuan',
                                    )
                                  : _approvalStatusLabel(value),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setSheetState(
                      () => tempApprovalStatus = value == '__all__'
                          ? null
                          : value,
                    ),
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
                          child: Text(_text('Reset', 'Atur ulang')),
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
                          child: Text(_text('Apply', 'Terapkan')),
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

    searchController.dispose();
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
              approvalStatus == 'Approved'
                  ? _text(
                      'Your approval has been recorded.',
                      'Persetujuan Anda telah dicatat.',
                    )
                  : _text(
                      'The task was rejected and returned to On Progress.',
                      'Tugas ditolak dan dikembalikan ke status Sedang dikerjakan.',
                    ),
            ),
            backgroundColor: approvalStatus == 'Approved'
                ? Colors.green
                : Colors.orange,
          ),
        );
        if (approvalStatus == 'Rejected') {
          await NotificationService.show(
            'Task changes requested',
            '${task['title'] ?? 'Task'} was returned to On Progress.',
          );
        }
        await _fetchTasks();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'Unable to update task approval.',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to contact the server: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _openSubmitTaskSheet(Map<String, dynamic> task) async {
    final formKey = GlobalKey<FormState>();
    final noteController = TextEditingController();
    PlatformFile? selectedFile;
    bool isSubmitting = false;
    final taskId = int.tryParse(task['id']?.toString() ?? '');
    if (taskId == null) return;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> submit() async {
            if (!formKey.currentState!.validate() || selectedFile == null) {
              return;
            }
            setSheetState(() => isSubmitting = true);
            try {
              final fileBytes = await selectedFile!.readAsBytes();
              if (!context.mounted) return;
              if (fileBytes.isEmpty) {
                setSheetState(() => isSubmitting = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      _text(
                        'Unable to read the selected file.',
                        'File yang dipilih tidak dapat dibaca.',
                      ),
                    ),
                  ),
                );
                return;
              }

              final result = await ApiService.submitTask(
                taskId: taskId,
                submissionNote: noteController.text.trim(),
                fileBytes: fileBytes,
                fileName: selectedFile!.name,
              );
              if (!mounted || !sheetContext.mounted) return;
              if (result['success'] == true) {
                Navigator.pop(sheetContext, true);
                return;
              }
              setSheetState(() => isSubmitting = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    result['message'] ??
                        _text(
                          'Unable to submit task.',
                          'Gagal mengirim tugas.',
                        ),
                  ),
                  backgroundColor: Colors.redAccent,
                ),
              );
            } catch (error) {
              if (!context.mounted || !sheetContext.mounted) return;
              setSheetState(() => isSubmitting = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '${_text('Unable to submit task', 'Gagal mengirim tugas')}: $error',
                  ),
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
                    Text(
                      _text('Submit completed work', 'Kirim hasil pekerjaan'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: noteController,
                      minLines: 3,
                      maxLines: 6,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: _text('Work summary', 'Ringkasan pekerjaan'),
                        hintText: _text(
                          'Describe what you completed.',
                          'Jelaskan pekerjaan yang telah diselesaikan.',
                        ),
                        labelStyle: TextStyle(color: Colors.grey),
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? _text(
                              'Enter a summary of the completed work.',
                              'Masukkan ringkasan pekerjaan yang selesai.',
                            )
                          : null,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              try {
                                final pickedFiles = await FilePicker.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: const [
                                    'pdf',
                                    'doc',
                                    'docx',
                                    'xls',
                                    'xlsx',
                                    'ppt',
                                    'pptx',
                                    'txt',
                                    'csv',
                                    'jpg',
                                    'jpeg',
                                    'png',
                                  ],
                                );
                                if (pickedFiles.isEmpty) {
                                  return;
                                }
                                if (!context.mounted) return;
                                final file = pickedFiles.single;
                                final fileSize =
                                    file.lengthSync() ??
                                    await file.length() ??
                                    0;
                                if (!context.mounted) return;
                                if (fileSize > 10 * 1024 * 1024) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _text(
                                          'The file must be 10 MB or smaller.',
                                          'Ukuran file maksimal 10 MB.',
                                        ),
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                setSheetState(() => selectedFile = file);
                              } catch (error) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${_text('Unable to select file', 'Tidak dapat memilih file')}: $error',
                                    ),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        selectedFile?.name ??
                            _text(
                              'Choose a file (required)',
                              'Pilih file (wajib)',
                            ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _text(
                        'Allowed: PDF, Office documents, text, CSV, and images. Maximum 10 MB.',
                        'Format: PDF, dokumen Office, teks, CSV, dan gambar. Maksimal 10 MB.',
                      ),
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSubmitting || selectedFile == null
                            ? null
                            : submit,
                        child: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _text(
                                  'Submit for approval',
                                  'Kirim untuk persetujuan',
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    noteController.dispose();
    if (!mounted) return;
    if (submitted == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Work submitted for approval.',
              'Hasil pekerjaan dikirim untuk persetujuan.',
            ),
          ),
        ),
      );
      await _fetchTasks();
    }
  }

  Future<void> _downloadSubmissionFile(Map<String, dynamic> task) async {
    final taskId = int.tryParse(task['id']?.toString() ?? '');
    if (taskId == null) return;
    final result = await ApiService.downloadTaskSubmissionFile(taskId);
    if (!mounted) return;
    if (result['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ??
                _text('Unable to download the file.', 'Gagal mengunduh file.'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final bytes = result['bytes'];
    if (bytes is! Uint8List) {
      throw StateError('The downloaded task file did not contain valid bytes.');
    }
    try {
      await FilePicker.saveFile(
        fileName: (task['submission_file_name'] ?? 'task-submission')
            .toString(),
        bytes: bytes,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_text('Unable to save the downloaded file', 'Gagal menyimpan file yang diunduh')}: $error',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _showTaskDetail(Map<String, dynamic> task) async {
    final title = task['title'] ?? _text('Untitled task', 'Tugas tanpa judul');
    final status = task['status'] ?? 'Assigned';
    final division = task['division'] ?? 'General';
    final assignee = task['assignee'] is Map
        ? task['assignee']['name'] ?? _text('Unassigned', 'Belum ditugaskan')
        : _text('Unassigned', 'Belum ditugaskan');
    final assigneeId = task['assignee_id'] ?? task['assignee']?['id'];
    final isCurrentUserAssignee =
        assigneeId?.toString() == ApiService.currentUserId?.toString();
    final canStartTask = isCurrentUserAssignee && status == 'Assigned';
    final canSubmitTask = isCurrentUserAssignee && status == 'On Progress';
    final hasSubmissionFile = (task['submission_file_name'] ?? '')
        .toString()
        .isNotEmpty;
    final submissionNote = (task['submission_note'] ?? '').toString();

    final action = await showModalBottomSheet<String>(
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
                Text(
                  _text('Task details', 'Detail tugas'),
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
            _infoRow(_text('Division', 'Divisi'), division),
            _infoRow(_text('Status', 'Status'), _statusLabel(status)),
            _infoRow(_text('Approval', 'Persetujuan'), _approvalLabel(task)),
            _infoRow(_text('Assignee', 'Penanggung jawab'), assignee),
            if (submissionNote.isNotEmpty)
              _infoRow(
                _text('Work summary', 'Ringkasan pekerjaan'),
                submissionNote,
              ),
            if (hasSubmissionFile) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    _downloadSubmissionFile(Map<String, dynamic>.from(task)),
                icon: const Icon(Icons.download),
                label: Text(
                  (task['submission_file_name'] ??
                          _text('Download submission', 'Unduh hasil tugas'))
                      .toString(),
                ),
              ),
            ],
            if (canStartTask) ...[
              const SizedBox(height: 12),
              CheckboxListTile(
                value: false,
                onChanged: (checked) {
                  if (checked != true) return;
                  Navigator.pop(context, 'start');
                },
                title: Text(
                  _text(
                    'I have seen this task and am starting it.',
                    'Saya sudah melihat tugas ini dan mulai mengerjakannya.',
                  ),
                  style: TextStyle(color: Colors.white),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                activeColor: Colors.green,
              ),
            ],
            if (canSubmitTask)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, 'submit'),
                  icon: const Icon(Icons.upload_file),
                  label: Text(
                    _text('Submit completed work', 'Kirim hasil pekerjaan'),
                  ),
                ),
              ),
            if (_canApproveTask(task)) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context, 'reject'),
                      icon: const Icon(Icons.close),
                      label: Text(_text('Request changes', 'Minta perbaikan')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context, 'approve'),
                      icon: const Icon(Icons.check),
                      label: Text(_text('Approve', 'Setujui')),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    if (!mounted) return;
    switch (action) {
      case 'start':
        await _updateTaskStatus(Map<String, dynamic>.from(task), 'On Progress');
        break;
      case 'submit':
        await _openSubmitTaskSheet(Map<String, dynamic>.from(task));
        break;
      case 'reject':
        await _approveTask(task, 'Rejected');
        break;
      case 'approve':
        await _approveTask(task, 'Approved');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: ProjectState.activeProjectIdNotifier,
      builder: (context, activeId, child) {
        if (activeId == null) {
          return Scaffold(
            backgroundColor: Color(0xFF0F0F10),
            body: Center(
              child: Text(
                _text(
                  'Select or create a project from Home first.',
                  'Pilih atau buat project dari menu Home terlebih dahulu.',
                ),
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
                  label: Text(_text('Add Task', 'Tambah tugas')),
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
                          '${_tasks.where((task) => task['status'] == 'Assigned' || task['status'] == 'On Progress').length}',
                          _text('Active Tasks', 'Tugas aktif'),
                          Icons.playlist_add_check,
                          const Color(0xFF2C2C2E),
                          Colors.white,
                          Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_tasks.where((task) => task['approval_status'] == 'Pending').length}',
                          _text('Awaiting Approval', 'Menunggu persetujuan'),
                          Icons.access_time_filled,
                          const Color(0xFFFDE8D0),
                          const Color(0xFFE67E22),
                          const Color(0xFFE67E22),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_tasks.where((t) => t['status'] == 'Done' && t['approval_status'] == 'Approved').length}',
                          _text('Approved', 'Disetujui'),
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
                      Text(
                        _text('All Tasks', 'Semua tugas'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openFilterSheet,
                        icon: const Icon(Icons.filter_list, color: Colors.grey),
                        label: Text(
                          _text('Filter', 'Filter'),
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
                          _buildFilterChip(
                            '${_text('Division', 'Divisi')}: $_selectedDivision',
                          ),
                        if (_selectedStatus != null)
                          _buildFilterChip(
                            '${_text('Status', 'Status')}: ${_statusLabel(_selectedStatus!)}',
                          ),
                        if (_selectedApprovalStatus != null)
                          _buildFilterChip(
                            '${_text('Approval', 'Persetujuan')}: ${_approvalStatusLabel(_selectedApprovalStatus!)}',
                          ),
                        if (_searchQuery.isNotEmpty)
                          _buildFilterChip(
                            '${_text('Search', 'Cari')}: $_searchQuery',
                          ),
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
                                    children: [
                                      SizedBox(height: 100),
                                      Center(
                                        child: Text(
                                          _text(
                                            'No tasks found in this project.',
                                            'Tidak ada tugas di project ini.',
                                          ),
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
                                          task['status'] ?? 'Assigned';
                                      final date = task['deadline_date'] ?? '-';

                                      return GestureDetector(
                                        onTap: () => _showTaskDetail(task),
                                        child: Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          padding: const EdgeInsets.all(16),
                                          decoration:
                                              KruHubVisuals.cardDecoration(),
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
                                                  _buildApprovalBadge(
                                                    _approvalLabel(
                                                      Map<String, dynamic>.from(
                                                        task,
                                                      ),
                                                    ),
                                                  ),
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
                                                          child: Text(
                                                            _text(
                                                              'Request changes',
                                                              'Minta perbaikan',
                                                            ),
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
                                                          child: Text(
                                                            _text(
                                                              'Approve',
                                                              'Setujui',
                                                            ),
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
                  ? _text('$label is required.', '$label wajib diisi.')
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
      decoration: KruHubVisuals.cardDecoration(radius: 16),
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
    Color text = Colors.white70;

    if (status == 'Assigned') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
    } else if (status == 'On Progress') {
      bg = const Color(0xFFE5E7FF);
      text = const Color(0xFF5156C8);
    } else if (status == 'Done') {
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
        _statusLabel(status),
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
    if (approval == _text('Approved', 'Disetujui')) {
      bg = const Color(0xFFD4F4E2);
      text = const Color(0xFF2ECC71);
    } else if (approval == _text('Changes requested', 'Perlu diperbaiki')) {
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
