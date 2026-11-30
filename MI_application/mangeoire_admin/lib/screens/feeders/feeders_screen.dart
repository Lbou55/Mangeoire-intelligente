import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/feeder_visual.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class Feeder {
  Feeder({
    required this.id,
    required this.name,
    required this.capacity,
    required this.quantity,
    required this.online,
    required this.visits,
    required this.cows,
    this.lastRefill,
    this.cowId,
  });

  final String id;
  final String name;
  final double capacity;
  final double quantity;
  final bool online;
  final int visits;
  final int cows;
  final DateTime? lastRefill;

  /// Vache actuellement à la mangeoire, si l'API l'indique.
  final String? cowId;

  factory Feeder.fromJson(Map<String, dynamic> json) => Feeder(
        id: json['id'] as String,
        name: json['name'] as String,
        capacity: (json['capacity_g'] as num).toDouble(),
        quantity: (json['current_quantity_g'] as num).toDouble(),
        online: json['online'] == true,
        visits: (json['visits_today'] as num?)?.toInt() ?? 0,
        cows: (json['cows_today'] as num?)?.toInt() ?? 0,
        lastRefill: json['last_refill_at'] == null
            ? null
            : DateTime.tryParse(json['last_refill_at'].toString()),
        cowId: _cowOf(json),
      );

  static String? _cowOf(Map<String, dynamic> json) {
    final value = json['current_cow_id'] ?? json['current_cow'];
    if (value == null) return null;
    if (value is Map) {
      final id = value['cow_id'] ?? value['id'];
      return id?.toString();
    }
    final text = value.toString();
    return text.isEmpty ? null : text;
  }
}

class FeedersScreen extends StatefulWidget {
  FeedersScreen({super.key});

  @override
  State<FeedersScreen> createState() => _FeedersScreenState();
}

class _FeedersScreenState extends State<FeedersScreen> {
  List<Feeder> _feeders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await ApiClient.instance.get<List<dynamic>>('/feeders');
      final feeders = rows
          .map((row) => Feeder.fromJson(Map<String, dynamic>.from(row as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _feeders = feeders;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } on FormatException {
      if (mounted) {
        setState(() {
          _error = 'Invalid feeder response from server.';
          _loading = false;
        });
      }
    }
  }

  String _dateTime(DateTime value) {
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _addFood(Feeder f) async {
    final grams = await showAppDialog<int>(
      context,
      builder: (context) => _AddFoodDialog(feeder: f),
    );
    if (grams == null || !mounted) return;
    final newTotal = (f.quantity + grams) / 1000;
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.add,
      title: tr('Add available food?'),
      message: tr(
        '{amount} kg of feed will be added to this feeder. The new level will be {level} kg.',
        {
          'amount': (grams / 1000).toStringAsFixed(1),
          'level': newTotal.toStringAsFixed(1),
        },
      ),
      detail: f.name,
      confirmLabel: tr('Add food'),
    );
    if (!ok || !mounted) return;
    try {
      await ApiClient.instance.post<Object?>(
        '/feeders/${Uri.encodeComponent(f.id)}/refill',
        body: {'quantity_g': grams},
      );
      _toast(tr('Food added to {name}.', {'name': f.name}));
      await _load();
    } on ApiException catch (e) {
      _toast(e.isNetworkError ? tr('Unable to connect to the server.') : e.message);
    }
  }

  Future<void> _showDetails(Feeder f) async {
    final action = await showAppDialog<String>(
      context,
      builder: (context) => _FeederDetailsDialog(
        feeder: f,
        lastRefill: f.lastRefill == null ? '—' : _dateTime(f.lastRefill!),
      ),
    );
    if (action == 'add' && mounted) await _addFood(f);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Feeders'))),
        body: RefreshIndicator(
          onRefresh: _load,
          child: _loading
              ? ListView(
                  physics: AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [SkeletonList(count: 4, itemHeight: 120)],
                )
              : _error != null
                  ? ListView(children: [
                      SizedBox(height: 120),
                      Center(child: Text(_error!)),
                      Center(
                        child: TextButton(
                          onPressed: _load,
                          child: Text(tr('Retry')),
                        ),
                      ),
                    ])
                  : _feeders.isEmpty
                      ? ListView(children: [
                          SizedBox(height: 120),
                          Center(child: Text(tr('No feeders yet.'))),
                        ])
                      : ListView.builder(
                          physics: AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
                          itemCount: _feeders.length,
                          itemBuilder: (context, index) {
                            final f = _feeders[index];
                            final ratio = f.capacity <= 0
                                ? 0.0
                                : (f.quantity / f.capacity).clamp(0.0, 1.0);
                            return Padding(
                              padding: EdgeInsets.only(bottom: 14),
                              child: AppCard(
                                delayMs: (index < 6 ? index : 6) * 60,
                                padding: EdgeInsets.all(12),
                                child: Column(
                                  children: [
                                    FeederVisual(
                                      ratio: ratio,
                                      online: f.online,
                                      quantityKg: f.quantity / 1000,
                                      capacityKg: f.capacity / 1000,
                                      cowId: f.cowId,
                                    ),
                                    SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            f.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w700,
                                              color: context.pal.textDark,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 10),
                                        FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: Size(0, 42),
                                            padding: EdgeInsets.symmetric(
                                                horizontal: 16),
                                            backgroundColor:
                                                context.pal.primarySoft,
                                            foregroundColor: context.pal.primary,
                                          ),
                                          onPressed: () => _showDetails(f),
                                          icon: Icon(
                                              Icons.info_outline_rounded,
                                              size: 19),
                                          label: Text(tr('Details')),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      );
}

/// Popup avec tous les détails d'une mangeoire.
class _FeederDetailsDialog extends StatelessWidget {
  _FeederDetailsDialog({required this.feeder, required this.lastRefill});

  final Feeder feeder;
  final String lastRefill;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final f = feeder;
    final ratio =
        f.capacity <= 0 ? 0.0 : (f.quantity / f.capacity).clamp(0.0, 1.0);
    final statusColor = f.online ? Color(0xFF2E9E5B) : kNotifRed;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(maxWidth: 380),
          margin: EdgeInsets.symmetric(horizontal: 24),
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppRadius.dialog),
            border: Border.all(color: p.line),
            boxShadow: [
              BoxShadow(
                color: p.primary.withAlpha(36),
                blurRadius: 30,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.button),
                      ),
                      child: Icon(Icons.sensors_rounded, color: p.primary),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        f.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: p.textDark,
                        ),
                      ),
                    ),
                    Pill(f.online ? tr('Online') : tr('Offline'), statusColor),
                  ],
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('Feed level'),
                        style: TextStyle(fontSize: 13, color: p.textGrey),
                      ),
                    ),
                    Text(
                      '${(ratio * 100).round()}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.textDark,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio),
                  duration: Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(8),
                    color: ratio < 0.15 ? p.warn : p.accent,
                    backgroundColor: p.line,
                  ),
                ),
                SizedBox(height: 14),
                Divider(height: 1, color: p.line),
                _row(context, Icons.scale_outlined, tr('Feed available'),
                    '${(f.quantity / 1000).toStringAsFixed(1)} kg'),
                _row(context, Icons.inventory_2_outlined, tr('Capacity'),
                    '${(f.capacity / 1000).toStringAsFixed(1)} kg'),
                _row(context, Icons.repeat_rounded, tr('Visits today'), '${f.visits}'),
                _row(context, Icons.pets_outlined, tr('Cows today'), '${f.cows}'),
                if (f.cowId != null)
                  _row(context, Icons.place_outlined, tr('Cow at feeder'), f.cowId!),
                _row(context, Icons.event_available_outlined, tr('Last refill'),
                    lastRefill),
                _row(context, Icons.tag_rounded, tr('Feeder ID'), f.id,
                    last: true),
                SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: Text(tr('Close')),
                      ),
                    ),
                    if (f.capacity > f.quantity) ...[
                      SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(48),
                          ),
                          onPressed: () => Navigator.pop(context, 'add'),
                          icon: Icon(Icons.add_rounded, size: 20),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tr('Add food'), maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String value,
      {bool last = false}) {
    final p = context.pal;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.textGrey),
          SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: Text(label, style: TextStyle(fontSize: 13.5, color: p.textGrey)),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: p.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saisie de la quantité d'aliment à ajouter (en kg).
class _AddFoodDialog extends StatefulWidget {
  _AddFoodDialog({required this.feeder});

  final Feeder feeder;

  @override
  State<_AddFoodDialog> createState() => _AddFoodDialogState();
}

class _AddFoodDialogState extends State<_AddFoodDialog> {
  final _controller = TextEditingController();
  String? _error;

  double get _freeKg =>
      ((widget.feeder.capacity - widget.feeder.quantity) / 1000)
          .clamp(0.0, double.infinity);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final kg = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (kg == null || kg <= 0) {
      setState(() => _error = tr('Enter a quantity greater than 0.'));
      return;
    }
    if (kg > _freeKg + 0.0001) {
      setState(() => _error =
          tr('Only {amount} kg of space is left in this feeder.', {
        'amount': _freeKg.toStringAsFixed(1),
      }));
      return;
    }
    Navigator.pop(context, (kg * 1000).round());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(maxWidth: 360),
            margin: EdgeInsets.symmetric(horizontal: 24),
            padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.dialog),
              border: Border.all(color: p.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.button),
                      ),
                      child: Icon(Icons.add_rounded, color: p.primary),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('Add available food'),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: p.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Text(
                  '${widget.feeder.name} · space left: ${_freeKg.toStringAsFixed(1)} kg',
                  style: TextStyle(fontSize: 12.5, color: p.textGrey),
                ),
                SizedBox(height: 14),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType:
                      TextInputType.numberWithOptions(decimal: true),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: tr('Quantity (kg)'),
                    errorText: _error,
                    prefixIcon: Icon(Icons.scale_outlined),
                  ),
                ),
                SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: Text(tr('Cancel')),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: Size.fromHeight(48),
                        ),
                        onPressed: _submit,
                        child: Text(tr('Add')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
