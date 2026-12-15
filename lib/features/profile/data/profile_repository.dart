import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_repository.dart';

class PolicyDocument {
  final String title;
  final String description;
  final List<({String label, String html})> docs;

  const PolicyDocument({
    required this.title,
    required this.description,
    required this.docs,
  });
}

class ProfileRepository {
  ProfileRepository._();
  static final ProfileRepository instance = ProfileRepository._();

  final Dio _dio = ApiClient.instance.dio;

  Future<void> saveLocalMobile(int userId, String mobile) async {
    if (userId <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dd_profile_mobile_$userId', mobile);
  }

  Future<String> getLocalMobile(int userId) async {
    if (userId <= 0) return '';
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('dd_profile_mobile_$userId') ?? '';
  }

  Future<void> saveAddressInstructions(int addressId, String text) async {
    if (addressId <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    if (text.trim().isEmpty) {
      await prefs.remove('dd_addr_instr_$addressId');
    } else {
      await prefs.setString('dd_addr_instr_$addressId', text.trim());
    }
  }

  Future<String> getAddressInstructions(int addressId) async {
    if (addressId <= 0) return '';
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('dd_addr_instr_$addressId') ?? '';
  }

  Future<AuthUser> updateProfile({
    required String name,
    String? email,
    String? mobile,
  }) async {
    try {
      final res = await _dio.patch(
        '/api/v1/auth/me',
        data: {
          'name': name.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (mobile != null && mobile.trim().isNotEmpty)
            'mobile': mobile.trim(),
        },
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final userJson = data['user'] as Map<String, dynamic>? ?? {};
      return AuthUser.fromJson(userJson);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<String> uploadAvatar(String filePath, String fileName) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
      });
      final res = await _dio.post(
        '/api/v1/me/avatar',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Upload failed.');
      }
      final data = body['data'] as Map<String, dynamic>? ?? {};
      return data['path']?.toString() ?? data['url']?.toString() ?? '';
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> getDeleteAccountStatus() async {
    try {
      final res = await _dio.get('/api/v1/account/delete-request');
      final body = res.data as Map<String, dynamic>;
      return body['data'] as Map<String, dynamic>? ?? {};
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<String> requestDeleteAccount() async {
    try {
      final res = await _dio.post('/api/v1/account/delete-request');
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Request failed.');
      }
      return body['message']?.toString() ??
          'Account deletion requested. It will be processed after 48 hours.';
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<String> cancelDeleteAccount() async {
    try {
      final res = await _dio.delete('/api/v1/account/delete-request');
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Cancel failed.');
      }
      return body['message']?.toString() ??
          'Account deletion request cancelled.';
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _dio.patch(
        '/api/v1/auth/me',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<PolicyDocument> fetchPolicy(String slug) async {
    try {
      final res = await _dio.get('/api/v1/policies/$slug');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final rawDocs = data['docs'] as List? ?? const [];
      return PolicyDocument(
        title: data['title']?.toString() ?? 'Policy',
        description: data['description']?.toString() ?? '',
        docs: rawDocs
            .whereType<Map<String, dynamic>>()
            .map(
              (d) => (
                label: d['label']?.toString() ?? '',
                html: d['html']?.toString() ?? '',
              ),
            )
            .toList(),
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchFaqs() async {
    try {
      final res = await _dio.get('/api/v1/faqs');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'];
      if (data is List) return data.whereType<Map<String, dynamic>>().toList();
      if (data is Map<String, dynamic> && data['rows'] is List) {
        return (data['rows'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchAddresses() async {
    try {
      final res = await _dio.get('/api/v1/addresses');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'];
      List<Map<String, dynamic>> rows = const [];
      if (data is List) {
        rows = data.whereType<Map<String, dynamic>>().toList();
      } else if (data is Map<String, dynamic> && data['rows'] is List) {
        rows = (data['rows'] as List).whereType<Map<String, dynamic>>().toList();
      }
      final prefs = await SharedPreferences.getInstance();
      return rows.map((r) {
        final copy = Map<String, dynamic>.from(r);
        final id = (copy['id'] as num?)?.toInt() ?? 0;
        final existing = copy['delivery_instructions']?.toString().trim() ?? '';
        if (id > 0 && existing.isEmpty) {
          final local = prefs.getString('dd_addr_instr_$id') ?? '';
          if (local.isNotEmpty) copy['delivery_instructions'] = local;
        }
        return copy;
      }).toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<int> createAddress(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/api/v1/addresses', data: payload);
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Save failed.');
      }
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final id = (data['id'] as num?)?.toInt() ?? 0;
      await saveAddressInstructions(
        id,
        payload['delivery_instructions']?.toString() ?? '',
      );
      return id;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<int> updateAddress(int id, Map<String, dynamic> payload) async {
    try {
      final res = await _dio.put('/api/v1/addresses/$id', data: payload);
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Update failed.');
      }
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final updatedId = (data['id'] as num?)?.toInt() ?? id;
      await saveAddressInstructions(
        updatedId,
        payload['delivery_instructions']?.toString() ?? '',
      );
      return updatedId;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> deleteAddress(int id) async {
    try {
      final res = await _dio.delete('/api/v1/addresses/$id');
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Delete failed.');
      }
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}
