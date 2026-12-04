import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../../services/project_state.dart';

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  List<dynamic> _members = [];
  List<dynamic> _joinRequests = [];
  Map<String, dynamic> _project = {};
  bool _isLoading = true;
  bool _canCreateTask = false;
  bool _canManageTeam = false;
  String? _selectedMemberRole;
  String? _selectedMemberDivision;
  String _memberSearchQuery = '';

  @override
  void initState() {
    super.initState();
    ProjectState.activeProjectIdNotifier.addListener(_onProjectChanged);
    _fetchProjectData();
  }

  @override
  void dispose() {
    ProjectState.activeProjectIdNotifier.removeListener(_onProjectChanged);
    super.dispose();
  }

  void _onProjectChanged() {
    _selectedMemberRole = null;
    _selectedMemberDivision = null;
    _memberSearchQuery = '';
    _fetchProjectData();
  }

  Future<void> _fetchProjectData() async {
    if (ApiService.activeProjectId == null) {
      if (mounted) {
        setState(() {
          _members = [];
          _joinRequests = [];
          _project = {};
          _isLoading = false;
          _canCreateTask = false;
          _canManageTeam = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      final project = await ApiService.getTeamDetails();
      final members = await ApiService.getTeamMembers();
      final canManageTeam = members.any(
        (member) =>
            member['id']?.toString() == ApiService.currentUserId?.toString() &&
            member['can_manage_members'] == true,
      );
      final joinRequests = canManageTeam
          ? await ApiService.getTeamJoinRequests()
          : <dynamic>[];

      if (mounted) {
        setState(() {
          _project = project;
          _members = members;
          _joinRequests = joinRequests;
          _canCreateTask = _hasTaskCreatePermission();
          _canManageTeam = canManageTeam;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat detail project: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _reviewJoinRequest(
    Map<String, dynamic> request,
    String decision,
  ) async {
    final requestId = int.tryParse(request['id']?.toString() ?? '');
    if (requestId == null) return;

    int? divisionId;
    if (decision == 'approved') {
      final projectDivisions = _project['divisions'];
      final divisions = projectDivisions is List
          ? projectDivisions
                .whereType<Map>()
                .map(
                  (division) => {
                    'id': int.tryParse(division['id']?.toString() ?? ''),
                    'name': (division['name'] ?? '').toString(),
                  },
                )
                .where((division) => division['id'] != null)
                .toList()
          : <Map<String, dynamic>>[];
      if (divisions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Buat divisi terlebih dahulu sebelum menyetujui anggota.',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      divisionId = divisions.first['id'] as int;
      final selectedDivisionId = await showDialog<int>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1C1C1E),
            title: const Text(
              'Pilih divisi anggota',
              style: TextStyle(color: Colors.white),
            ),
            content: DropdownButtonFormField<int>(
              initialValue: divisionId,
              dropdownColor: const Color(0xFF1C1C1E),
              style: const TextStyle(color: Colors.white),
              items: divisions
                  .map(
                    (division) => DropdownMenuItem<int>(
                      value: division['id'] as int,
                      child: Text(division['name'] as String),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setDialogState(() => divisionId = value),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: divisionId == null
                    ? null
                    : () => Navigator.pop(context, divisionId),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        ),
      );
      if (selectedDivisionId == null) return;
      divisionId = selectedDivisionId;
    }

    final result = await ApiService.reviewTeamJoinRequest(
      requestId,
      decision,
      divisionId: divisionId,
    );
    if (!mounted) return;
    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'approved'
                ? 'Anggota berhasil disetujui.'
                : 'Permintaan berhasil ditolak.',
          ),
        ),
      );
      await _fetchProjectData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Gagal meninjau permintaan.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _buildJoinRequestCard(Map<String, dynamic> request) {
    final user = Map<String, dynamic>.from(request['user'] ?? {});
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            user['name']?.toString() ?? 'Pengguna',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              user['email']?.toString(),
              if ((request['requested_division'] ?? '').toString().isNotEmpty)
                'Divisi: ${request['requested_division']}',
            ].whereType<String>().join(' · '),
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _reviewJoinRequest(request, 'rejected'),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _reviewJoinRequest(request, 'approved'),
                  child: const Text('Setujui'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _hasTaskCreatePermission() {
    if (ApiService.currentUserId == null) {
      return false;
    }

    for (final member in _members) {
      final memberId = member['id'] ?? member['user_id'];
      if (memberId == null ||
          memberId.toString() != ApiService.currentUserId.toString()) {
        continue;
      }

      final role = (member['role'] ?? member['pivot']?['role'] ?? 'member')
          .toString()
          .toLowerCase();
      final divisionRole =
          (member['division_role'] ?? member['pivot']?['division_role'] ?? '')
              .toString()
              .toLowerCase();
      final canManage =
          member['can_manage_members'] == true ||
          member['can_manage_this_member'] == true;
      return role == 'owner' ||
          role == 'project_lead' ||
          divisionRole == 'division_lead' ||
          canManage;
    }

    return false;
  }

  List<dynamic> get _filteredMembers {
    final search = _memberSearchQuery.trim().toLowerCase();
    return _members.where((member) {
      final role = (member['role'] ?? member['pivot']?['role'] ?? 'member')
          .toString()
          .toLowerCase();
      final divisionRole =
          (member['division_role'] ??
                  member['pivot']?['division_role'] ??
                  'member')
              .toString()
              .toLowerCase();
      final division = (member['division'] ?? 'General').toString();
      final name = (member['name'] ?? '').toString().toLowerCase();
      final email = (member['email'] ?? '').toString().toLowerCase();
      final position = (member['position'] ?? '').toString().toLowerCase();

      final selectedRole = _selectedMemberRole?.toLowerCase();
      final matchesRole =
          selectedRole == null ||
          (selectedRole == 'division_lead'
              ? divisionRole == 'division_lead'
              : selectedRole == 'member'
              ? role == 'member' && divisionRole == 'member'
              : role == selectedRole);

      return matchesRole &&
          (_selectedMemberDivision == null ||
              division.toLowerCase() ==
                  _selectedMemberDivision!.toLowerCase()) &&
          (search.isEmpty ||
              name.contains(search) ||
              email.contains(search) ||
              position.contains(search));
    }).toList();
  }

  Future<void> _openMemberFilterSheet() async {
    final searchController = TextEditingController(text: _memberSearchQuery);
    final roleOptions = [
      'Semua Role',
      'owner',
      'project_lead',
      'division_lead',
      'member',
    ];
    final divisions =
        _members
            .map((member) => (member['division'] ?? 'General').toString())
            .toSet()
            .toList()
          ..sort();
    final divisionOptions = [
      'Semua Divisi',
      ...divisions,
      if (_selectedMemberDivision != null &&
          !divisions.contains(_selectedMemberDivision))
        _selectedMemberDivision!,
    ];
    String? tempRole = _selectedMemberRole;
    String? tempDivision = _selectedMemberDivision;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            20,
            16,
            MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filter Anggota',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: searchController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Cari nama, email, atau posisi',
                    labelStyle: TextStyle(color: Colors.grey),
                    prefixIcon: Icon(Icons.search, color: Colors.grey),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tempRole,
                  dropdownColor: const Color(0xFF1B1B1D),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  items: roleOptions
                      .map(
                        (value) => DropdownMenuItem<String>(
                          value: value == 'Semua Role' ? null : value,
                          child: Text(
                            value == 'Semua Role'
                                ? value
                                : value.replaceAll('_', ' '),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setSheetState(() => tempRole = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tempDivision,
                  dropdownColor: const Color(0xFF1B1B1D),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Divisi',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  items: divisionOptions
                      .map(
                        (value) => DropdownMenuItem<String>(
                          value: value == 'Semua Divisi' ? null : value,
                          child: Text(value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setSheetState(() => tempDivision = value),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, {
                          'role': null,
                          'division': null,
                          'search': '',
                        }),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, {
                          'role': tempRole,
                          'division': tempDivision,
                          'search': searchController.text.trim(),
                        }),
                        child: const Text('Terapkan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    setState(() {
      _selectedMemberRole = result['role'] as String?;
      _selectedMemberDivision = result['division'] as String?;
      _memberSearchQuery = result['search'] as String? ?? '';
    });
  }

  Future<void> _editMember(Map<String, dynamic> member) async {
    final positionController = TextEditingController(
      text: (member['position'] ?? '').toString(),
    );
    String role = (member['role'] ?? 'member').toString();
    String divisionRole = (member['division_role'] ?? 'member').toString();
    final divisions = <String>{'General'};
    final projectDivisions = _project['divisions'];
    if (projectDivisions is List) {
      for (final projectDivision in projectDivisions) {
        final name = (projectDivision['name'] ?? '').toString().trim();
        if (name.isNotEmpty) divisions.add(name);
      }
    }
    final currentDivision = (member['division'] ?? '').toString().trim();
    if (currentDivision.isNotEmpty) divisions.add(currentDivision);
    String division = currentDivision.isEmpty ? 'General' : currentDivision;
    final canEditProjectRole = _canManageTeam && role != 'owner';

    final changes = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1C1C1E),
          title: const Text(
            'Kelola Anggota',
            style: TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_canManageTeam) ...[
                  DropdownButtonFormField<String>(
                    initialValue: division,
                    dropdownColor: const Color(0xFF1C1C1E),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Divisi',
                      labelStyle: TextStyle(color: Colors.grey),
                    ),
                    items: divisions
                        .map(
                          (name) =>
                              DropdownMenuItem(value: name, child: Text(name)),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => division = value ?? division),
                  ),
                  const SizedBox(height: 12),
                  if (canEditProjectRole) ...[
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      dropdownColor: const Color(0xFF1C1C1E),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Role project',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'member',
                          child: Text('Member'),
                        ),
                        const DropdownMenuItem(
                          value: 'project_lead',
                          child: Text('Project lead'),
                        ),
                        if (role == 'owner')
                          const DropdownMenuItem(
                            value: 'owner',
                            child: Text('Owner'),
                          ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => role = value ?? role),
                    ),
                    const SizedBox(height: 12),
                    if (role == 'member') ...[
                      DropdownButtonFormField<String>(
                        initialValue: divisionRole,
                        dropdownColor: const Color(0xFF1C1C1E),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Peran dalam divisi',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'member',
                            child: Text('Member'),
                          ),
                          DropdownMenuItem(
                            value: 'division_lead',
                            child: Text('Kepala divisi'),
                          ),
                        ],
                        onChanged: (value) => setDialogState(
                          () => divisionRole = value ?? divisionRole,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ],
                TextField(
                  controller: positionController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Posisi',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, {
                if (canEditProjectRole) 'role': role,
                if (canEditProjectRole && role == 'member')
                  'division_role': divisionRole,
                if (_canManageTeam) 'division': division,
                'position': positionController.text.trim(),
              }),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (changes == null) return;
    final memberId = int.tryParse((member['id'] ?? '').toString());
    if (memberId == null) return;
    final response = await ApiService.updateTeamMember(
      userId: memberId,
      role: changes['role'],
      divisionRole: changes['division_role'],
      division: changes['division'],
      position: changes['position'],
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          response['success'] == true
              ? 'Anggota berhasil diperbarui.'
              : response['message'] ?? 'Gagal memperbarui anggota.',
        ),
        backgroundColor: response['success'] == true
            ? Colors.green
            : Colors.redAccent,
      ),
    );
    if (response['success'] == true) await _fetchProjectData();
  }

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text(
          'Hapus Anggota',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Hapus ${member['name'] ?? 'anggota ini'} dari project?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final memberId = int.tryParse((member['id'] ?? '').toString());
    if (memberId == null) return;
    final response = await ApiService.removeTeamMember(memberId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          response['message'] ??
              (response['success'] == true
                  ? 'Anggota berhasil dihapus.'
                  : 'Gagal menghapus anggota.'),
        ),
        backgroundColor: response['success'] == true
            ? Colors.green
            : Colors.redAccent,
      ),
    );
    if (response['success'] == true) await _fetchProjectData();
  }

  Future<void> _openCreateTaskSheet() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final divisionController = TextEditingController(text: 'General');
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
                await _fetchProjectData();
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
                      _buildField(
                        'Judul Tugas',
                        titleController,
                        required: true,
                      ),
                      _buildField('Divisi', divisionController),
                      _buildField('Status', statusController),
                      _buildField('Deadline (YYYY-MM-DD)', deadlineController),
                      _buildField('Assignee ID', assigneeController),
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
      await _fetchProjectData();
    }
  }

  Future<void> _copyProjectCode() async {
    final code = (_project['team_code'] ?? '').toString().trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kode project belum tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Kode project disalin: $code'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _shareProjectInvite() async {
    final code = (_project['team_code'] ?? '').toString().trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kode project belum tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Invite code siap dibagikan: $code'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  Future<void> _openProjectSettings() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: _project['name'] ?? '');
    final descriptionController = TextEditingController(
      text: _project['description'] ?? '',
    );
    final typeController = TextEditingController(
      text: _project['project_type'] ?? '',
    );
    final statusController = TextEditingController(
      text: _project['project_status'] ?? 'Planning',
    );
    final clientController = TextEditingController(
      text: _project['client_name'] ?? '',
    );
    final budgetController = TextEditingController(
      text: _project['budget'] ?? '',
    );
    final locationController = TextEditingController(
      text: _project['location'] ?? '',
    );
    final objectiveController = TextEditingController(
      text: _project['objective'] ?? '',
    );
    final scopeController = TextEditingController(
      text: _project['scope'] ?? '',
    );

    final saved = await showModalBottomSheet<bool>(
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

              final result = await ApiService.updateTeam(
                name: nameController.text,
                description: descriptionController.text,
                projectType: typeController.text,
                projectStatus: statusController.text,
                clientName: clientController.text,
                budget: budgetController.text,
                location: locationController.text,
                objective: objectiveController.text,
                scope: scopeController.text,
              );

              if (!mounted) return;

              setSheetState(() => isSaving = false);

              if (result['success'] == true) {
                if (context.mounted) {
                  Navigator.pop(context, true);
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Project berhasil diperbarui'),
                    backgroundColor: Colors.green,
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(result['message'] ?? 'Gagal update project'),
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
                            'Edit Project',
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
                      _buildField(
                        'Nama Project',
                        nameController,
                        required: true,
                      ),
                      _buildField('Tipe Project', typeController),
                      _buildField('Status Project', statusController),
                      _buildField('Client / Brand', clientController),
                      _buildField('Budget', budgetController),
                      _buildField('Lokasi', locationController),
                      _buildField(
                        'Deskripsi',
                        descriptionController,
                        maxLines: 3,
                      ),
                      _buildField('Tujuan', objectiveController, maxLines: 3),
                      _buildField('Scope', scopeController, maxLines: 4),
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
                              : const Icon(Icons.save),
                          label: Text(
                            isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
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

    if (saved == true) {
      await _fetchProjectData();
    }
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
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Project',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          if (_canCreateTask)
                            Container(
                              decoration: const BoxDecoration(
                                color: Color(0xFF1C1C1E),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                onPressed: _openCreateTaskSheet,
                                icon: const Icon(
                                  Icons.add_task_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          if (_canCreateTask) const SizedBox(width: 8),
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF1C1C1E),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              onPressed: _copyProjectCode,
                              icon: const Icon(
                                Icons.copy_all_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF1C1C1E),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              onPressed: _shareProjectInvite,
                              icon: const Icon(
                                Icons.share_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (_canManageTeam) ...[
                            Container(
                              decoration: const BoxDecoration(
                                color: Color(0xFF1C1C1E),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                onPressed: _openProjectSettings,
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF1C1C1E),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.person_add_alt_1_outlined,
                                color: Colors.white,
                              ),
                              onPressed: _shareProjectInvite,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_isLoading)
                    const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  else
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _fetchProjectData,
                        color: Colors.white,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            _buildProjectSummaryCard(),
                            if (_canManageTeam && _joinRequests.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              Text(
                                'Permintaan Bergabung (${_joinRequests.length})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ..._joinRequests.map(
                                (request) => _buildJoinRequestCard(
                                  Map<String, dynamic>.from(request),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Anggota Tim (${_filteredMembers.length})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openMemberFilterSheet,
                                  icon: const Icon(Icons.filter_list, size: 18),
                                  label: const Text('Filter'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_members.isEmpty)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 32),
                                  child: Text(
                                    'Tidak ada anggota tim',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                              )
                            else if (_filteredMembers.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 32),
                                child: Center(
                                  child: Text(
                                    'Tidak ada anggota yang cocok dengan filter.',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                              )
                            else
                              ..._filteredMembers.map((member) {
                                final name = member['name'] ?? 'Unknown';
                                final role =
                                    member['pivot']?['role'] ??
                                    member['role'] ??
                                    'member';
                                final division =
                                    member['division'] ?? 'General';
                                final canManage =
                                    member['can_manage_this_member'] == true;
                                final canDelete =
                                    member['can_delete_member'] == true;
                                final initial = name.toString().isNotEmpty
                                    ? name[0].toUpperCase()
                                    : 'U';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1C1C1E),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: const Color(
                                          0xFF2C2C2E,
                                        ),
                                        child: Text(
                                          initial,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Divisi: $division',
                                              style: const TextStyle(
                                                color: Colors.grey,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _buildRoleBadge(
                                        role.toString(),
                                        (member['division_role'] ?? 'member')
                                            .toString(),
                                      ),
                                      if (canManage || canDelete)
                                        PopupMenuButton<String>(
                                          color: const Color(0xFF1C1C1E),
                                          onSelected: (action) {
                                            final mappedMember =
                                                Map<String, dynamic>.from(
                                                  member as Map,
                                                );
                                            if (action == 'edit') {
                                              _editMember(mappedMember);
                                            } else if (action == 'remove') {
                                              _removeMember(mappedMember);
                                            }
                                          },
                                          itemBuilder: (context) => [
                                            if (canManage)
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Text(
                                                  'Edit anggota',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            if (canDelete)
                                              const PopupMenuItem(
                                                value: 'remove',
                                                child: Text(
                                                  'Hapus dari project',
                                                  style: TextStyle(
                                                    color: Colors.redAccent,
                                                  ),
                                                ),
                                              ),
                                          ],
                                          icon: const Icon(
                                            Icons.more_vert,
                                            color: Colors.white,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }),
                          ],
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

  Widget _buildProjectSummaryCard() {
    final name = _project['name'] ?? 'Project';
    final type = _project['project_type'] ?? 'Belum diisi';
    final status = _project['project_status'] ?? 'Planning';
    final client = _project['client_name'] ?? 'Belum diisi';
    final location = _project['location'] ?? 'Belum diisi';
    final budget = _project['budget'] ?? 'Belum diisi';
    final objective = _project['objective'] ?? 'Belum ada objective';
    final projectCode = (_project['team_code'] ?? '').toString().trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8D0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status,
                  style: const TextStyle(
                    color: Color(0xFFE67E22),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    projectCode.isNotEmpty
                        ? 'Project Code: $projectCode'
                        : 'Project Code: -',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (projectCode.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _copyProjectCode,
                    child: const Icon(
                      Icons.copy_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _infoChip('Jenis', type),
              _infoChip('Client', client),
              _infoChip('Lokasi', location),
              _infoChip('Budget', budget),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Objective',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            objective,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller, {
    bool required = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        minLines: maxLines,
        maxLines: maxLines > 1 ? maxLines : 1,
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

  Widget _buildRoleBadge(String role, String divisionRole) {
    final normalized = role.toLowerCase();
    final normalizedDivisionRole = divisionRole.toLowerCase();
    Color bg = const Color(0xFF2C2C2E);
    Color text = Colors.white;
    String displayRole = 'Member';

    if (normalized == 'owner') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
      displayRole = 'Owner';
    } else if (normalized == 'project_lead') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
      displayRole = 'Project Lead';
    } else if (normalizedDivisionRole == 'division_lead') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
      displayRole = 'Kepala Divisi';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        displayRole,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: text,
        ),
      ),
    );
  }
}
