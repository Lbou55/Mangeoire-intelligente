import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../native/admin_native.dart';

/// Native Android NFC scan with the same approach-the-tag prompt as the farmer app.
class NfcScanScreen extends StatefulWidget {
  const NfcScanScreen({super.key});

  @override
  State<NfcScanScreen> createState() => _NfcScanScreenState();
}

class _NfcScanScreenState extends State<NfcScanScreen>
    with SingleTickerProviderStateMixin {
  bool _scanning = false;
  String? _error;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    if (_scanning) unawaited(AdminNative.cancelNfc());
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() { _scanning = true; _error = null; });
    try {
      final uid = await AdminNative.scanNfc();
      if (!mounted) return;
      if (uid == null) {
        setState(() => _error = 'Lecture annulée. Réessaie quand tu es prêt.');
      } else {
        Navigator.pop<String>(context, uid);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'NFC_ABSENT' => 'Ce téléphone ne prend pas en charge le NFC.',
        'NFC_DESACTIVE' => 'Le NFC est désactivé. Active-le dans les paramètres.',
        'DELAI_DEPASSE' => 'Délai dépassé. Approche le tag et réessaie.',
        'DEJA_EN_COURS' => 'Un scan NFC est déjà en cours.',
        _ => 'Impossible de lire le tag NFC. Réessaie.',
      });
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'Le scan NFC est disponible sur Android.');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await AdminNative.openNfcSettings();
    } on PlatformException {
      if (mounted) setState(() => _error = 'Impossible d’ouvrir les paramètres NFC.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner le tag NFC')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              SizedBox(
                width: 260,
                height: 260,
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, __) => CustomPaint(
                    painter: _NfcPulsePainter(_pulse.value, primary),
                    child: Center(
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
                        child: const Icon(Icons.nfc_rounded, color: Colors.white, size: 54),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'Approchez le tag NFC du téléphone',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, height: 1.35, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                _error ?? 'Gardez la boucle près du dos du téléphone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _error == null ? Colors.grey.shade700 : Colors.red.shade700),
              ),
              const Spacer(),
              if (_error != null) ...[
                FilledButton.icon(onPressed: _scan, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
                if (_error!.contains('désactivé'))
                  TextButton(onPressed: _openSettings, child: const Text('Paramètres NFC')),
              ] else if (_scanning)
                const Text('En attente du tag…', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _NfcPulsePainter extends CustomPainter {
  _NfcPulsePainter(this.progress, this.color);
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 3; i++) {
      final phase = (progress + i / 3) % 1;
      final radius = 54 + phase * 78;
      final paint = Paint()
        ..color = color.withAlpha(((1 - phase) * 65).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NfcPulsePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
