import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/invite_service.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _service = InviteService.instance;
  final Set<String> _revokingIds = {};
  Invite? _currentInvite;
  List<InviteRecord> _invites = [];
  Timer? _countdownTimer;
  bool _isInitialLoading = true;
  bool _isCreating = false;
  bool _isLoadingInvites = false;
  String? _currentInviteError;
  String? _inviteListError;
  String? _revokeError;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted) setState(() {});
      },
    );
    _loadInitialData();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait<void>([_createInvite(), _loadInvites()]);
    if (mounted) setState(() => _isInitialLoading = false);
  }

  Future<void> _createInvite() async {
    setState(() {
      _isCreating = true;
      _currentInviteError = null;
    });
    try {
      final invite = await _service.createInvite();
      if (mounted) setState(() => _currentInvite = invite);
    } on ApiException catch (error) {
      if (mounted) setState(() => _currentInviteError = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _currentInviteError = error.message);
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _loadInvites() async {
    setState(() {
      _isLoadingInvites = true;
      _inviteListError = null;
    });
    try {
      final invites = await _service.listInvites();
      if (mounted) setState(() => _invites = invites);
    } on ApiException catch (error) {
      if (mounted) setState(() => _inviteListError = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _inviteListError = error.message);
    } finally {
      if (mounted) setState(() => _isLoadingInvites = false);
    }
  }

  Future<void> _newInvitation() async {
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.add,
      title: 'Create a new invitation?',
      message:
          'A new invitation code will be generated so a farmer can join your farm.',
      confirmLabel: 'Create',
    );
    if (!ok || !mounted) return;
    await _createInvite();
    await _loadInvites();
  }

  Future<void> _revokeInvite(InviteRecord invite) async {
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.delete,
      title: 'Revoke this invitation?',
      message:
          'This invitation will stop working and nobody will be able to join with it.',
      detail: 'Created ${_formatDate(invite.createdAt)}',
      confirmLabel: 'Revoke',
    );
    if (!ok || !mounted) return;
    setState(() {
      _revokingIds.add(invite.id);
      _revokeError = null;
    });
    try {
      await _service.revokeInvite(invite.id);
      if (_currentInvite?.id == invite.id && mounted) {
        setState(() => _currentInvite = null);
      }
      await _loadInvites();
    } on ApiException catch (error) {
      if (mounted) setState(() => _revokeError = error.message);
    } finally {
      if (mounted) {
        setState(() => _revokingIds.remove(invite.id));
      }
    }
  }

  String _formatDate(DateTime value) {
    final date = value.toLocal();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} $hour:$minute';
  }

  String _countdown(DateTime expiresAt) {
    final remaining = expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) return 'Expired';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    final hh = hours.toString().padLeft(2, '0');
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  Color _statusColor(String status) => switch (status) {
        'active' => context.pal.accent,
        'used' => context.pal.textGrey,
        'expired' => context.pal.warn,
        _ => context.pal.amber,
      };

  @override
  Widget build(BuildContext context) {
    final currentInvite = _currentInvite;
    return Scaffold(
      appBar: AppBar(title: const Text('Invite farmer')),
      body: RefreshIndicator(
        onRefresh: _loadInvites,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            if (_isInitialLoading && currentInvite == null)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: AppLoader(compact: true),
              )
            else if (currentInvite != null) ...[
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      'Invitation',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: context.pal.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Single use. Share it only in person.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: context.pal.warn,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    QrImageView(
                      data: currentInvite.qrPayload,
                      version: QrVersions.auto,
                      size: 220,
                      backgroundColor: Colors.white,
                      eyeStyle: QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AppPalette.light.primary,
                      ),
                      dataModuleStyle: QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppPalette.light.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      currentInvite.expiresAt.isBefore(DateTime.now())
                          ? 'Expired'
                          : 'Expires in ${_countdown(currentInvite.expiresAt)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.pal.textDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_currentInviteError != null)
                Text(
                  _currentInviteError!,
                  style: TextStyle(color: context.pal.warn),
                ),
              FilledButton(
                onPressed: _isCreating ? null : _newInvitation,
                child: _isCreating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('New invitation'),
              ),
            ] else ...[
              if (_currentInviteError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _currentInviteError!,
                    style: TextStyle(color: context.pal.warn),
                  ),
                ),
              FilledButton(
                onPressed: _isCreating ? null : _newInvitation,
                child: _isCreating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('New invitation'),
              ),
            ],
            const SizedBox(height: 24),
            Text(
              'Invitations',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.pal.textDark,
              ),
            ),
            const SizedBox(height: 10),
            if (_inviteListError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _inviteListError!,
                  style: TextStyle(color: context.pal.warn),
                ),
              ),
            if (_isLoadingInvites && _invites.isEmpty)
              const SkeletonList(count: 3, itemHeight: 64)
            else if (_invites.isEmpty && _inviteListError == null)
              AppCard(
                child: Text(
                  'No invitations yet.',
                  style: TextStyle(color: context.pal.textGrey),
                ),
              ),
            if (_revokeError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _revokeError!,
                  style: TextStyle(color: context.pal.warn),
                ),
              ),
            for (final invite in _invites) ...[
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Created ${_formatDate(invite.createdAt)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.pal.textDark,
                            ),
                          ),
                        ),
                        Pill(invite.status, _statusColor(invite.status)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Expires ${_formatDate(invite.expiresAt)}',
                      style: TextStyle(color: context.pal.textGrey),
                    ),
                    if (invite.usedByName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Used by ${invite.usedByName}',
                        style: TextStyle(color: context.pal.textGrey),
                      ),
                    ],
                    if (invite.status == 'active') ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _revokingIds.contains(invite.id)
                              ? null
                              : () => _revokeInvite(invite),
                          child: _revokingIds.contains(invite.id)
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text('Revoke', style: TextStyle(color: context.pal.danger)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
