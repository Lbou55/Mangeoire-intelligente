import 'api_client.dart';

/// Les dates du serveur sont en UTC mais parfois sans suffixe « Z ».
DateTime? parseServerDate(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final hasZone = value.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(value);
  return DateTime.tryParse(hasZone ? value : '${value}Z')?.toLocal();
}

class SaAdmin {
  SaAdmin({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.status,
    required this.expiresAt,
    required this.createdAt,
    required this.farmersCount,
    required this.cowsCount,
    this.planCode,
    this.lastLoginAt,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;

  /// `pending` | `active` | `suspended`
  final String status;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final int? farmersCount;
  final int? cowsCount;
  final String? planCode;
  final DateTime? lastLoginAt;

  bool get isPending => status == 'pending';
  bool get isSuspended => status == 'suspended';
  bool get isAccepted => status == 'active';
  bool get isExpired =>
      isAccepted && expiresAt != null && expiresAt!.isBefore(DateTime.now());

  factory SaAdmin.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    if (id is! String || email is! String) {
      throw FormatException('Invalid admin response.');
    }
    final status = json['status'];
    final name = json['name'];
    final phone = json['phone'];
    return SaAdmin(
      id: id,
      name: name is String && name.isNotEmpty ? name : email,
      email: email,
      phone: phone is String && phone.isNotEmpty ? phone : null,
      status: status is String ? status : 'active',
      expiresAt: parseServerDate(json['subscription_expires_at']),
      createdAt: parseServerDate(json['created_at']),
      farmersCount: (json['eleveurs_count'] as num?)?.toInt(),
      cowsCount: (json['cows_count'] as num?)?.toInt(),
      planCode: json['plan_code'] is String &&
              (json['plan_code'] as String).isNotEmpty
          ? json['plan_code'] as String
          : null,
      lastLoginAt: parseServerDate(json['last_login_at']),
    );
  }
}

class SaRequest {
  SaRequest({
    required this.id,
    required this.type,
    required this.name,
    required this.email,
    required this.phone,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  final String id;

  /// `signup` | `renewal`
  final String type;
  final String name;
  final String email;
  final String? phone;
  final String? message;

  /// `pending` | `approved` | `rejected`
  final String status;
  final DateTime? createdAt;

  bool get isSignup => type == 'signup';
  bool get isPending => status == 'pending';

  factory SaRequest.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String) throw FormatException('Invalid request response.');
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return SaRequest(
      id: id,
      type: 'renewal',
      name: text(json['admin_name']) ??
          text(json['name']) ??
          text(json['admin_email']) ??
          text(json['email']) ??
          '—',
      email: text(json['admin_email']) ?? text(json['email']) ?? '',
      phone: null,
      message: text(json['note']) ?? text(json['message']),
      status: text(json['status']) ?? 'pending',
      createdAt: parseServerDate(json['created_at']),
    );
  }
}

/// Appels réservés au super administrateur.
class SuperadminService {
  SuperadminService._();
  static final SuperadminService instance = SuperadminService._();

  ApiClient get _api => ApiClient.instance;

  static List<Map<String, dynamic>> _maps(List<dynamic> raw) => [
        for (final item in raw)
          if (item is Map) Map<String, dynamic>.from(item),
      ];

  // --- Admins -------------------------------------------------------------

  Future<List<SaAdmin>> listAdmins() async {
    final base = _maps(await _api.get<List<dynamic>>('/admins'));
    return [for (final item in base) SaAdmin.fromJson(item)];
  }

  Future<Map<String, dynamic>> createAdmin({
    required String name,
    required String email,
    required String password,
    required String planCode,
    String? phone,
  }) =>
      _api.post<Map<String, dynamic>>(
        '/admins',
        expectedStatusCode: 201,
        body: {
          'name': name,
          'email': email,
          'password': password,
          'plan_code': planCode,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
        },
      );

  Future<void> renewAdmin(String id, int months, {String? planCode}) =>
      _api.post<Map<String, dynamic>>(
        '/admins/${Uri.encodeComponent(id)}/renew',
        body: {
          'months': months,
          if (planCode != null) 'plan_code': planCode,
        },
      );

  Future<String> resetPassword(String id) async {
    final result = await _api.post<Map<String, dynamic>>(
      '/superuser/admins/${Uri.encodeComponent(id)}/reset-password',
    );
    final password = result['temp_password'];
    if (password is! String) throw FormatException('Invalid response.');
    return password;
  }

  Future<Map<String, dynamic>> resendInvite(String id, String password) =>
      _api.post<Map<String, dynamic>>(
        '/admins/${Uri.encodeComponent(id)}/resend',
        body: {'password': password},
      );

  Future<void> deleteAdmin(SaAdmin admin) {
    final id = Uri.encodeComponent(admin.id);
    return admin.isPending
        ? _api.delete<Map<String, dynamic>>('/admins/$id')
        : _api.delete<Map<String, dynamic>>('/superuser/admins/$id?confirm=true');
  }

  // --- Demandes (inscriptions + renouvellements) ---------------------------

  Future<List<SaRequest>> listRequests(String status) async {
    final raw = await _api
        .get<List<dynamic>>('/subscription/requests?status=$status');
    return [for (final item in _maps(raw)) SaRequest.fromJson(item)];
  }

  /// Pour une inscription, la réponse contient `temp_password`.
  Future<Map<String, dynamic>> approveRequest(
    String id,
    int months, {
    String? planCode,
  }) =>
      _api.post<Map<String, dynamic>>(
        '/subscription/requests/${Uri.encodeComponent(id)}/approve',
        body: {
          'months': months,
          if (planCode != null) 'plan_code': planCode,
        },
      );

  Future<void> rejectRequest(String id) => _api.post<Map<String, dynamic>>(
        '/subscription/requests/${Uri.encodeComponent(id)}/reject',
      );
}
