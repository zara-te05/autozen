import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/sesion.dart';
import '../utils/app_theme.dart';
import '../utils/validaciones.dart';

/// Diálogo para que el usuario cambie su propia contraseña.
/// Con [obligatorio] no se puede cerrar (contraseña temporal que puso el Admin o un jefe):
/// solo cambiarla o cerrar sesión con [alCerrarSesion].
/// Devuelve true si la contraseña se cambió.
Future<bool> mostrarCambioPassword(BuildContext context, {bool obligatorio = false, VoidCallback? alCerrarSesion}) async {
  final cambiada = await showDialog<bool>(
    context: context,
    barrierDismissible: !obligatorio,
    builder: (ctx) => PopScope(
      canPop: !obligatorio,
      child: _DialogoCambiarPassword(obligatorio: obligatorio, alCerrarSesion: alCerrarSesion),
    ),
  );
  if (cambiada == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Contraseña actualizada. Se cerró tu sesión en otros dispositivos.'), backgroundColor: AppTheme.success),
    );
  }
  return cambiada == true;
}

class _DialogoCambiarPassword extends StatefulWidget {
  final bool obligatorio;
  final VoidCallback? alCerrarSesion;

  const _DialogoCambiarPassword({required this.obligatorio, this.alCerrarSesion});

  @override
  State<_DialogoCambiarPassword> createState() => _DialogoCambiarPasswordState();
}

class _DialogoCambiarPasswordState extends State<_DialogoCambiarPassword> {
  final _formKey = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _confirmar = TextEditingController();
  bool _ocultar = true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_actual, _nueva, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_formKey.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await Sesion.cambiarPassword(actual: _actual.text, nueva: _nueva.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _guardando = false;
        _error = error;
      });
    }
  }

  Widget _campo(TextEditingController c, String etiqueta, String? Function(String?) validar) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          obscureText: _ocultar,
          autocorrect: false,
          enableSuggestions: false,
          // Solo letras y números, como exige el sistema
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')), LengthLimitingTextInputFormatter(64)],
          validator: validar,
          decoration: AppTheme.inputDecoration(etiqueta, icon: Icons.lock_outline),
          onFieldSubmitted: (_) => _guardar(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.obligatorio ? 'Crea tu contraseña' : 'Cambiar contraseña'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.obligatorio)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Tu contraseña actual es temporal. Por seguridad, elige una nueva que solo tú conozcas.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.35),
                    ),
                  ),
                _campo(_actual, widget.obligatorio ? 'Contraseña temporal' : 'Contraseña actual',
                    (v) => (v == null || v.isEmpty) ? 'Ingresa tu contraseña actual.' : null),
                _campo(_nueva, 'Nueva contraseña', (v) {
                  final error = validarPassword(v);
                  if (error != null) return error;
                  return v == _actual.text ? 'Debe ser distinta de la actual.' : null;
                }),
                _campo(_confirmar, 'Confirmar nueva contraseña', (v) => v != _nueva.text ? 'Las contraseñas no coinciden.' : null),
                Row(
                  children: [
                    const Expanded(child: Text(reglaPassword, style: TextStyle(fontSize: 11, color: AppTheme.textMuted))),
                    IconButton(
                      tooltip: _ocultar ? 'Mostrar' : 'Ocultar',
                      icon: Icon(_ocultar ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                      onPressed: () => setState(() => _ocultar = !_ocultar),
                    ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: const TextStyle(color: AppTheme.danger, fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.obligatorio && widget.alCerrarSesion != null)
          TextButton(
            onPressed: _guardando ? null : widget.alCerrarSesion,
            child: const Text('Cerrar sesión', style: TextStyle(color: AppTheme.danger)),
          )
        else if (!widget.obligatorio)
          TextButton(onPressed: _guardando ? null : () => Navigator.pop(context, false), child: const Text('Cancelar')),
        ElevatedButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Guardar'),
        ),
      ],
    );
  }
}
