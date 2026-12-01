import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../native/canaux.dart';
import '../../services/api.dart';
import '../../services/api_client.dart';
import '../../services/session.dart';
import '../../widgets/appetite.dart';
import '../../widgets/carte.dart';
import '../../widgets/common.dart';
import '../../widgets/ico.dart';
import '../../widgets/wave_header.dart';
import 'cow_detail_page.dart';
import 'feeders_page.dart';

class _HomeData {
  const _HomeData({
    this.cows = const [],
    this.appetite = const {},
    this.unread = 0,
    this.offline = false,
    this.saved = const [],
    this.feeders = const [],
  });
  final List<Cow> cows;
  final Map<String, Appetite?> appetite;
  final int unread;
  final bool offline; // no network: [saved] comes from the phone (DataStore)
  final List<LastMeasure> saved;
  final List<Feeder> feeders;
}

Future<List<Feeder>> _loadFeeders(FarmApi api) async {
  try {
    return await api.feeders();
  } catch (_) {
    return const [];
  }
}

Future<_HomeData> _loadHome() async {
  final api = FarmApi.instance;
  final feedersFuture = _loadFeeders(api);
  try {
    final results = await Future.wait<Object>([
      api.cows(),
      api.appetiteByCow(),
      api.alerts(status: 'unread', limit: 100),
    ]);
    return _HomeData(
      cows: results[0] as List<Cow>,
      appetite: results[1] as Map<String, Appetite?>,
      unread: (results[2] as List<AlertItem>).length,
      feeders: await feedersFuture,
    );
  } on ApiException catch (e) {
    if (e.statusCode == null) {
      List<LastMeasure> saved = const [];
      try {
        saved = await CanauxNatifs.dernieresMesures();
      } catch (_) {}
      return _HomeData(offline: true, saved: saved);
    }
    rethrow;
  }
}

class HomePage extends StatelessWidget {
  const HomePage(
      {super.key, required this.onOpenAlerts, required this.onOpenCows});
  final VoidCallback onOpenAlerts;
  final VoidCallback onOpenCows;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AsyncBody<_HomeData>(
      load: _loadHome,
      builder: (context, d) {
        final user = Session.instance.currentUser.value;
        final count = <Appetite?, int>{};
        for (final c in d.cows) {
          count[d.appetite[c.cowId]] = (count[d.appetite[c.cowId]] ?? 0) + 1;
        }
        final watch = d.cows
            .where((c) => d.appetite[c.cowId] == Appetite.decreasing)
            .toList();
        final watchCount = d.offline
            ? d.saved.where((m) => m.appetite == Appetite.decreasing).length
            : watch.length;
        final name = user?.name.trim() ?? '';

        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: WaveHeader(
                child: Column(
                  children: [
                    Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(36),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withAlpha(60)),
                        ),
                        child: Text(
                          name.isEmpty
                              ? context.t('avatar_initial')
                              : name[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('app_name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${context.t('role_eleveur')} · $name',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withAlpha(185),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GlassIconButton(
                        icon: Icons.notifications_none_rounded,
                        tooltip: context.t('tab_alerts'),
                        badge: d.unread,
                        onTap: onOpenAlerts,
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(26),
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        border: Border.all(color: Colors.white.withAlpha(40)),
                      ),
                      child: Row(children: [
                        Icon(
                          watchCount == 0
                              ? Icons.check_circle_outline
                              : Icons.warning_amber_rounded,
                          color: watchCount == 0
                              ? Colors.white
                              : const Color(0xFFFFC38A),
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            watchCount == 0
                                ? context.t('nothing_to_watch')
                                : context.t(
                                    watchCount == 1
                                        ? 'cow_to_watch_count'
                                        : 'cows_to_watch_count',
                                    {'n': formatNumber(context, watchCount)},
                                  ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: 14),
                  if (d.offline)
                    ..._offline(context, p, d.saved)
                  else
                    ..._online(context, p, d, count, watch),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _online(BuildContext context, Palette p, _HomeData d,
      Map<Appetite?, int> count, List<Cow> watch) {
    return [
      Row(children: [
        Expanded(
          child: _Stat(
                  'nav_animals', '${d.cows.length}', context.t('stat_cows'),
                  onTap: onOpenCows)
              .stagger(1),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Stat('nav_alerts', formatNumber(context, d.unread),
                  context.t('stat_unread'),
                  warning: d.unread > 0, onTap: onOpenAlerts)
              .stagger(2),
        ),
      ]),
      SectionTitle(context.t('appetite_overview')),
      CarteDouce(
        child: Row(children: [
          for (final a in [
            Appetite.decreasing,
            Appetite.stable,
            Appetite.increasing,
            null
          ])
            Expanded(
              child: Column(children: [
                Text(formatNumber(context, count[a] ?? 0),
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: appetiteColors(p, a).$1)),
                const SizedBox(height: 4),
                Text(appetiteLabel(context, a),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.texte2, fontSize: 12)),
              ]),
            ),
        ]),
      ).stagger(3),
      if (d.feeders.isNotEmpty) ...[
        SectionTitle(context.t('feeders')),
        CarteDouce(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const FeedersPage()),
          ),
          child: Row(children: [
            Ico('nav_feeder',
                taille: 30,
                couleur: d.feeders.first.status == 'critical'
                    ? p.danger
                    : d.feeders.first.status == 'low'
                        ? p.alerte
                        : p.succes),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(d.feeders.first.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(
                      '${formatNumber(context, d.feeders.first.levelPct, decimalDigits: 1)}%',
                      style: TextStyle(color: p.texte2)),
                ])),
            const Icon(Icons.chevron_right),
          ]),
        ).stagger(3),
      ],
      SectionTitle(context.t('to_watch')),
      if (watch.isEmpty)
        CarteDouce(
          child: Row(children: [
            Ico('status_resolved', taille: 28, couleur: p.succes),
            const SizedBox(width: 12),
            Expanded(
                child: Text(context.t('nothing_to_watch'),
                    style: TextStyle(color: p.texte2))),
          ]),
        ).stagger(4)
      else
        for (var i = 0; i < watch.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CarteDouce(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CowDetailPage(cow: watch[i])),
              ),
              child: Row(children: [
                const AvatarIco(icon: 'nav_animals', size: 46, warning: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(watch[i].cowId,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                const AppetitePill(Appetite.decreasing),
              ]),
            ).stagger(4 + i),
          ),
    ];
  }

  List<Widget> _offline(
      BuildContext context, Palette p, List<LastMeasure> saved) {
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: p.alerteClair,
            borderRadius: BorderRadius.circular(AppRadius.button)),
        child: Row(children: [
          Ico('status_alert', taille: 22, couleur: p.alerte),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              saved.isEmpty
                  ? context.t('offline_none')
                  : context.t('offline_banner', {
                      'date': formatDateString(context, saved.first.date),
                    }),
              style: TextStyle(color: p.alerte, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < saved.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CarteDouce(
            child: Row(children: [
              AvatarIco(
                  icon: 'nav_animals',
                  size: 46,
                  warning: saved[i].appetite == Appetite.decreasing),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(saved[i].cowId,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(
                        '${context.t('eaten_today')} : ${formatNumber(context, saved[i].consumedG / 1000, decimalDigits: 2)} kg'
                        '${saved[i].lastVisit != null ? ' · ${context.t('last_visit')} ${saved[i].lastVisit}' : ''}',
                        style: TextStyle(color: p.texte2, fontSize: 13),
                      ),
                    ]),
              ),
              AppetitePill(saved[i].appetite),
            ]),
          ).stagger(i),
        ),
    ];
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.value, this.label,
      {this.warning = false, this.onTap});
  final String icon;
  final String value;
  final String label;
  final bool warning;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = warning ? p.alerte : p.primaire;
    return CarteDouce(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: warning ? p.alerteClair : p.primaireClair,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(child: Ico(icon, taille: 23, couleur: color)),
            ),
            const Spacer(),
            Text(value,
                style: TextStyle(
                    fontSize: 30, fontWeight: FontWeight.w800, color: color)),
          ]),
          const SizedBox(height: 8),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.texte2, fontSize: 13.5)),
        ],
      ),
    );
  }
}
