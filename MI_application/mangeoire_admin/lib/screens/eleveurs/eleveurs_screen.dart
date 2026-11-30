import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/eleveur_service.dart';
import '../../widgets/widgets.dart';
import '../invites/invite_screen.dart';
import 'eleveur_detail_screen.dart';
import '../../widgets/loading.dart';

class EleveursScreen extends StatefulWidget {
  EleveursScreen({super.key});

  @override
  State<EleveursScreen> createState() => _EleveursScreenState();
}

class _EleveursScreenState extends State<EleveursScreen> {
  List<EleveurRecord>? _eleveurs;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEleveurs();
  }

  Future<void> _loadEleveurs() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final eleveurs = await EleveurService.instance.listEleveurs();
      if (mounted) setState(() => _eleveurs = eleveurs);
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openDetail(EleveurRecord eleveur) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => EleveurDetailScreen(eleveurId: eleveur.id),
      ),
    );
    if (mounted && deleted == true) await _loadEleveurs();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Farmers'))),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: context.pal.primary,
          foregroundColor: context.onPrimary,
          icon: Icon(Icons.qr_code_2_rounded),
          label: Text(
            tr('Invite farmer'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => InviteScreen(),
            ),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: _loadEleveurs,
          child: _isLoading && _eleveurs == null
              ? ListView(
                  physics: AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 100),
                  children: [SkeletonList()],
                )
              : ListView(
                  physics: AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 100),
                  children: [
                    if (_errorMessage != null)
                      Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.pal.warn),
                            ),
                            SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _loadEleveurs,
                              child: Text(tr('Retry')),
                            ),
                          ],
                        ),
                      )
                    else if (_eleveurs?.isEmpty ?? false)
                      Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(
                          child: Text(
                            tr('No farmers yet.'),
                            style: TextStyle(color: context.pal.textGrey),
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < (_eleveurs ?? []).length; i++)
                        Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: _EleveurRow(
                            eleveur: _eleveurs![i],
                            delayMs: (i < 8 ? i : 8) * 45,
                            onTap: () => _openDetail(_eleveurs![i]),
                          ),
                        ),
                  ],
                ),
        ),
      );
}

class _EleveurRow extends StatelessWidget {
  _EleveurRow({
    required this.eleveur,
    required this.onTap,
    this.delayMs = 0,
  });

  final EleveurRecord eleveur;
  final VoidCallback onTap;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      delayMs: delayMs,
      onTap: onTap,
      padding: EdgeInsets.all(14),
      child: Row(
        children: [
          PersonAvatar(eleveur.name, size: 50),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eleveur.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.event_outlined, size: 14, color: p.textGrey),
                    SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        tr('Member since {date}', {
                          'date': eleveur.joinedDate,
                        }),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.textGrey),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.chevron_right_rounded, color: p.primary),
          ),
        ],
      ),
    );
  }
}
