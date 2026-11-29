import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../widgets/widgets.dart';
import 'sa_common.dart';

/// Changement volontaire du mot de passe (depuis l'onglet Profil).
class SaChangePasswordScreen extends StatefulWidget {
  const SaChangePasswordScreen({super.key});

  @override
  State<SaChangePasswordScreen> createState() => _SaChangePasswordScreenState();
}

class _SaChangePasswordScreenState extends State<SaChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // handleAuthErrors: false -> un mauvais mot de passe actuel (401) ne
      // doit pas déconnecter la session.
      await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/change-password',
        handleAuthErrors: false,
        body: {
          'current_password': _current.text,
          'new_password': _new.text,
        },
      );
      if (!mounted) return;
      saSnack(context, saT('pwd_changed'));
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.statusCode == 401
              ? saT('pwd_wrong')
              : saErrorText(error);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      );

  @override
  Widget build(BuildContext context) => SaLocalized(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(saT('change_pwd'))),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                AppCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _current,
                          obscureText: _obscure,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v ?? '').isEmpty
                              ? saT('pwd_current_required')
                              : null,
                          decoration: _decoration(saT('pwd_current')),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _new,
                          obscureText: _obscure,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                              (v ?? '').length < 8 ? saT('v_password') : null,
                          decoration: _decoration(saT('pwd_new')),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirm,
                          obscureText: _obscure,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (v) =>
                              v != _new.text ? saT('pwd_mismatch') : null,
                          decoration: _decoration(saT('pwd_confirm')),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              _error!,
                              style: TextStyle(color: context.pal.warn),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          child: _loading
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: context.onPrimary,
                                  ),
                                )
                              : Text(saT('save')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
