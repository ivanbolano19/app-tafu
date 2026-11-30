// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../widgets/tafu_widgets.dart';

class AccessView extends StatefulWidget {
  final bool initialRegister;
  final bool busy;
  final Future<void> Function({
    required bool register,
    required String name,
    required String slug,
    required String email,
    required String password,
  }) onSubmit;

  const AccessView({
    super.key,
    required this.initialRegister,
    required this.busy,
    required this.onSubmit,
  });

  @override
  State<AccessView> createState() => _AccessViewState();
}

class _AccessViewState extends State<AccessView> {
  final _formKey = GlobalKey<FormState>();
  late bool _register;
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _register = widget.initialRegister;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String get _computedSlug =>
      slugify(_slugCtrl.text.isNotEmpty ? _slugCtrl.text : _nameCtrl.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: TafuCard(
          padding: const EdgeInsets.all(26),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  _register ? Icons.storefront_outlined : Icons.lock_outline,
                  size: 32,
                  color: TafuColors.green,
                ),
                const SizedBox(height: 10),
                Text(
                  _register ? 'Registra tu restaurante' : 'Panel del restaurante',
                  style: TafuTheme.serif(30),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                if (_register) ...[
                  TextFormField(
                    controller: _nameCtrl,
                    maxLength: 80,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Nombre del restaurante',
                      counterText: '',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Escribe el nombre del restaurante.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _slugCtrl,
                    maxLength: 65,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Nombre para el enlace',
                      hintText: _computedSlug.isNotEmpty ? _computedSlug : 'mi-restaurante',
                      counterText: '',
                    ),
                  ),
                  if (_computedSlug.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '/carta/$_computedSlug',
                      style: const TextStyle(color: TafuColors.muted, fontSize: 13.5),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  maxLength: 160,
                  decoration: const InputDecoration(labelText: 'Correo', counterText: ''),
                  validator: (v) =>
                      (v == null || !isValidEmail(v)) ? 'Escribe un correo válido.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: true,
                  maxLength: 128,
                  decoration: const InputDecoration(labelText: 'Contraseña', counterText: ''),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Escribe tu contraseña.';
                    if (_register && v.length < 10) return 'Usa al menos 10 caracteres.';
                    return null;
                  },
                ),
                if (_register) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Usa al menos 10 caracteres.',
                    style: TextStyle(color: TafuColors.muted, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: widget.busy
                      ? null
                      : () {
                          if (!(_formKey.currentState?.validate() ?? false)) return;
                          widget.onSubmit(
                            register: _register,
                            name: _nameCtrl.text,
                            slug: _computedSlug,
                            email: _emailCtrl.text,
                            password: _passCtrl.text,
                          );
                        },
                  child: Text(_register ? 'Crear restaurante' : 'Entrar'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: widget.busy ? null : () => setState(() => _register = !_register),
                  child: Text(
                    _register ? 'Ya tengo una cuenta' : 'Registrar mi restaurante',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
