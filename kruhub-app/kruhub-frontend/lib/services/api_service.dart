import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'app_language.dart';

class ApiService {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );
  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      return normalizeApiBaseUrl(_configuredBaseUrl);
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://localhost:8000/api';
  }

  @visibleForTesting
  static String normalizeApiBaseUrl(String url) {
    final normalizedUrl = url.trim().replaceFirst(RegExp(r'/+$'), '');
    return normalizedUrl.toLowerCase().endsWith('/api')
        ? normalizedUrl
        : '$normalizedUrl/api';
  }

  // Storage Global State
  static String? token;
  static String? currentUserRole;
  static int? currentUserId;
  static String? activeProjectId;
  static Map<String, dynamic>? currentUserProfile;

  static bool get isCurrentUserAdmin =>
      (currentUserRole ?? '').toLowerCase() == 'admin';

  // Header Dinamik: Otomatis menyuntikkan Token & X-Project-ID
  static Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    if (activeProjectId != null) 'X-Project-ID': activeProjectId!,
  };

  // Helper untuk menetapkan Project Aktif
  static void setActiveProject(String? projectId) {
    activeProjectId = projectId;
    print('ðŸ“Œ Active Project ID diset ke: $activeProjectId');
  }

  // 1. Login
  static Future<bool> login(String email, String password) async {
    try {
      print('=== MENCOBA LOGIN ===');
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: headers,
        body: jsonEncode({'email': email, 'password': password}),
      );

      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        token = data['token'] ?? data['access_token'];
        if (data['user'] is Map) {
          currentUserProfile = Map<String, dynamic>.from(data['user']);
          currentUserRole = currentUserProfile?['role']?.toString();
          currentUserId = int.tryParse(
            currentUserProfile?['id']?.toString() ?? '',
          );
          final preferences = currentUserProfile?['preferences'];
          AppLanguage.setLanguage(
            preferences is Map
                ? (preferences['language'] ?? 'en').toString()
                : 'en',
          );
        }
        return true;
      }
      return false;
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI LOGIN: $e');
      return false;
    }
  }

  // 2. Register
  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) async {
    try {
      print('=== MENCOBA REGISTER ===');
      final response = await http.post(
        Uri.parse('$baseUrl/register'),
        headers: headers,
        body: jsonEncode({'name': name, 'email': email, 'password': password}),
      );

      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'message': 'Registrasi berhasil'};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Registrasi gagal',
        };
      }
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI REGISTER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  // 3. Logout
  static Future<void> logout() async {
    try {
      if (token != null) {
        await http.post(Uri.parse('$baseUrl/logout'), headers: headers);
      }
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI LOGOUT: $e');
    } finally {
      token = null;
      currentUserRole = null;
      currentUserId = null;
      currentUserProfile = null;
      activeProjectId = null;
      AppLanguage.setLanguage('en');
    }
  }

  // 4. User Profile
  static Future<Map<String, dynamic>?> getUserProfile() async {
    currentUserRole = null;
    currentUserId = null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/user'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final profile = jsonDecode(response.body);
        currentUserProfile = Map<String, dynamic>.from(profile);
        currentUserRole = (profile['role'] ?? '').toString();
        currentUserId = profile['id'] is int
            ? profile['id'] as int
            : int.tryParse(profile['id']?.toString() ?? '');
        if (isCurrentUserAdmin) {
          activeProjectId = null;
        }
        final preferences = profile['preferences'];
        AppLanguage.setLanguage(
          preferences is Map
              ? (preferences['language'] ?? 'en').toString()
              : 'en',
        );
        return profile;
      }
      throw Exception(
        jsonDecode(response.body)['message'] ?? 'Gagal mengambil profil',
      );
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI USER PROFILE: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    String? position,
    String? phone,
    String? bio,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/user/profile'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          'position': position,
          'phone': phone,
          'bio': bio,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['user'] is Map) {
        currentUserProfile = Map<String, dynamic>.from(data['user']);
        return {'success': true, 'data': currentUserProfile};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui profil',
      };
    } catch (e) {
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> updatePreferences(
    Map<String, dynamic> preferences,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/user/preferences'),
        headers: headers,
        body: jsonEncode({'preferences': preferences}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        currentUserProfile = {
          ...?currentUserProfile,
          'preferences': data['preferences'] ?? preferences,
        };
        return {'success': true, 'data': data['preferences']};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal menyimpan preferensi',
      };
    } catch (e) {
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<List<dynamic>> getNotifications() async {
    final response = await http.get(
      Uri.parse('$baseUrl/notifications'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat notifikasi'
          : 'Respons notifikasi tidak valid',
    );
  }

  static Future<void> markNotificationRead(String id) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/notifications/$id/read'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Gagal memperbarui notifikasi');
    }
  }

  static Future<void> markAllNotificationsRead() async {
    final response = await http.patch(
      Uri.parse('$baseUrl/notifications/read-all'),
      headers: headers,
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Gagal memperbarui notifikasi');
    }
  }

  static Future<Map<String, dynamic>> sendNotification({
    required String title,
    required String body,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/notifications/send'),
      headers: headers,
      body: jsonEncode({
        'title': title,
        'body': body,
        'type': 'smart_tools_reminder',
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return {'success': true, 'data': data};
    return {
      'success': false,
      'message': data['message'] ?? 'Gagal membuat notifikasi',
    };
  }

  static Future<List<dynamic>> getAdminProjects() async {
    final response = await http.get(
      Uri.parse('$baseUrl/admin/projects'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat project'
          : 'Respons project tidak valid',
    );
  }

  static Future<Map<String, dynamic>> updateAdminProject(
    int projectId,
    Map<String, dynamic> changes,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/admin/projects/$projectId'),
      headers: headers,
      body: jsonEncode(changes),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return {'success': true, 'data': data};
    return {
      'success': false,
      'message': data['message'] ?? 'Gagal memperbarui project',
    };
  }

  static Future<Map<String, dynamic>> deleteAdminProject(int projectId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/admin/projects/$projectId'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return {'success': true, 'data': data};
    return {
      'success': false,
      'message': data['message'] ?? 'Gagal mengarsipkan project',
    };
  }

  static Future<Map<String, dynamic>> getAdminSettings() async {
    final response = await http.get(
      Uri.parse('$baseUrl/admin/settings'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat pengaturan'
          : 'Respons pengaturan tidak valid',
    );
  }

  static Future<Map<String, dynamic>> updateAdminSettings(
    Map<String, bool> settings,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/admin/settings'),
      headers: headers,
      body: jsonEncode(settings),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map) {
      return {'success': true, 'data': Map<String, dynamic>.from(data)};
    }
    return {
      'success': false,
      'message': data is Map
          ? data['message'] ?? 'Gagal menyimpan pengaturan'
          : 'Respons pengaturan tidak valid',
    };
  }

  // 4b. Semua User (Admin only)
  static Future<List<dynamic>> getAllUsers() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/admin/users'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) return data;
        throw const FormatException('Respons daftar user tidak valid');
      }
      final data = jsonDecode(response.body);
      throw Exception(
        data is Map
            ? data['message'] ?? 'Gagal memuat daftar user'
            : 'Gagal memuat daftar user',
      );
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI GET ALL USERS: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getAdminUserProjects(int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/admin/users/$userId'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map && data['projects'] is List) {
      return data['projects'] as List<dynamic>;
    }
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat project user'
          : 'Respons project user tidak valid',
    );
  }

  static Future<Map<String, dynamic>> getAdminDashboardSummary() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/dashboard/summary'),
        headers: headers,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw Exception(
        data is Map
            ? data['message'] ?? 'Gagal memuat ringkasan admin'
            : 'Respons ringkasan admin tidak valid',
      );
    } catch (e) {
      print('ERROR KONEKSI ADMIN DASHBOARD: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    String? position,
    String? phone,
    String? bio,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/admin/users'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'role': role,
          if (position != null && position.trim().isNotEmpty)
            'position': position,
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone,
          if (bio != null && bio.trim().isNotEmpty) 'bio': bio,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal membuat user',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI CREATE USER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateUser({
    required int userId,
    String? name,
    String? email,
    String? password,
    String? role,
    String? position,
    String? phone,
    String? bio,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (name != null && name.trim().isNotEmpty) body['name'] = name;
      if (email != null && email.trim().isNotEmpty) body['email'] = email;
      if (password != null && password.trim().isNotEmpty)
        body['password'] = password;
      if (role != null && role.trim().isNotEmpty) body['role'] = role;
      if (position != null) body['position'] = position;
      if (phone != null) body['phone'] = phone;
      if (bio != null) body['bio'] = bio;

      final response = await http.put(
        Uri.parse('$baseUrl/admin/users/$userId'),
        headers: headers,
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui user',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI UPDATE USER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteUser(int userId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/admin/users/$userId'),
        headers: headers,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'User berhasil dihapus',
        };
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal menghapus user',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI DELETE USER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateTeamMember({
    required int userId,
    String? role,
    String? divisionRole,
    String? division,
    String? position,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/team/members/$userId'),
        headers: headers,
        body: jsonEncode({
          if (role != null) 'role': role,
          if (divisionRole != null) 'division_role': divisionRole,
          if (division != null) 'division': division,
          if (position != null) 'position': position,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui anggota project',
      };
    } catch (e) {
      print('ERROR UPDATE TEAM MEMBER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> removeTeamMember(int userId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/team/members/$userId'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Anggota project berhasil dihapus',
        };
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal menghapus anggota project',
      };
    } catch (e) {
      print('ERROR REMOVE TEAM MEMBER: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> registerDeviceToken(
    String deviceToken, {
    String? platform,
    String? deviceName,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/notifications/register-device-token"),
        headers: headers,
        body: jsonEncode({
          "device_token": deviceToken,
          if (platform != null && platform.trim().isNotEmpty)
            "platform": platform,
          if (deviceName != null && deviceName.trim().isNotEmpty)
            "device_name": deviceName,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          "message": data['message'] ?? "Device token berhasil disinkronkan",
        };
      }
      return {
        'success': false,
        "message": data['message'] ?? "Gagal menyimpan token perangkat",
      };
    } catch (e) {
      print('?? ERROR KONEKSI REGISTER DEVICE TOKEN: $e');
      return {'success': false, "message": "Koneksi error: $e"};
    }
  }

  static Future<Map<String, dynamic>> createAsset({
    required String name,
    required String category,
    required String location,
    String? division,
    String? status,
    String? description,
    String? photoDataUrl,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/assets'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'category': category,
          'location': location,
          if ((division ?? '').trim().isNotEmpty) 'division': division,
          if ((status ?? '').trim().isNotEmpty) 'status': status,
          if ((description ?? '').trim().isNotEmpty) 'description': description,
          if ((photoDataUrl ?? '').trim().isNotEmpty) 'photo_url': photoDataUrl,
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal menambahkan asset',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI CREATE ASSET: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  // 5. Dashboard Summary (Mengirim Header X-Project-ID)
  static Future<Map<String, dynamic>> getDashboardSummary() async {
    final response = await http.get(
      Uri.parse('$baseUrl/dashboard/summary'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat ringkasan project'
          : 'Respons ringkasan project tidak valid',
    );
  }

  // 6. Tasks (Filter berdasarkan X-Project-ID)
  static Future<List<dynamic>> getTasks({
    String? division,
    String? status,
    String? approvalStatus,
    String? search,
  }) async {
    final queryParams = <String, String>{};
    if ((division ?? '').trim().isNotEmpty) {
      queryParams['division'] = division!;
    }
    if ((status ?? '').trim().isNotEmpty) {
      queryParams['status'] = status!;
    }
    if ((approvalStatus ?? '').trim().isNotEmpty) {
      queryParams['approval_status'] = approvalStatus!;
    }
    if ((search ?? '').trim().isNotEmpty) {
      queryParams['search'] = search!.trim();
    }

    final response = await http.get(
      Uri.parse('$baseUrl/tasks').replace(queryParameters: queryParams),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat task'
          : 'Respons task tidak valid',
    );
  }

  static Future<Map<String, dynamic>> approveTask(
    int taskId,
    String approvalStatus,
  ) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/tasks/$taskId/approve'),
        headers: headers,
        body: jsonEncode({'approval_status': approvalStatus}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal mengubah approval task',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI APPROVE TASK: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateTaskStatus(
    int taskId,
    String status,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/tasks/$taskId'),
        headers: headers,
        body: jsonEncode({'status': status}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui status task',
      };
    } catch (error) {
      return {'success': false, 'message': 'Koneksi error: $error'};
    }
  }

  // 7. Assets (Filter berdasarkan X-Project-ID)
  static Future<List<dynamic>> getAssets({
    String? division,
    String? status,
    String? approvalStatus,
    String? search,
  }) async {
    final queryParams = <String, String>{};
    if ((division ?? '').trim().isNotEmpty) {
      queryParams['division'] = division!;
    }
    if ((status ?? '').trim().isNotEmpty) {
      queryParams['status'] = status!;
    }
    if ((approvalStatus ?? '').trim().isNotEmpty) {
      queryParams['approval_status'] = approvalStatus!;
    }
    if ((search ?? '').trim().isNotEmpty) {
      queryParams['search'] = search!.trim();
    }

    final response = await http.get(
      Uri.parse('$baseUrl/assets').replace(queryParameters: queryParams),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat asset'
          : 'Respons asset tidak valid',
    );
  }

  static Future<Map<String, dynamic>> updateAsset({
    required int assetId,
    required String name,
    required String category,
    required String location,
    required String status,
    required String description,
    String? division,
    String? photoDataUrl,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/assets/$assetId'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'category': category,
          'location': location,
          'status': status,
          'description': description,
          if (division != null) 'division': division,
          if (photoDataUrl != null) 'photo_url': photoDataUrl,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui asset',
      };
    } catch (error) {
      return {'success': false, 'message': 'Koneksi error: $error'};
    }
  }

  static Future<Map<String, dynamic>> approveAsset(
    int assetId,
    String approvalStatus,
  ) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/assets/$assetId/approve'),
        headers: headers,
        body: jsonEncode({'approval_status': approvalStatus}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal mengubah approval asset',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI APPROVE ASSET: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  // 8. Team Members (Filter berdasarkan X-Project-ID)
  static Future<List<dynamic>> getTeamMembers({
    String? division,
    String? role,
    String? search,
  }) async {
    final queryParams = <String, String>{};
    if ((division ?? '').trim().isNotEmpty) {
      queryParams['division'] = division!;
    }
    if ((role ?? '').trim().isNotEmpty) {
      queryParams['role'] = role!;
    }
    if ((search ?? '').trim().isNotEmpty) {
      queryParams['search'] = search!.trim();
    }

    final response = await http.get(
      Uri.parse('$baseUrl/team/members').replace(queryParameters: queryParams),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat anggota tim'
          : 'Respons anggota tim tidak valid',
    );
  }

  static Future<List<dynamic>> getTeamJoinRequests() async {
    final response = await http.get(
      Uri.parse('$baseUrl/team/join-requests'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat permintaan anggota'
          : 'Respons permintaan anggota tidak valid',
    );
  }

  static Future<Map<String, dynamic>> reviewTeamJoinRequest(
    int requestId,
    String decision, {
    int? divisionId,
  }) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/team/join-requests/$requestId'),
      headers: headers,
      body: jsonEncode({
        'decision': decision,
        if (divisionId != null) 'division_id': divisionId,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return {'success': true, 'data': data};
    return {
      'success': false,
      'message': data['message'] ?? 'Gagal meninjau permintaan',
    };
  }

  static Future<Map<String, dynamic>> getTeamDetails() async {
    final response = await http.get(
      Uri.parse('$baseUrl/team'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal mengambil detail project'
          : 'Respons detail project tidak valid',
    );
  }

  static Future<List<dynamic>> getTeamLocationCheckpoints() async {
    final response = await http.get(
      Uri.parse('$baseUrl/team/location-checkpoints'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat checkpoint lokasi'
          : 'Respons checkpoint lokasi tidak valid',
    );
  }

  static Future<Map<String, dynamic>> shareTeamLocationCheckpoint({
    required double latitude,
    required double longitude,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/team/location-checkpoints'),
      headers: headers,
      body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
    );
    final data = jsonDecode(response.body);
    if ((response.statusCode == 200 || response.statusCode == 201) &&
        data is Map) {
      return {'success': true, 'data': data['data']};
    }
    return {
      'success': false,
      'message': data is Map
          ? data['message'] ?? 'Gagal membagikan checkpoint lokasi'
          : 'Respons checkpoint lokasi tidak valid',
    };
  }

  static Future<Map<String, dynamic>> deleteTeamLocationCheckpoint() async {
    final response = await http.delete(
      Uri.parse('$baseUrl/team/location-checkpoints'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map) {
      return {'success': true, 'message': data['message']};
    }
    return {
      'success': false,
      'message': data is Map
          ? data['message'] ?? 'Gagal menghapus checkpoint lokasi'
          : 'Respons penghapusan checkpoint tidak valid',
    };
  }

  static Future<Map<String, dynamic>> updateTeam({
    String? name,
    String? description,
    String? projectType,
    String? projectStatus,
    String? clientName,
    String? budget,
    String? startDate,
    String? endDate,
    String? location,
    String? objective,
    String? scope,
    List<String>? newDivisions,
  }) async {
    try {
      final body = <String, dynamic>{};
      if ((name ?? '').trim().isNotEmpty) body['name'] = name!.trim();
      if ((description ?? '').trim().isNotEmpty) {
        body['description'] = description!.trim();
      } else {
        body['description'] = '';
      }
      if ((projectType ?? '').trim().isNotEmpty) {
        body['project_type'] = projectType!.trim();
      }
      if ((projectStatus ?? '').trim().isNotEmpty) {
        body['project_status'] = projectStatus!.trim();
      }
      if ((clientName ?? '').trim().isNotEmpty) {
        body['client_name'] = clientName!.trim();
      }
      if ((budget ?? '').trim().isNotEmpty) body['budget'] = budget!.trim();
      if ((startDate ?? '').trim().isNotEmpty)
        body['start_date'] = startDate!.trim();
      if ((endDate ?? '').trim().isNotEmpty) body['end_date'] = endDate!.trim();
      if ((location ?? '').trim().isNotEmpty)
        body['location'] = location!.trim();
      if ((objective ?? '').trim().isNotEmpty)
        body['objective'] = objective!.trim();
      if ((scope ?? '').trim().isNotEmpty) body['scope'] = scope!.trim();
      if (newDivisions != null && newDivisions.isNotEmpty) {
        body['new_divisions'] = newDivisions;
      }

      final response = await http.put(
        Uri.parse('$baseUrl/team'),
        headers: headers,
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': data['data'] ?? data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal memperbarui project',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI UPDATE TEAM: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> createTask({
    required String title,
    required String division,
    String? deadlineDate,
    required int assigneeId,
  }) async {
    try {
      final body = <String, dynamic>{
        'title': title,
        'division': division.trim(),
        'assignee_id': assigneeId,
        if ((deadlineDate ?? '').trim().isNotEmpty)
          'deadline_date': deadlineDate!.trim(),
      };

      final response = await http.post(
        Uri.parse('$baseUrl/tasks'),
        headers: headers,
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': data['data'] ?? data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal menambahkan tugas',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI CREATE TASK: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  static Future<Map<String, dynamic>> submitTask({
    required int taskId,
    required String submissionNote,
    required Uint8List fileBytes,
    required String fileName,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/tasks/$taskId/submit'),
      );
      final requestHeaders = Map<String, String>.from(headers)
        ..remove('Content-Type');
      request.headers.addAll(requestHeaders);
      request.fields['submission_note'] = submissionNote;
      request.files.add(
        http.MultipartFile.fromBytes(
          'submission_file',
          fileBytes,
          filename: fileName,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {'success': true, 'data': data['data'] ?? data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Unable to submit the task.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  static Future<Map<String, dynamic>> downloadTaskSubmissionFile(
    int taskId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/tasks/$taskId/submission-file'),
        headers: headers,
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {'success': true, 'bytes': response.bodyBytes};
      }

      var message = 'Unable to download the submitted file.';
      try {
        final data = jsonDecode(response.body);
        if (data is Map && data['message'] is String) {
          message = data['message'] as String;
        }
      } on FormatException {
        // Keep the readable fallback when the server does not return JSON.
      }
      return {'success': false, 'message': message};
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // 9. Ambil Semua Project Yang Diikuti User
  static Future<List<dynamic>> getUserTeams() async {
    if (isCurrentUserAdmin) {
      return [];
    }

    final response = await http.get(
      Uri.parse('$baseUrl/user/teams'),
      headers: headers,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is List) return data;
    throw Exception(
      data is Map
          ? data['message'] ?? 'Gagal memuat daftar project'
          : 'Respons daftar project tidak valid',
    );
  }

  // 10. Buat Project / Tim Baru
  static Future<Map<String, dynamic>> createTeam({
    required String name,
    String? teamCode,
    required String description,
    String? projectType,
    String? projectStatus,
    String? clientName,
    String? budget,
    String? startDate,
    String? endDate,
    String? location,
    String? objective,
    String? scope,
    List<String>? divisions,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/teams'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'description': description,
          if (projectType != null && projectType.trim().isNotEmpty)
            'project_type': projectType,
          if (projectStatus != null && projectStatus.trim().isNotEmpty)
            'project_status': projectStatus,
          if (clientName != null && clientName.trim().isNotEmpty)
            'client_name': clientName,
          if (budget != null && budget.trim().isNotEmpty) 'budget': budget,
          if (startDate != null && startDate.trim().isNotEmpty)
            'start_date': startDate,
          if (endDate != null && endDate.trim().isNotEmpty) 'end_date': endDate,
          if (location != null && location.trim().isNotEmpty)
            'location': location,
          if (objective != null && objective.trim().isNotEmpty)
            'objective': objective,
          if (scope != null && scope.trim().isNotEmpty) 'scope': scope,
          if (divisions != null) 'divisions': divisions,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal membuat project',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI CREATE TEAM: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }

  // 11. Gabung ke Project / Tim
  static Future<Map<String, dynamic>> joinTeam(String teamCode) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/teams/join'),
        headers: headers,
        body: jsonEncode({'team_code': teamCode}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 202) {
        return {
          'success': true,
          'message': data['message'] ?? 'Berhasil bergabung ke project!',
          'status': data['status'] ?? 'approved',
        };
      }
      return {
        'success': false,
        'message': data['message'] ?? 'Gagal bergabung ke project',
      };
    } catch (e) {
      print('ðŸš¨ ERROR KONEKSI JOIN TEAM: $e');
      return {'success': false, 'message': 'Koneksi error: $e'};
    }
  }
}
