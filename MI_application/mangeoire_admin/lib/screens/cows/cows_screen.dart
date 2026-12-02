import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/cow_service.dart';
import '../../widgets/widgets.dart';
import 'cow_detail_screen.dart';
import 'cow_form_screen.dart';
import '../../widgets/loading.dart';
import '../../native/admin_native.dart';
import 'package:flutter/services.dart';
import 'nfc_scan_screen.dart';

final cowsFilter = ValueNotifier<Appetite?>(null);

class CowRow extends StatelessWidget {
  CowRow(
    this.cow, {
    super.key,
    this.summary,
    this.latestAppetite,
    this.onChanged,
    this.delayMs = 0,
  });

  final Cow cow;
  final DailySummary? summary;
  final Appetite? latestAppetite;
  final VoidCallback? onChanged;
  final int delayMs;

  IconData _trendIcon(Appetite a) => switch (a) {
        Appetite.low => Icons.trending_down_rounded,
        Appetite.normal => Icons.trending_flat_rounded,
        Appetite.high => Icons.trending_up_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final appetite = latestAppetite ?? summary?.appetite;
    final p = context.pal;
    final tint = appetite?.color ?? p.primary;
    return AppCard(
      delayMs: delayMs,
      padding: EdgeInsets.zero,
      onTap: () async {
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => CowDetailScreen(cowId: cow.id),
          ),
        );
        onChanged?.call();
      },
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Row(
              children: [
                CowAvatar(cow, size: 52),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cow.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: p.textDark,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        cow.breed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.textGrey),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                if (appetite != null)
                  Pill(appetite.label, appetite.color,
                      icon: _trendIcon(appetite))
                else
                  Icon(Icons.chevron_right_rounded, color: p.textGrey),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: appetite == null ? null : tint.withAlpha(20),
              border: appetite == null
                  ? Border(top: BorderSide(color: p.line))
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: _InfoChip(Icons.category_outlined, cow.type.label),
                ),
                Expanded(
                  flex: 3,
                  child: _InfoChip(Icons.monitor_weight_outlined,
                      '${cow.weightKg.toStringAsFixed(1)} kg'),
                ),
                Expanded(
                  flex: 2,
                  child: _InfoChip(Icons.cake_outlined, '${cow.ageMonths} mo'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  _InfoChip(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 15, color: context.pal.textGrey),
          SizedBox(width: 5),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: context.pal.textDark,
                ),
              ),
            ),
          ),
        ],
      );
}

class _CowEntry {
  _CowEntry(this.cow, this.appetite);

  final Cow cow;
  final Appetite? appetite;
}

class CowsScreen extends StatefulWidget {
  CowsScreen({super.key});

  @override
  State<CowsScreen> createState() => _CowsScreenState();
}

class _CowsScreenState extends State<CowsScreen> {
  final _service = CowService.instance;
  final _searchController = TextEditingController();
  List<_CowEntry> _entries = [];
  CowType? _typeFilter;
  String _query = '';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait<Object>([
        _service.listProfiles(),
        _service.homeAppetite(),
      ]);
      final cows = results[0] as List<Cow>;
      final appetite =
          (results[1] as HomeAppetiteResponse).appetiteByInternalId;
      final entries = [
        for (final cow in cows) _CowEntry(cow, appetite[cow.internalId]),
      ];
      try {
        await AdminNative.updateWidget(
          cows: cows.length,
          alerts: entries.where((entry) => entry.appetite == Appetite.low).length,
        );
      } on PlatformException {
        // The widget channel is available on Android only.
      } on MissingPluginException {
        // Keep other platforms unchanged.
      }
      if (!mounted) return;
      setState(() {
        _entries = List.unmodifiable(entries);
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

  List<_CowEntry> _filteredEntries(Appetite? appetiteFilter) {
    final query = _query.trim().toLowerCase();
    return _entries.where((entry) {
      final cow = entry.cow;
      final matchesQuery = query.isEmpty ||
          cow.id.toLowerCase().contains(query) ||
          cow.breed.toLowerCase().contains(query) ||
          cow.type.name.toLowerCase().contains(query);
      final matchesType = _typeFilter == null || cow.type == _typeFilter;
      final matchesAppetite =
          appetiteFilter == null || entry.appetite == appetiteFilter;
      return matchesQuery && matchesType && matchesAppetite;
    }).toList(growable: false);
  }

  Future<void> _openForm() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CowFormScreen()),
    );
    if (saved == true) await _refresh();
  }

  Future<void> _scanCowNfc() async {
    try {
      final uid = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const NfcScanScreen()),
      );
      if (uid == null || !mounted) return;
      final cow = await _service.findCowByNfcUid(uid);
      if (!mounted) return;
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => CowDetailScreen(cowId: cow.id)),
      );
      _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.statusCode == 404
            ? 'Aucune vache associée à ce tag NFC.'
            : error.message)),
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      final message = error.code == 'NFC_DESACTIVE'
          ? 'Active le NFC dans les paramètres du téléphone.'
          : 'Impossible de lire le tag NFC. Réessaie.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } on MissingPluginException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Le scan NFC est disponible sur Android.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(AppStrings.cowsTitle),
        ),
        body: ValueListenableBuilder<Appetite?>(
          valueListenable: cowsFilter,
          builder: (context, appetiteFilter, _) {
            final entries = _filteredEntries(appetiteFilter);
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: AppStrings.cowSearchHint,
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Scanner une boucle NFC',
                        onPressed: _scanCowNfc,
                        icon: Icon(Icons.nfc_rounded),
                      ),
                      SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size(0, 44),
                          padding: EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onPressed: () => _showFilters(appetiteFilter),
                        icon: Icon(Icons.tune_rounded),
                        label: Text(
                            _typeFilter == null && appetiteFilter == null
                                ? tr('Filters')
                                : tr('Filters applied')),
                      ),
                      Spacer(),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: Size(0, 44),
                          padding: EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onPressed: _openForm,
                        icon: Icon(Icons.add_rounded, size: 20),
                        label: Text(AppStrings.addCow),
                      ),
                    ],
                  ),
                  SizedBox(height: 14),
                  if (_loading)
                    SkeletonList()
                  else if (_error != null)
                    _MessageState(
                      message: _error!,
                      action: TextButton(
                        onPressed: () => _refresh(),
                        child: Text(AppStrings.retry),
                      ),
                    )
                  else if (_entries.isEmpty)
                    _MessageState(message: AppStrings.cowEmpty)
                  else if (entries.isEmpty)
                    _MessageState(message: AppStrings.cowNoResults)
                  else
                    for (var i = 0; i < entries.length; i++) ...[
                      CowRow(
                        entries[i].cow,
                        latestAppetite: entries[i].appetite,
                        delayMs: (i < 8 ? i : 8) * 45,
                        onChanged: () => _refresh(),
                      ),
                      SizedBox(height: 12),
                    ],
                ],
              ),
            );
          },
        ),
      );

  Future<void> _showFilters(Appetite? appetiteFilter) async {
    var selectedAppetite = appetiteFilter;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
          builder: (context, refreshSheet) => Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 30),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Filter cows'),
                          style: Theme.of(context).textTheme.titleLarge),
                      SizedBox(height: 14),
                      Text(tr('Type')),
                      Wrap(spacing: 8, children: [
                        ChoiceChip(
                            label: Text(tr('All types')),
                            selected: _typeFilter == null,
                            onSelected: (_) {
                              setState(() => _typeFilter = null);
                              refreshSheet(() {});
                            }),
                        for (final type in CowType.values)
                          ChoiceChip(
                              label: Text(type.label),
                              selected: _typeFilter == type,
                              onSelected: (_) {
                                setState(() => _typeFilter = type);
                                refreshSheet(() {});
                              }),
                      ]),
                      SizedBox(height: 8),
                      Text(tr('Appetite')),
                      Wrap(spacing: 8, children: [
                        ChoiceChip(
                            label: Text(tr('All')),
                            selected: selectedAppetite == null,
                            onSelected: (_) {
                              selectedAppetite = null;
                              cowsFilter.value = null;
                              refreshSheet(() {});
                            }),
                        for (final appetite in Appetite.values)
                          ChoiceChip(
                              label: Text(appetite.label),
                              selected: selectedAppetite == appetite,
                              onSelected: (_) {
                                selectedAppetite = appetite;
                                cowsFilter.value = appetite;
                                refreshSheet(() {});
                              }),
                      ]),
                      SizedBox(height: 12),
                      FilledButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: Text(tr('Done'))),
                    ]),
              )),
    );
  }
}

class _MessageState extends StatelessWidget {
  _MessageState({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.pal.textGrey),
            ),
            if (action != null) action!,
          ],
        ),
      );
}
