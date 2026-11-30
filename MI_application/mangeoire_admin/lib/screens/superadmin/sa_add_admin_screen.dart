import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/superadmin_service.dart';
import '../../widgets/plan_picker.dart';
import '../../widgets/widgets.dart';
import 'sa_common.dart';

/// Formulaire « Ajouter un admin » : le serveur crée le compte en attente et
/// envoie le lien d'activation par e-mail.
class SaAddAdminScreen extends StatefulWidget {
  SaAddAdminScreen({super.key});

  @override
  State<SaAddAdminScreen> createState() => _SaAddAdminScreenState();
}

class _SaAddAdminScreenState extends State<SaAddAdminScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  late final _password = TextEditingController(text: saRandomPassword());

  bool _obscure = false;
  bool _loading = false;
  String _planCode = 'basic';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateName(String? value) =>
      (value ?? '').trim().length < 2 ? saT('v_name') : null;

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? null
        : saT('v_email');
  }

  String? _validatePassword(String? value) =>
      (value ?? '').length < 8 ? saT('v_password') : null;

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final email = _email.text.trim();
    try {
      final result = await SuperadminService.instance.createAdmin(
        name: _name.text.trim(),
        email: email,
        phone: _phone.text.trim(),
        password: _password.text,
        planCode: _planCode,
      );
      if (!mounted) return;
      final url = result['accept_url'];
      if (result['email_sent'] != true && url is String) {
        // Pas d'e-mail configuré / envoi échoué : on donne le lien à transmettre.
        await saShowSecretDialog(
          context,
          title: saT('admin_created'),
          message: saT('email_not_sent'),
          secret: url,
        );
      } else {
        saSnack(context, saT('email_sent_to', {'e': email}));
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = saErrorText(error));
    } on FormatException {
      if (mounted) setState(() => _error = saT('unknown_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SaLocalized(builder: _buildBody);

  Widget _buildBody(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: Text(saT('new_admin'))),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text(
              saT('new_admin_hint'),
              style: TextStyle(fontSize: 13, height: 1.5, color: p.textGrey),
            ),
            SizedBox(height: 16),
            AppCard(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: _validateName,
                      decoration: InputDecoration(
                        labelText: saT('f_name'),
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      textInputAction: TextInputAction.next,
                      validator: _validateEmail,
                      decoration: InputDecoration(
                        labelText: saT('f_email'),
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: saT('f_phone'),
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      textDirection: TextDirection.ltr,
                      textInputAction: TextInputAction.done,
                      validator: _validatePassword,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: saT('f_password'),
                        prefixIcon: Icon(Icons.lock_outline),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: saT('generate'),
                              icon: Icon(Icons.casino_outlined),
                              onPressed: () => setState(() {
                                _password.text = saRandomPassword();
                              }),
                            ),
                            IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 12),
                    PlanField(
                      initialCode: _planCode,
                      onChanged: (code) => setState(() => _planCode = code),
                    ),
                    if (_error != null) ...[
                      SizedBox(height: 14),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(_error!, style: TextStyle(color: p.warn)),
                      ),
                    ],
                    SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _loading ? null : _submit,
                      icon: _loading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: context.onPrimary,
                              ),
                            )
                          : Icon(Icons.person_add_alt_1_rounded, size: 20),
                      label: Text(
                        _loading ? saT('creating') : saT('create_admin'),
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
}
