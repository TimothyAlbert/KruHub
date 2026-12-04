import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_service.dart';
import '../../services/project_state.dart';
import '../../widgets/user_greeting_header.dart';

class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  List<dynamic> _assets = [];
  bool _isLoading = true;
  bool _canCreateAsset = false;
  String _defaultDivision = 'General';
  String? _selectedDivision;
  String? _selectedStatus;
  String? _selectedApprovalStatus;
  String _searchQuery = '';
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    ProjectState.activeProjectIdNotifier.addListener(_onProjectChanged);
    _fetchAssets();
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
    _fetchAssets();
  }

  Future<void> _fetchAssets() async {
    if (ApiService.activeProjectId == null) {
      if (mounted) {
        setState(() {
          _assets = [];
          _canCreateAsset = false;
          _defaultDivision = 'General';
          _isLoading = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      final assets = await ApiService.getAssets(
        division: _selectedDivision,
        status: _selectedStatus,
        approvalStatus: _selectedApprovalStatus,
        search: _searchQuery,
      );
      final members = await ApiService.getTeamMembers();
      Map<String, dynamic>? currentMember;
      for (final member in members) {
        if (member is Map &&
            member['id']?.toString() == ApiService.currentUserId?.toString()) {
          currentMember = Map<String, dynamic>.from(member);
          break;
        }
      }
      final role = (currentMember?['role'] ?? 'member')
          .toString()
          .toLowerCase();
      final divisionRole = (currentMember?['division_role'] ?? '')
          .toString()
          .toLowerCase();
      final canCreate =
          currentMember?['can_manage_members'] == true ||
          currentMember?['can_manage_this_member'] == true ||
          role == 'owner' ||
          role == 'project_lead' ||
          divisionRole == 'division_lead';
      if (mounted) {
        setState(() {
          _assets = assets;
          _canCreateAsset = canCreate;
          _defaultDivision = (currentMember?['division'] ?? 'General')
              .toString();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat aset: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _openFilterSheet() async {
    final searchController = TextEditingController(text: _searchQuery);
    final divisionController = TextEditingController(
      text: _selectedDivision ?? '',
    );
    String? tempStatus = _selectedStatus;
    String? tempApprovalStatus = _selectedApprovalStatus;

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
                  'Filter Aset',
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
                    labelText: 'Cari nama, kategori, atau lokasi',
                    labelStyle: TextStyle(color: Colors.grey),
                    prefixIcon: Icon(Icons.search, color: Colors.grey),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: divisionController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Divisi',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tempStatus,
                  dropdownColor: const Color(0xFF1B1B1D),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Status aset',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  items: ['Semua Status', 'Available', 'In Use', 'Maintenance']
                      .map(
                        (value) => DropdownMenuItem<String>(
                          value: value == 'Semua Status' ? null : value,
                          child: Text(value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setSheetState(() => tempStatus = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tempApprovalStatus,
                  dropdownColor: const Color(0xFF1B1B1D),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Status approval',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  items: ['Semua Approval', 'Pending', 'Approved', 'Rejected']
                      .map(
                        (value) => DropdownMenuItem<String>(
                          value: value == 'Semua Approval' ? null : value,
                          child: Text(value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setSheetState(() => tempApprovalStatus = value),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, {
                          'division': null,
                          'status': null,
                          'approval_status': null,
                          'search': '',
                        }),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, {
                          'division': divisionController.text.trim(),
                          'status': tempStatus,
                          'approval_status': tempApprovalStatus,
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
      _selectedDivision = (result['division'] as String?)?.isEmpty == true
          ? null
          : result['division'] as String?;
      _selectedStatus = result['status'] as String?;
      _selectedApprovalStatus = result['approval_status'] as String?;
      _searchQuery = result['search'] as String? ?? '';
    });
    await _fetchAssets();
  }

  Future<void> _pickAssetImage({
    required ImageSource source,
    required void Function(String dataUrl) onSelected,
  }) async {
    final image = await _picker.pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (image == null) return;

    final bytes = await File(image.path).readAsBytes();
    final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';

    onSelected(dataUrl);
  }

  Future<void> _showAddAssetDialog({String? initialPhotoDataUrl}) async {
    final nameController = TextEditingController();
    final categoryController = TextEditingController();
    final locationController = TextEditingController();
    final divisionController = TextEditingController(text: _defaultDivision);
    final descriptionController = TextEditingController();
    String status = 'Available';
    String? photoDataUrl = initialPhotoDataUrl;

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1C1C1E),
              title: const Text(
                'Tambah Asset Baru',
                style: TextStyle(color: Colors.white),
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (photoDataUrl != null && photoDataUrl!.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            base64Decode(photoDataUrl!.split(',').last),
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        Container(
                          height: 120,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C2C2E),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.camera_alt_outlined,
                            color: Colors.white70,
                            size: 42,
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _pickAssetImage(
                                source: ImageSource.camera,
                                onSelected: (dataUrl) {
                                  setDialogState(() => photoDataUrl = dataUrl);
                                },
                              ),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Kamera'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _pickAssetImage(
                                source: ImageSource.gallery,
                                onSelected: (dataUrl) {
                                  setDialogState(() => photoDataUrl = dataUrl);
                                },
                              ),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Galeri'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Nama Asset',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: categoryController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Kategori',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: locationController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Lokasi',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: divisionController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Divisi',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        dropdownColor: const Color(0xFF1C1C1E),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          labelStyle: TextStyle(color: Colors.grey),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Available',
                            child: Text('Available'),
                          ),
                          DropdownMenuItem(
                            value: 'In Use',
                            child: Text('In Use'),
                          ),
                          DropdownMenuItem(
                            value: 'Maintenance',
                            child: Text('Maintenance'),
                          ),
                        ],
                        onChanged: (value) =>
                            setDialogState(() => status = value ?? 'Available'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Deskripsi',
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
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Simpan Asset'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSubmit != true) return;

    final name = nameController.text.trim();
    final category = categoryController.text.trim();
    final location = locationController.text.trim();
    final division = divisionController.text.trim();
    final description = descriptionController.text.trim();

    if (name.isEmpty || category.isEmpty || location.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nama, kategori, dan lokasi wajib diisi.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    final result = await ApiService.createAsset(
      name: name,
      category: category,
      location: location,
      division: division.isEmpty ? 'General' : division,
      status: status,
      description: description,
      photoDataUrl: photoDataUrl,
    );

    if (!mounted) return;

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Asset berhasil dibuat.'),
          backgroundColor: Colors.green,
        ),
      );
      await _fetchAssets();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Gagal membuat asset'),
          backgroundColor: Colors.redAccent,
        ),
      );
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
                "Silakan pilih atau buat project terlebih dahulu di menu Home.",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF0F0F10),
          floatingActionButton: _canCreateAsset
              ? FloatingActionButton.extended(
                  onPressed: () => _showAddAssetDialog(),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Tambah Asset'),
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
                          '${_assets.length}',
                          'Total Assets',
                          Icons.view_in_ar,
                          const Color(0xFF2C2C2E),
                          Colors.white,
                          Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_assets.where((a) => a['status'] == 'Maintenance').length}',
                          'In Maintenance',
                          Icons.build_rounded,
                          const Color(0xFFFDE8D0),
                          const Color(0xFFE67E22),
                          const Color(0xFFE67E22),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMiniStat(
                          '${_assets.where((a) => a['status'] == 'Available').length}',
                          'Available',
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
                        'All Assets',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openFilterSheet,
                        icon: const Icon(Icons.filter_list, size: 18),
                        label: const Text('Filter'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedDivision != null ||
                      _selectedStatus != null ||
                      _selectedApprovalStatus != null ||
                      _searchQuery.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          if (_selectedDivision != null)
                            Chip(label: Text('Divisi: $_selectedDivision')),
                          if (_selectedStatus != null)
                            Chip(label: Text('Status: $_selectedStatus')),
                          if (_selectedApprovalStatus != null)
                            Chip(
                              label: Text('Approval: $_selectedApprovalStatus'),
                            ),
                          if (_searchQuery.isNotEmpty)
                            Chip(label: Text('Cari: $_searchQuery')),
                        ],
                      ),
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
                            onRefresh: _fetchAssets,
                            color: Colors.white,
                            child: _assets.isEmpty
                                ? ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children: const [
                                      SizedBox(height: 100),
                                      Center(
                                        child: Text(
                                          'Belum ada aset terdaftar di project ini',
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ),
                                    ],
                                  )
                                : ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    itemCount: _assets.length,
                                    itemBuilder: (context, index) {
                                      final asset = _assets[index];
                                      final name = asset['name'] ?? '';
                                      final category =
                                          asset['category'] ?? 'General';
                                      final status =
                                          asset['status'] ?? 'Available';
                                      final location =
                                          asset['location'] ?? 'Studio';

                                      return Container(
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
                                                    category,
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
                                              name,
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
                                                  Icons.location_on_outlined,
                                                  color: Colors.grey,
                                                  size: 14,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  location,
                                                  style: const TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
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

    if (status == 'Available') {
      bg = const Color(0xFFD4F4E2);
      text = const Color(0xFF2ECC71);
    } else if (status == 'Maintenance') {
      bg = const Color(0xFFFDE8D0);
      text = const Color(0xFFE67E22);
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
}
