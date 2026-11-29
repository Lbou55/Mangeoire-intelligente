import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/eleveur_service.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class EleveurDetailScreen extends StatefulWidget {
  const EleveurDetailScreen({super.key, required this.eleveurId});

  final String eleveurId;

  @override
  State<EleveurDetailScreen> createState() => _EleveurDetailScreenState();
}

class _EleveurDetailScreenState extends State<EleveurDetailScreen> {
  EleveurRecord? _eleveur;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadEleveur();
  }

  Future<void> _loadEleveur() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final eleveurs = await EleveurService.instance.listEleveurs();
      final matches = eleveurs.where((e) => e.id == widget.eleveurId);
      if (mounted) {
        setState(() {
          _eleveur = matches.isEmpty ? null : matches.first;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _confirmDelete(String name) => showConfirmDialog(
        context,
        kind: ConfirmKind.delete,
        title: 'Remove $name?',
        message:
            '$name will lose access to the app. This action cannot be undone.',
        detail: name,
        confirmLabel: 'Remove',
      );

  Future<void> _deleteEleveur() async {
    final eleveur = _eleveur;
    if (eleveur == null || _isDeleting) return;
    if (!await _confirmDelete(eleveur.name) || !mounted) return;

    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });
    try {
      await EleveurService.instance.deleteEleveur(eleveur.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_eleveur?.name ?? 'Farmer')),
        body: RefreshIndicator(
          onRefresh: _loadEleveur,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              if (_isLoading && _eleveur == null)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: AppLoader(),
                )
              else if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.pal.warn),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _loadEleveur,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_eleveur == null)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Farmer not found.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.pal.textGrey),
                  ),
                )
              else ...[
                AppCard(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        PersonAvatar(_eleveur!.name, size: 84),
                        const SizedBox(height: 14),
                        Text(
                          _eleveur!.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: context.pal.textDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Pill(
                          'Member since ${_eleveur!.joinedDate}',
                          context.pal.primary,
                          icon: Icons.event_outlined,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: context.pal.danger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _isDeleting ? null : _deleteEleveur,
                  icon: _isDeleting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.person_remove_outlined, size: 20),
                  label: const Text('Remove farmer'),
                ),
              ],
            ],
          ),
        ),
      );
}
