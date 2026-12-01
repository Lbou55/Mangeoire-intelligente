import '../../core/sa_strings.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/cow_icons.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/alert.dart';
import '../../models/models.dart';
import '../../services/alert_service.dart';
import '../../services/api_client.dart';
import '../../services/cow_service.dart';
import '../../services/eleveur_service.dart';
import '../../services/session.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../cows/cow_detail_screen.dart';
import '../alerts/alerts_screen.dart';
import '../cows/cows_screen.dart';
import '../../widgets/loading.dart';

class HomeScreen extends StatefulWidget {
  HomeScreen({
    super.key,
    required this.onOpenCows,
    this.onLogout,
    this.isVisible = true,
  });

  final void Function(Appetite? appetite) onOpenCows;
  final Future<void> Function()? onLogout;
  final bool isVisible;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _DashboardCow {
  _DashboardCow(this.cow, this.appetite);

  final Cow cow;
  final Appetite? appetite;
}

class _DashboardData {
  _DashboardData({
    required this.cows,
    required this.unreadAlerts,
    required this.eleveurCount,
  });

  final List<_DashboardCow> cows;
  final List<Alert> unreadAlerts;
  final int eleveurCount;
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  _DashboardData? _data;
  bool _loading = true;
  String? _error;
  Timer? _alertPollTimer;
  Set<String>? _previousUnreadAlertIds;
  bool _alertsOpen = false;
  bool _isRefreshingUnreadAlerts = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _startAlertPolling();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      if (widget.isVisible) {
        _startAlertPolling();
        _refreshUnreadAlerts();
      } else {
        _stopAlertPolling();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAlertPolling();
      _refreshUnreadAlerts();
    } else {
      _stopAlertPolling();
    }
  }

  @override
  void dispose() {
    _stopAlertPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startAlertPolling() {
    _alertPollTimer?.cancel();
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (!widget.isVisible ||
        _alertsOpen ||
        (lifecycleState != null &&
            lifecycleState != AppLifecycleState.resumed)) {
      return;
    }
    _alertPollTimer = Timer.periodic(
      Duration(seconds: 20),
      (_) => _refreshUnreadAlerts(),
    );
  }

  void _stopAlertPolling() {
    _alertPollTimer?.cancel();
    _alertPollTimer = null;
  }

  void _trackUnreadAlerts(List<Alert> alerts) {
    final previousIds = _previousUnreadAlertIds;
    _previousUnreadAlertIds = {for (final alert in alerts) alert.id};
    if (previousIds == null) return;
    for (final alert in alerts) {
      if (alert.isTaskDone && !previousIds.contains(alert.id)) {
        _showTaskDoneSnackBar(alert);
      }
    }
  }

  void _showTaskDoneSnackBar(Alert alert) {
    if (!mounted) return;
    unawaited(HapticFeedback.lightImpact());
    final task = switch (alert.action) {
      'sell' => AppStrings.alertActionSell,
      'vet' => AppStrings.alertActionVet,
      'butcher' => AppStrings.alertActionButcher,
      'weigh' => AppStrings.alertActionWeigh,
      _ => alert.message,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            tr('{name} finished: {task}', {
              'name': alert.doneBy ?? '',
              'task': task,
            }),
          ),
          action: SnackBarAction(
            label: tr('View'),
            onPressed: _openAlerts,
          ),
        ),
      );
  }

  Future<void> _refreshUnreadAlerts() async {
    if (!widget.isVisible || _alertsOpen || _isRefreshingUnreadAlerts) return;
    _isRefreshingUnreadAlerts = true;
    try {
      final alerts = await AlertService.instance.listAlerts(status: 'unread');
      if (!mounted ||
          !widget.isVisible ||
          _alertsOpen ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _trackUnreadAlerts(alerts);
      final data = _data;
      if (data != null) {
        setState(() {
          _data = _DashboardData(
            cows: data.cows,
            unreadAlerts: alerts,
            eleveurCount: data.eleveurCount,
          );
          _error = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException {
      if (mounted) setState(() => _error = AppStrings.invalidResponse);
    } finally {
      _isRefreshingUnreadAlerts = false;
    }
  }

  Future<void> _refresh({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await Future.wait<Object?>([
        CowService.instance.listProfiles(),
        AlertService.instance.listAlerts(status: 'unread'),
        EleveurService.instance.listEleveurs(),
        CowService.instance.homeAppetite(),
      ]);
      final cows = result[0] as List<Cow>;
      final appetite = (result[3] as HomeAppetiteResponse).appetiteByInternalId;
      final entries = [
        for (final cow in cows) _DashboardCow(cow, appetite[cow.internalId]),
      ];
      if (!mounted) return;
      final unreadAlerts = result[1] as List<Alert>;
      if (_previousUnreadAlertIds == null) {
        _previousUnreadAlertIds = {
          for (final alert in unreadAlerts) alert.id,
        };
      } else {
        _trackUnreadAlerts(unreadAlerts);
      }
      setState(() {
        _data = _DashboardData(
          cows: entries,
          unreadAlerts: unreadAlerts,
          eleveurCount: (result[2] as List<EleveurRecord>).length,
        );
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.invalidResponse;
      });
    }
  }

  void _goCows(Appetite? appetite) {
    cowsFilter.value = appetite;
    widget.onOpenCows(appetite);
  }

  Future<void> _openAlerts() async {
    _alertsOpen = true;
    _stopAlertPolling();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => AlertsScreen()),
    );
    if (!mounted) return;
    _alertsOpen = false;
    await _refreshUnreadAlerts();
    _startAlertPolling();
  }

  Future<void> _confirmLogout() async {
    final logout = widget.onLogout;
    if (logout == null) return;
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.logout,
      title: tr('Log out?'),
      message: tr(
          'You will be signed out on this device and will need to sign in again.'),
      confirmLabel: tr('Log out'),
    );
    if (ok) await logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.currentUser.value;
    final name = user?['name'];
    final adminName = name is String ? name : '';
    final data = _data;
    final watch = data?.cows
            .where((entry) => entry.appetite == Appetite.low)
            .toList(growable: false) ??
        <_DashboardCow>[];
    final counts = [
      for (final appetite in Appetite.values)
        data?.cows.where((entry) => entry.appetite == appetite).length ?? 0,
    ];
    final hasAppetiteData =
        data?.cows.any((entry) => entry.appetite != null) ?? false;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _header(adminName, watch.length, data?.unreadAlerts.length ?? 0),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 28),
              child: FadeSwitch(
                child: _loading && data == null
                    ? HomeSkeleton(key: ValueKey('home-skeleton'))
                    : data == null
                        ? _dashboardError(_error ?? AppStrings.requestFailed)
                        : Column(
                            key: ValueKey('home-content'),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_loading) LinearProgressIndicator(),
                              if (_error != null) ...[
                                SizedBox(height: 10),
                                _errorBanner(_error!),
                              ],
                              KpiTile(
                                Icons.pets_rounded,
                                '${data.cows.length}',
                                AppStrings.dashboardCowCount,
                                filled: true,
                                iconWidget: CowHeadIcon(
                                  size: 30,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 76,
                                      child: KpiTile(
                                        Icons.notifications_none_rounded,
                                        '${data.unreadAlerts.length}',
                                        AppStrings.dashboardAlerts,
                                        compact: true,
                                        delayMs: 90,
                                        color: data.unreadAlerts.isEmpty
                                            ? context.pal.accent
                                            : kNotifRed,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 76,
                                      child: KpiTile(
                                        Icons.groups_rounded,
                                        '${data.eleveurCount}',
                                        AppStrings.dashboardEleveurs,
                                        compact: true,
                                        delayMs: 160,
                                        color: context.pal.secondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SectionTitle(
                                AppStrings.appetiteSummaryTitle,
                                trailing: TextButton(
                                  onPressed: () => _goCows(null),
                                  child: Text(AppStrings.cowsTitle),
                                ),
                              ),
                              if (hasAppetiteData)
                                _AppetiteOverview(
                                  counts: counts,
                                  onTap: _goCows,
                                )
                              else
                                AppCard(
                                  delayMs: 230,
                                  child:
                                      Text(AppStrings.appetiteDataUnavailable),
                                ),
                              SectionTitle(
                                AppStrings.cowsToWatchTitle,
                                trailing: TextButton(
                                  onPressed: () => _goCows(Appetite.low),
                                  child: Text(AppStrings.cowsTitle),
                                ),
                              ),
                              if (watch.isEmpty)
                                AppCard(
                                  delayMs: 300,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: context.pal.primarySoft,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.check_rounded,
                                          color: context.pal.primary,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          AppStrings.noCowsToWatch,
                                          style: TextStyle(
                                            color: context.pal.textGrey,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                SizedBox(
                                  height: 150,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    clipBehavior: Clip.none,
                                    itemCount: math.min(watch.length, 6),
                                    separatorBuilder: (_, __) =>
                                        SizedBox(width: 12),
                                    itemBuilder: (context, index) => _WatchCard(
                                      entry: watch[index],
                                      delayMs: 300 + index * 70,
                                      onChanged: () => _refresh(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// En-tête : vague en bas, bulles animées, entrée en glissement.
  Widget _header(String adminName, int watchCount, int alertCount) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * -36),
            child: child,
          ),
        ),
        child: ClipPath(
          clipper: _WaveClipper(),
          child: Container(
            decoration: BoxDecoration(gradient: context.pal.header),
            child: Stack(
              children: [
                Positioned.fill(child: _AnimatedBubbles()),
                _headerContent(adminName, watchCount, alertCount),
              ],
            ),
          ),
        ),
      );

  Widget _headerContent(String adminName, int watchCount, int alertCount) =>
      SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 14, 44),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(36),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withAlpha(80)),
                    ),
                    child: Text(
                      adminName.isEmpty ? 'A' : adminName[0].toUpperCase(),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Smart Élevage'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          adminName.isEmpty
                              ? tr('Admin')
                              : tr('Admin · {name}', {'name': adminName}),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withAlpha(185),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _BellButton(count: alertCount, onTap: _openAlerts),
                  SizedBox(width: 6),
                  _GlassIconButton(
                    tooltip: tr('Log out'),
                    icon: Icons.logout_rounded,
                    onTap: widget.onLogout == null ? null : _confirmLogout,
                  ),
                ],
              ),
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                margin: EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(26),
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  border: Border.all(color: Colors.white.withAlpha(40)),
                ),
                child: Row(
                  children: [
                    Icon(
                      watchCount == 0
                          ? Icons.check_circle_outline
                          : Icons.warning_amber_rounded,
                      color: watchCount == 0 ? Colors.white : Color(0xFFFFC38A),
                      size: 19,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        watchCount == 0
                            ? AppStrings.noCowsToWatch
                            : tr(
                                watchCount == 1
                                    ? '{n} low-appetite cow'
                                    : '{n} low-appetite cows',
                                {'n': '$watchCount'},
                              ),
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _dashboardError(String message) => AppCard(
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => _refresh(),
              child: Text(AppStrings.retry),
            ),
          ],
        ),
      );

  Widget _errorBanner(String message) => AppCard(
        color: context.pal.amberSoft,
        child: Column(
          children: [
            Text(message, style: TextStyle(color: context.pal.warn)),
            TextButton(
              onPressed: () => _refresh(),
              child: Text(AppStrings.retry),
            ),
          ],
        ),
      );
}

/// Bas de l'en-tête en vague.
class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 26)
      ..quadraticBezierTo(w * 0.22, h + 4, w * 0.5, h - 20)
      ..quadraticBezierTo(w * 0.78, h - 44, w, h - 14)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper oldClipper) => false;
}

/// Bulles translucides qui flottent lentement derrière l'en-tête.
class _AnimatedBubbles extends StatefulWidget {
  _AnimatedBubbles();

  @override
  State<_AnimatedBubbles> createState() => _AnimatedBubblesState();
}

class _AnimatedBubblesState extends State<_AnimatedBubbles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: 9),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) =>
              CustomPaint(painter: _BubblesPainter(_c.value)),
        ),
      );
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * math.pi * 2;
    void bubble(double fx, double fy, double r, double phase, int alpha) {
      final dx = math.sin(a + phase) * 14;
      final dy = math.cos(a * 1.0 + phase) * 10;
      canvas.drawCircle(
        Offset(size.width * fx + dx, size.height * fy + dy),
        r,
        Paint()..color = Colors.white.withAlpha(alpha),
      );
    }

    bubble(0.86, 0.12, 70, 0, 16);
    bubble(0.12, 0.78, 54, 2, 12);
    bubble(0.58, 0.28, 26, 4, 14);
    bubble(0.32, 0.18, 16, 1, 18);
    bubble(0.94, 0.62, 22, 3, 14);
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.t != t;
}

class _GlassIconButton extends StatelessWidget {
  _GlassIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white.withAlpha(30),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, color: Colors.white, size: 21),
            ),
          ),
        ),
      );
}

/// Cloche qui sonne quand il y a des alertes, avec un badge rouge
/// (même rouge en mode clair et en mode sombre).
class _BellButton extends StatefulWidget {
  _BellButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  State<_BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<_BellButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 3200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.count > 0) _c.repeat();
  }

  @override
  void didUpdateWidget(_BellButton old) {
    super.didUpdateWidget(old);
    if (widget.count > 0 && !_c.isAnimating) {
      _c.repeat();
    } else if (widget.count == 0 && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _angle(double t) {
    const window = 0.26;
    if (t > window) return 0;
    final k = t / window;
    return math.sin(k * math.pi * 6) * 0.34 * (1 - k);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.count > 99 ? '99+' : '${widget.count}';
    return Tooltip(
      message: AppStrings.alertsTitle,
      child: Material(
        color: Colors.white.withAlpha(30),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: widget.onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, child) => Transform.rotate(
                  angle: _angle(_c.value),
                  alignment: Alignment.topCenter,
                  child: child,
                ),
                child: Badge(
                  isLabelVisible: widget.count > 0,
                  label: Text(
                    label,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: kNotifRed,
                  textColor: Colors.white,
                  child: Icon(
                    Icons.notifications_none_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Herd appetite : barre segmentée animée + trois tuiles cliquables.
class _AppetiteOverview extends StatelessWidget {
  _AppetiteOverview({required this.counts, required this.onTap});

  final List<int> counts;
  final void Function(Appetite appetite) onTap;

  @override
  Widget build(BuildContext context) {
    final total = counts.fold<int>(0, (a, b) => a + b);
    final p = context.pal;
    return AppCard(
      delayMs: 230,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$total',
                style: TextStyle(
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              SizedBox(width: 8),
              Padding(
                padding: EdgeInsets.only(bottom: 3),
                child: Text(
                  AppStrings.dashboardCowCount,
                  style: TextStyle(fontSize: 13, color: p.textGrey),
                ),
              ),
            ],
          ),
          SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 14,
                color: p.line,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: Row(
                    children: [
                      for (var i = 0; i < counts.length; i++)
                        if (counts[i] > 0)
                          Expanded(
                            flex: counts[i],
                            child: Container(
                              margin: EdgeInsets.only(
                                right: i == counts.length - 1 ? 0 : 2,
                              ),
                              color: Appetite.values[i].color,
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < Appetite.values.length; i++) ...[
                if (i > 0) SizedBox(width: 8),
                Expanded(
                  child: _AppetiteTile(
                    appetite: Appetite.values[i],
                    count: counts[i],
                    total: total,
                    onTap: () => onTap(Appetite.values[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AppetiteTile extends StatelessWidget {
  _AppetiteTile({
    required this.appetite,
    required this.count,
    required this.total,
    required this.onTap,
  });

  final Appetite appetite;
  final int count;
  final int total;
  final VoidCallback onTap;

  IconData get _icon => switch (appetite) {
        Appetite.low => Icons.trending_down_rounded,
        Appetite.normal => Icons.trending_flat_rounded,
        Appetite.high => Icons.trending_up_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final c = appetite.color;
    final percent = total == 0 ? 0 : (count / total * 100).round();
    return Material(
      color: c.withAlpha(24),
      borderRadius: BorderRadius.circular(AppRadius.button),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon, color: c, size: 22),
              SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: count.toDouble()),
                duration: Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Text(
                  '${v.round()}',
                  style: TextStyle(
                    fontSize: 22,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: context.pal.textDark,
                  ),
                ),
              ),
              SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  appetite.trendLabel,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(fontSize: 11, color: context.pal.textGrey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Carte d'une vache à surveiller (défilement horizontal).
class _WatchCard extends StatelessWidget {
  _WatchCard({
    required this.entry,
    required this.delayMs,
    required this.onChanged,
  });

  final _DashboardCow entry;
  final int delayMs;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final cow = entry.cow;
    final appetite = entry.appetite;
    final p = context.pal;
    return SizedBox(
      width: 200,
      child: AppCard(
        delayMs: delayMs,
        padding: EdgeInsets.all(14),
        onTap: () async {
          await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => CowDetailScreen(cowId: cow.id)),
          );
          onChanged();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CowAvatar(cow, size: 42),
                Spacer(),
                if (appetite != null) Pill(appetite.label, appetite.color),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cow.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '${cow.breed} · ${cow.weightKg.toStringAsFixed(0)} kg',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.textGrey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
