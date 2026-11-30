import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ar_strings.dart';
import 'fr_strings.dart';

/// App language: 'en', 'ar' or 'fr'. Persisted; Arabic switches the whole app to RTL.
class SaLang extends ChangeNotifier {
  SaLang._();
  static final SaLang instance = SaLang._();

  String _code = 'en';
  String get code => _code;
  bool get isAr => _code == 'ar';
  bool get isFr => _code == 'fr';
  TextDirection get direction => isAr ? TextDirection.rtl : TextDirection.ltr;
  Locale get locale => Locale(_code);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('lang_code');
      if (saved == 'ar' || saved == 'fr' || saved == 'en') {
        _code = saved!;
      } else if (prefs.getBool('lang_ar') == true) {
        _code = 'ar';
      }
    } catch (_) {}
  }

  Future<void> setLang(String code) async {
    if (_code == code) return;
    _code = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lang_code', code);
    } catch (_) {}
  }

  Future<void> setArabic(bool value) => setLang(value ? 'ar' : 'en');
}

/// Translate an English text. Placeholders: tr('Hi {n}', {'n': 'Ali'}).
String tr(String en, [Map<String, String>? params]) {
  final lang = SaLang.instance;
  var text = lang.isAr
      ? (arStrings[en] ?? en)
      : lang.isFr
          ? (frStrings[en] ?? en)
          : en;
  params?.forEach((k, v) => text = text.replaceAll('{$k}', v));
  return text;
}

String saT(String key, [Map<String, String>? params]) =>
    tr(_tr[key] ?? key, params);

const Map<String, String> _tr = {
  'nav_stats': 'Stats', 'nav_admins': 'Admins', 'nav_renewals': 'Requests', 'nav_profile': 'Profile',
  'retry': 'Try again', 'cancel': 'Cancel', 'close': 'Close', 'copy': 'Copy',
  'copied': 'Copied', 'network_error': 'Unable to connect. Check your network.',
  'unknown_error': 'Something went wrong.', 'language': 'Language', 'dark_mode': 'Dark mode',
  'admins_title': 'Admins', 'admins_accepted': 'active admins', 'admins_pending': 'pending',
  'filter_all': 'All', 'filter_accepted': 'Active', 'filter_pending': 'Pending',
  'status_accepted': 'Active', 'status_pending': 'Pending', 'status_suspended': 'Suspended',
  'status_expired': 'Expired', 'until': 'Until {d}', 'no_expiry': 'Not activated yet',
  'add_admin': 'Add admin', 'no_admins': 'No admins.', 'new_admin': 'New admin',
  'new_admin_hint': 'An activation link will be emailed. The account is activated for 30 days when the admin opens the link.',
  'f_name': 'Name', 'f_email': 'Email', 'f_phone': 'Phone (optional)',
  'f_password': 'Temporary password', 'generate': 'Generate', 'create_admin': 'Create admin',
  'creating': 'Creating...', 'v_name': 'Enter a name (at least 2 characters).',
  'v_email': 'Enter a valid email address.', 'v_password': 'At least 8 characters.',
  'admin_created': 'Admin created', 'email_sent_to': 'An activation email was sent to {e}.',
  'email_not_sent': 'The email could not be sent. Share this activation link with the admin:',
  'email_taken': 'This email address is already in use.', 'subscription': 'Subscription',
  'expires_on': 'Expires on', 'status': 'Status', 'farmers': 'Farmers', 'cows': 'Cows',
  'phone': 'Phone', 'renew': 'Renew', 'renew_for': 'Renew for how many months?',
  'n_months': '{n} months', 'one_month': '1 month', 'renewed_ok': 'Subscription renewed.',
  'reset_pwd': 'Reset password', 'reset_pwd_title': 'Reset the password?',
  'reset_pwd_msg': 'A temporary password will be generated. The admin must change it at next sign-in.',
  'temp_pwd': 'Temporary password', 'temp_pwd_hint': 'Save it now; it will not be shown again.',
  'resend': 'Resend invitation', 'resend_title': 'Resend invitation',
  'resend_hint': 'Choose a new temporary password (at least 8 characters).', 'send': 'Send',
  'delete': 'Delete', 'delete_title': 'Delete this admin?',
  'delete_msg': 'Their farmers, cows, and alerts will be permanently deleted.',
  'delete_pending_msg': 'This pending account will be deleted.', 'deleted_ok': 'Admin deleted.',
  'renewals_title': 'Requests', 'no_requests': 'No requests found.', 'req_signup': 'Sign-up',
  'req_renewal': 'Renewal', 'req_pending': 'Pending', 'req_approved': 'Approved',
  'req_rejected': 'Rejected', 'st_pending': 'Pending', 'st_approved': 'Approved',
  'st_rejected': 'Rejected', 'approve': 'Approve', 'reject': 'Reject',
  'approve_for': 'Approve for how many months?', 'reject_title': 'Reject this request?',
  'reject_msg': 'This request will be marked as rejected.', 'approved_ok': 'Request approved.',
  'rejected_ok': 'Request rejected.', 'account_created': 'Admin account created',
  'account_created_msg': 'Share these sign-in details with {e}.',
  'not_pending': 'This request is no longer pending.', 'profile_title': 'Profile',
  'role_super': 'Superadmin', 'settings': 'Settings', 'lang_fr': 'English', 'lang_ar': 'English',
  'change_pwd': 'Change password', 'logout': 'Log out', 'logout_title': 'Log out?',
  'logout_msg': 'You will be signed out of this device.',
  'pwd_current': 'Current password', 'pwd_new': 'New password',
  'pwd_confirm': 'Confirm new password', 'pwd_current_required': 'Enter your current password.',
  'pwd_mismatch': 'The passwords do not match.', 'pwd_wrong': 'Current password is incorrect.',
  'pwd_changed': 'Password changed.', 'save': 'Save',
};