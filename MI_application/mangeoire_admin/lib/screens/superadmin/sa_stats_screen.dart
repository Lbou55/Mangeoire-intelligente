import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/plans_service.dart';
import '../../widgets/loading.dart';
import '../../widgets/plan_picker.dart' show saPlanColor;
import '../../widgets/sa_charts.dart';
import '../../widgets/widgets.dart';
import 'sa_common.dart';

final _actionColors = <String, Color>{
  'sell': Color(0xFF2E9E5B),
  'vet': Color(0xFF4A90C2),
  'butcher': Color(0xFF8B5E3C),
  'weigh': Color(0xFFD97706),
};

Map<String, String> get _actionLabels => {
  'sell': tr('Sell'),
  'vet': tr('Vet'),
  'butcher': tr('Butcher'),
  'weigh': tr('Weigh'),
};

final _actionIcons = <String, IconData>{
  'sell': Icons.sell_outlined,
  'vet': Icons.medical_services_outlined,
  'butcher': Icons.content_cut_rounded,
  'weigh': Icons.monitor_weight_outlined,
};

List<String> get _monthNames => [
  tr('Jan'), tr('Feb'), tr('Mar'), tr('Apr'), tr('May'), tr('Jun'),
  tr('Jul'), tr('Aug'), tr('Sep'), tr('Oct'), tr('Nov'), tr('Dec'),
];

String _money(double value, String currency) {
  final digits = value.round().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return '$out ${tr(currency)}';
}

String _monthLabel(String month) {
  final parts = month.split('-');
  if (parts.length != 2) return month;
  final index = (int.tryParse(parts[1]) ?? 0) - 1;
  if (index < 0 || index > 11) return month;
  return _monthNames[index];
}

String _ago(DateTime? date) {
  if (date == null) return '';
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return tr('just now');
  if (diff.inMinutes < 60) return tr('{n} min ago', {'n': '${diff.inMinutes}'});
  if (diff.inHours < 24) return tr('{n} h ago', {'n': '${diff.inHours}'});
  if (diff.inDays < 7) return tr('{n} d ago', {'n': '${diff.inDays}'});
  return saFormatDate(date);
}

String _dayLabel(DateTime? date) =>
    date == null ? '' : '${date.day}/${date.month}';

class SaStatsScreen extends StatefulWidget {
  SaStatsScreen({super.key});

  @override
  State<SaStatsScreen> createState() => _SaStatsScreenState();
}

class _SaStatsScreenState extends State<SaStatsScreen> {
  int _tab = 0;
  int _days = 30;
  String? _action;

  RevenueStats? _revenue;
  String? _revenueError;
  bool _revenueLoading = true;

  ActivityStats? _activity;
  List<ActivityItem>? _feed;
  String? _activityError;
  bool _activityLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRevenue();
    _loadActivity();
  }

  Future<void> _loadRevenue() async {
    setState(() {
      _revenueLoading = true;
      _revenueError = null;
    });
    try {
      final data = await PlansService.instance.revenue();
      if (mounted) setState(() => _revenue = data);
    } catch (error) {
      if (mounted) setState(() => _revenueError = saErrorText(error));
    } finally {
      if (mounted) setState(() => _revenueLoading = false);
    }
  }

  Future<void> _loadActivity() async {
    setState(() {
      _activityLoading = true;
      _activityError = null;
    });
    try {
      final results = await Future.wait<Object>([
        PlansService.instance.activityStats(days: _days),
        PlansService.instance.activity(limit: 30, action: _action),
      ]);
      if (mounted) {
        setState(() {
          _activity = results[0] as ActivityStats;
          _feed = results[1] as List<ActivityItem>;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _activityError = saErrorText(error));
    } finally {
      if (mounted) setState(() => _activityLoading = false);
    }
  }

  Future<void> _refresh() =>
      _tab == 0 ? _loadRevenue() : _loadActivity();

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: context.pal.primary,
          backgroundColor: context.pal.surface,
          side: BorderSide(
            color: selected ? context.pal.primary : context.pal.line,
          ),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: selected ? context.onPrimary : context.pal.textDark,
          ),
          onSelected: (_) => onTap(),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: saAppBar(context, tr('Statistics')),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chip('Revenue', _tab == 0, () => setState(() => _tab = 0)),
                    _chip('Activity', _tab == 1, () => setState(() => _tab = 1)),
                  ],
                ),
              ),
              SizedBox(height: 8),
              if (_tab == 0) ..._revenueBody() else ..._activityBody(),
            ],
          ),
        ),
      );

  // ---------------------------------------------------------------- Revenue

  List<Widget> _revenueBody() {
    final data = _revenue;
    if (_revenueLoading && data == null) {
      return [SkeletonList(count: 4, itemHeight: 90)];
    }
    if (data == null) {
      return [
        SaEmptyState(
          icon: Icons.cloud_off_rounded,
          message: _revenueError ?? saErrorText(Object()),
          isError: true,
          onRetry: _loadRevenue,
        ),
      ];
    }
    final cur = data.currency;
    final months = data.byMonth;
    return [
      SizedBox(height: 8),
      _HeroStat(
        icon: Icons.payments_rounded,
        label: tr('Total revenue'),
        value: _money(data.totalRevenue, cur),
        footer: tr('{n} payments recorded', {'n': '${data.paymentsCount}'}),
      ),
      SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.calendar_month_rounded,
              label: tr('This month'),
              value: _money(data.currentMonthRevenue, cur),
              color: context.pal.primary,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.trending_up_rounded,
              label: tr('Expected monthly'),
              value: _money(data.expectedMonthlyRevenue, cur),
              color: Color(0xFF4A90C2),
            ),
          ),
        ],
      ),
      SizedBox(height: 12),
      _StatCard(
        icon: Icons.event_busy_rounded,
        label: tr('Lost to expired subscriptions (per month)'),
        value: _money(data.lostRevenue, cur),
        color: context.pal.danger,
        wide: true,
      ),
      SectionTitle(tr('Revenue by month')),
      AppCard(
        child: months.isEmpty || data.totalRevenue <= 0
            ? _note(tr('No payments recorded yet.'))
            : SaBarChart(
                labels: [for (final m in months) _monthLabel(m.month)],
                values: [for (final m in months) m.revenue],
                color: context.pal.primary,
              ),
      ),
      SectionTitle(tr('Plans')),
      AppCard(child: _planShares(data)),
    ];
  }

  Widget _planShares(RevenueStats data) {
    final plans = data.byPlan;
    if (plans.isEmpty) return _note(tr('No plans yet.'));
    final p = context.pal;
    final hasRevenue = data.totalRevenue > 0;
    return Column(
      children: [
        SaDonut(
          values: [
            for (final s in plans) hasRevenue ? s.revenue : s.admins.toDouble(),
          ],
          colors: [for (final s in plans) saPlanColor(s.planCode)],
          centerTop: '${plans.fold<int>(0, (a, s) => a + s.admins)}',
          centerBottom: tr('admins'),
        ),
        SizedBox(height: 16),
        for (final s in plans) ...[
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: saPlanColor(s.planCode),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.planName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
              ),
              Text(
                hasRevenue
                    ? tr('{p}% of revenue', {'p': s.revenuePct.toStringAsFixed(0)})
                    : tr('{p}% of admins', {'p': s.adminsPct.toStringAsFixed(0)}),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: saPlanColor(s.planCode),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(22, 2, 0, 12),
            child: Text(
              '${_money(s.revenue, data.currency)} · ${s.admins} ${tr('admins')} '
              '(${s.adminsPct.toStringAsFixed(0)}%)',
              style: TextStyle(fontSize: 12.5, color: p.textGrey),
            ),
          ),
        ],
      ],
    );
  }

  // --------------------------------------------------------------- Activity

  List<Widget> _activityBody() {
    final stats = _activity;
    if (_activityLoading && stats == null) {
      return [SkeletonList(count: 4, itemHeight: 90)];
    }
    if (stats == null) {
      return [
        SaEmptyState(
          icon: Icons.cloud_off_rounded,
          message: _activityError ?? saErrorText(Object()),
          isError: true,
          onRetry: _loadActivity,
        ),
      ];
    }
    final feed = _feed ?? <ActivityItem>[];
    final days = stats.byDay;
    final maxAdmin = stats.byAdmin.fold<int>(
      0,
      (a, x) => x.counts.total > a ? x.counts.total : a,
    );
    return [
      SizedBox(height: 4),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final d in [7, 30, 90])
              _chip(tr('{d} days', {'d': '$d'}), _days == d, () {
                if (_days == d) return;
                setState(() => _days = d);
                _loadActivity();
              }),
          ],
        ),
      ),
      SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.3,
        children: [
          for (final a in kActions)
            _StatCard(
              icon: _actionIcons[a]!,
              label: _actionLabels[a]!,
              value: '${stats.totals.of(a)}',
              color: _actionColors[a]!,
            ),
        ],
      ),
      SizedBox(height: 12),
      _StatCard(
        icon: Icons.mark_email_read_outlined,
        label: tr('Instructions already read by farmers'),
        value: '${stats.readPct.toStringAsFixed(0)}%',
        color: context.pal.primary,
        wide: true,
      ),
      SectionTitle(tr('Actions per day')),
      AppCard(
        child: stats.totals.total == 0
            ? _note(tr('No actions sent in this period.'))
            : Column(
                children: [
                  SaStackedBarChart(
                    labels: [for (final d in days) _dayLabel(d.date)],
                    stacks: [for (final d in days) d.counts.asList],
                    colors: [for (final a in kActions) _actionColors[a]!],
                  ),
                  SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      for (final a in kActions)
                        SaLegendDot(
                          color: _actionColors[a]!,
                          label: _actionLabels[a]!,
                        ),
                    ],
                  ),
                ],
              ),
      ),
      SectionTitle(tr('Most active admins')),
      AppCard(
        child: maxAdmin == 0
            ? _note(tr('No admin activity yet.'))
            : Column(
                children: [
                  for (final a in stats.byAdmin.take(8))
                    if (a.counts.total > 0) _adminRow(a, maxAdmin),
                ],
              ),
      ),
      SectionTitle(tr('Latest activity')),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('All', _action == null, () => _setAction(null)),
            for (final a in kActions)
              _chip(_actionLabels[a]!, _action == a, () => _setAction(a)),
          ],
        ),
      ),
      SizedBox(height: 12),
      if (feed.isEmpty)
        AppCard(child: _note(tr('Nothing to show.')))
      else
        for (var i = 0; i < feed.length; i++) ...[
          _FeedCard(item: feed[i], delayMs: (i < 8 ? i : 8) * 40),
          SizedBox(height: 10),
        ],
    ];
  }

  void _setAction(String? action) {
    if (_action == action) return;
    setState(() => _action = action);
    _loadActivity();
  }

  Widget _adminRow(AdminActivity a, int maxTotal) {
    final p = context.pal;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.adminName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: p.textDark,
                  ),
                ),
              ),
              Text(
                '${a.counts.total}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 9,
              color: p.line,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (a.counts.total / maxTotal).clamp(0.02, 1.0).toDouble(),
                child: Row(
                  children: [
                    for (final action in kActions)
                      if (a.counts.of(action) > 0)
                        Expanded(
                          flex: a.counts.of(action),
                          child: Container(color: _actionColors[action]),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _note(String text) => Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Text(text, style: TextStyle(color: context.pal.textGrey)),
        ),
      );
}

class _HeroStat extends StatelessWidget {
  _HeroStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.footer,
  });

  final IconData icon;
  final String label;
  final String value;
  final String footer;

  @override
  Widget build(BuildContext context) => AppCard(
        gradient: context.pal.hero,
        padding: EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(40),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 28, color: Colors.white),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withAlpha(220),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    footer,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withAlpha(190),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _StatCard extends StatelessWidget {
  _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.wide = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                      height: 1.1,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: wide ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: p.textGrey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  _FeedCard({required this.item, required this.delayMs});

  final ActivityItem item;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = _actionColors[item.action] ?? p.primary;
    return AppCard(
      delayMs: delayMs,
      padding: EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _actionIcons[item.action] ?? Icons.bolt_outlined,
              color: color,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.adminName} · '
                        '${_actionLabels[item.action] ?? item.action}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: p.textDark,
                        ),
                      ),
                    ),
                    Pill(
                      item.isRead ? tr('Read') : tr('Sent'),
                      item.isRead ? p.primary : p.warn,
                    ),
                  ],
                ),
                SizedBox(height: 4),
                Text(
                  item.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: p.textGrey,
                  ),
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    if (item.cowId != null) ...[
                      Icon(Icons.pets_outlined, size: 13, color: p.textGrey),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          item.cowId!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.textGrey),
                        ),
                      ),
                      SizedBox(width: 10),
                    ],
                    Text(
                      _ago(item.createdAt),
                      style: TextStyle(fontSize: 11.5, color: p.textGrey),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
