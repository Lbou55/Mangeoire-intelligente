import 'package:flutter/material.dart';

import '../core/cow_icons.dart';

/// Icon by name, drawn with the SAME icons as the admin app
/// (Material rounded set + the hand-drawn cow head).
/// The old PNG names are kept so every screen keeps working.
class Ico extends StatelessWidget {
  const Ico(this.nom, {super.key, this.taille = 24, this.couleur});

  final String nom;
  final double taille;
  final Color? couleur;

  static const Map<String, IconData> _map = {
    // navigation
    'nav_home': Icons.dashboard_rounded,
    'nav_alerts': Icons.notifications_none_rounded,
    'nav_profile': Icons.person_rounded,
    'nav_feeder': Icons.sensors_rounded,
    'nav_users': Icons.groups_rounded,
    // actions
    'add': Icons.add_rounded,
    'check': Icons.check_rounded,
    'copy': Icons.content_copy_rounded,
    'delete': Icons.delete_outline_rounded,
    'edit': Icons.edit_outlined,
    'refresh': Icons.autorenew_rounded,
    'send': Icons.send_rounded,
    'settings': Icons.settings_outlined,
    'sign_out': Icons.logout_rounded,
    'language': Icons.language_rounded,
    'eye_show': Icons.visibility_outlined,
    'eye_hide': Icons.visibility_off_outlined,
    'password_lock': Icons.lock_outline,
    'email': Icons.mail_outline,
    'phone': Icons.phone_outlined,
    'qr_code': Icons.qr_code_2_rounded,
    // theme
    'sun': Icons.light_mode_rounded,
    'moon': Icons.dark_mode_outlined,
    // data
    'calendar': Icons.event_rounded,
    'cube_3d': Icons.agriculture_rounded,
    'dollar': Icons.sell_outlined,
    'eating_time': Icons.timelapse_rounded,
    'feeder_online': Icons.sensors_rounded,
    'food_delivered': Icons.restaurant_outlined,
    'online': Icons.sensors_rounded,
    'rfid_tag': Icons.tag_rounded,
    'scale': Icons.monitor_weight_outlined,
    'weight': Icons.monitor_weight_outlined,
    'visits': Icons.place_outlined,
    'vet': Icons.medical_services_outlined,
    'knife': Icons.content_cut_rounded,
    // status
    'status_alert': Icons.warning_amber_rounded,
    'status_normal': Icons.check_circle_outline_rounded,
    'status_resolved': Icons.done_all_rounded,
    // the four instructions (used by the cow page)
    'sell': Icons.sell_outlined,
    'butcher': Icons.content_cut_rounded,
    'weigh': Icons.monitor_weight_outlined,
    'done': Icons.done_all_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final color = couleur ?? IconTheme.of(context).color ?? Colors.black;
    if (nom == 'nav_animals' || nom == 'cow') {
      return CowHeadIcon(size: taille, color: color);
    }
    return Icon(_map[nom] ?? Icons.circle_outlined, size: taille, color: couleur);
  }
}
