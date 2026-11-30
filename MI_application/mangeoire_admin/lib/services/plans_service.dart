import '../core/sa_strings.dart';
import 'api_client.dart';
import 'superadmin_service.dart' show parseServerDate;

double _num(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
int _int(Object? v) => _num(v).round();
String _str(Object? v, [String fallback = '']) =>
    v is String && v.isNotEmpty ? v : fallback;

/// Une formule d'abonnement (basic / standard / premium).
class Plan {
  Plan({
    required this.code,
    required this.name,
    required this.priceMonthly,
    required this.currency,
    required this.maxEleveurs,
    required this.maxCows,
  });

  final String code;
  final String name;
  final double priceMonthly;
  final String currency;
  final int maxEleveurs;
  final int maxCows;

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        code: _str(json['code']),
        name: _str(json['name'], _str(json['code'])),
        priceMonthly: _num(json['price_monthly']),
        currency: _str(json['currency'], 'TND'),
        maxEleveurs: _int(json['max_eleveurs']),
        maxCows: _int(json['max_cows']),
      );

  String get limitsText => tr('{f} farmers · {c} cows', {'f': '$maxEleveurs', 'c': '$maxCows'});
}

class MonthRevenue {
  MonthRevenue(this.month, this.revenue);

  /// Format « 2026-11 ».
  final String month;
  final double revenue;
}

class PlanShare {
  PlanShare({
    required this.planCode,
    required this.planName,
    required this.revenue,
    required this.revenuePct,
    required this.admins,
    required this.adminsPct,
  });

  final String planCode;
  final String planName;
  final double revenue;
  final double revenuePct;
  final int admins;
  final double adminsPct;
}

class RevenueStats {
  RevenueStats({
    required this.currency,
    required this.totalRevenue,
    required this.currentMonthRevenue,
    required this.expectedMonthlyRevenue,
    required this.lostRevenue,
    required this.paymentsCount,
    required this.byMonth,
    required this.byPlan,
  });

  final String currency;
  final double totalRevenue;
  final double currentMonthRevenue;
  final double expectedMonthlyRevenue;
  final double lostRevenue;
  final int paymentsCount;
  final List<MonthRevenue> byMonth;
  final List<PlanShare> byPlan;

  factory RevenueStats.fromJson(Map<String, dynamic> json) {
    final months = json['by_month'];
    final plans = json['by_plan'];
    return RevenueStats(
      currency: _str(json['currency'], 'TND'),
      totalRevenue: _num(json['total_revenue']),
      currentMonthRevenue: _num(json['current_month_revenue']),
      expectedMonthlyRevenue: _num(json['expected_monthly_revenue']),
      lostRevenue: _num(json['lost_revenue']),
      paymentsCount: _int(json['payments_count']),
      byMonth: [
        if (months is List)
          for (final m in months)
            if (m is Map)
              MonthRevenue(_str(m['month']), _num(m['revenue'])),
      ],
      byPlan: [
        if (plans is List)
          for (final p in plans)
            if (p is Map)
              PlanShare(
                planCode: _str(p['plan_code']),
                planName: _str(p['plan_name'], _str(p['plan_code'])),
                revenue: _num(p['revenue']),
                revenuePct: _num(p['revenue_pct']),
                admins: _int(p['admins']),
                adminsPct: _num(p['admins_pct']),
              ),
      ],
    );
  }
}

/// Actions envoyées par les admins aux éleveurs.
final kActions = ['sell', 'vet', 'butcher', 'weigh'];

class ActionCounts {
  ActionCounts(this.sell, this.vet, this.butcher, this.weigh);

  final int sell;
  final int vet;
  final int butcher;
  final int weigh;

  int get total => sell + vet + butcher + weigh;

  int of(String action) => switch (action) {
        'sell' => sell,
        'vet' => vet,
        'butcher' => butcher,
        'weigh' => weigh,
        _ => 0,
      };

  /// Valeurs dans l'ordre de [kActions].
  List<double> get asList =>
      [sell.toDouble(), vet.toDouble(), butcher.toDouble(), weigh.toDouble()];

  factory ActionCounts.fromJson(Object? json) {
    final m = json is Map ? json : {};
    return ActionCounts(
      _int(m['sell']),
      _int(m['vet']),
      _int(m['butcher']),
      _int(m['weigh']),
    );
  }
}

class DayActivity {
  DayActivity(this.date, this.counts);

  final DateTime? date;
  final ActionCounts counts;
}

class AdminActivity {
  AdminActivity(this.adminId, this.adminName, this.counts);

  final String adminId;
  final String adminName;
  final ActionCounts counts;
}

class ActivityStats {
  ActivityStats({
    required this.days,
    required this.totals,
    required this.readPct,
    required this.byDay,
    required this.byAdmin,
  });

  final int days;
  final ActionCounts totals;

  /// Part des instructions déjà lues par les éleveurs (0 à 100).
  final double readPct;
  final List<DayActivity> byDay;
  final List<AdminActivity> byAdmin;

  factory ActivityStats.fromJson(Map<String, dynamic> json) {
    final days = json['by_day'];
    final admins = json['by_admin'];
    final totals = json['totals'];
    return ActivityStats(
      days: _int(json['days']),
      totals: ActionCounts.fromJson(totals),
      readPct: totals is Map ? _num(totals['read_pct']) : 0,
      byDay: [
        if (days is List)
          for (final d in days)
            if (d is Map)
              DayActivity(
                DateTime.tryParse(_str(d['date'])),
                ActionCounts.fromJson(d),
              ),
      ],
      byAdmin: [
        if (admins is List)
          for (final a in admins)
            if (a is Map)
              AdminActivity(
                _str(a['admin_id']),
                _str(a['admin_name'], '—'),
                ActionCounts.fromJson(a),
              ),
      ],
    );
  }
}

class ActivityItem {
  ActivityItem({
    required this.id,
    required this.adminName,
    required this.action,
    required this.cowId,
    required this.message,
    required this.severity,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String adminName;
  final String action;
  final String? cowId;
  final String message;
  final String severity;
  final bool isRead;
  final DateTime? createdAt;

  factory ActivityItem.fromJson(Map<String, dynamic> json) => ActivityItem(
        id: _str(json['id']),
        adminName: _str(json['admin_name'], '—'),
        action: _str(json['action']),
        cowId: json['cow_id'] is String ? json['cow_id'] as String : null,
        message: _str(json['message']),
        severity: _str(json['severity'], 'info'),
        isRead: json['status'] == 'read',
        createdAt: parseServerDate(json['created_at']),
      );
}

/// Formules d'abonnement, revenus et activité des admins (super admin).
class PlansService {
  PlansService._();
  static final PlansService instance = PlansService._();

  ApiClient get _api => ApiClient.instance;

  Future<List<Plan>> listPlans() async {
    final raw = await _api.get<List<dynamic>>('/superuser/plans');
    return [
      for (final item in raw)
        if (item is Map) Plan.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<RevenueStats> revenue({int months = 12}) async {
    final path = Uri(
      path: '/superuser/stats/revenue',
      queryParameters: {'months': '$months'},
    ).toString();
    return RevenueStats.fromJson(await _api.get<Map<String, dynamic>>(path));
  }

  Future<ActivityStats> activityStats({int days = 30}) async {
    final path = Uri(
      path: '/superuser/stats/activity',
      queryParameters: {'days': '$days'},
    ).toString();
    return ActivityStats.fromJson(await _api.get<Map<String, dynamic>>(path));
  }

  Future<List<ActivityItem>> activity({
    int limit = 30,
    String? action,
    String? adminId,
  }) async {
    final path = Uri(
      path: '/superuser/activity',
      queryParameters: {
        'limit': '$limit',
        if (action != null) 'action': action,
        if (adminId != null) 'admin_id': adminId,
      },
    ).toString();
    final raw = await _api.get<List<dynamic>>(path);
    return [
      for (final item in raw)
        if (item is Map)
          ActivityItem.fromJson(Map<String, dynamic>.from(item)),
    ];
  }
}
