import 'package:flutter/material.dart';
import 'models/proyecto_taller.dart';
import 'services/api_client.dart';
import 'services/notificaciones_service.dart';
import 'services/sesion.dart';
import 'utils/transiciones.dart';
import 'utils/app_theme.dart';
import 'views/login_screen.dart';
import 'views/dashboard_screen.dart';
import 'views/usuarios_screen.dart';
import 'views/departamentos_screen.dart';
import 'views/proyectos_screen.dart';
import 'views/compras_screen.dart';
import 'views/almacen_screen.dart';
import 'views/evaluacion_screen.dart';
import 'views/proveedores_screen.dart';

/// Navegador y mensajes globales: permiten regresar al login desde cualquier pantalla.
final GlobalKey<NavigatorState> navegadorGlobal = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> mensajesGlobal = GlobalKey<ScaffoldMessengerState>();
bool _regresandoAlLogin = false;

/// El servidor rechazó el token (usuario eliminado, otra contraseña, otro rol o área, o expiró):
/// se cierra la sesión y se regresa al login. Varias peticiones pueden fallar a la vez: solo actúa una.
void _sesionInvalida() {
  if (_regresandoAlLogin || Sesion.modoDemo) return;
  _regresandoAlLogin = true;
  Sesion.cerrar();
  navegadorGlobal.currentState?.pushAndRemoveUntil(rutaSuave(const LoginScreen()), (_) => false);
  mensajesGlobal.currentState?.showSnackBar(
    const SnackBar(content: Text('Tu sesión terminó: tu cuenta o tus permisos cambiaron. Vuelve a iniciar sesión.')),
  );
  Future.delayed(const Duration(seconds: 2), () => _regresandoAlLogin = false);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ApiClient.alSesionInvalida = _sesionInvalida;
  runApp(const AutozenApp());
  // Notificaciones del teléfono (stock bajo, entregas próximas, recordatorios). En Windows no hace nada.
  await NotificacionesService.instancia.iniciar();
}

class AutozenApp extends StatefulWidget {
  const AutozenApp({super.key});

  @override
  State<AutozenApp> createState() => _AutozenAppState();
}

class _AutozenAppState extends State<AutozenApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a la app se actualizan los datos (si ya tienen más de 2 minutos).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Sesion.refrescar();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Autösen',
      navigatorKey: navegadorGlobal,
      scaffoldMessengerKey: mensajesGlobal,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/login': (context) => const LoginScreen(),
        '/dashboard': (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          final rol = (args is String) ? args : 'admin';
          return DashboardScreen(rol: rol);
        },
        '/usuarios': (context) => const UsuariosScreen(),
        '/departamentos': (context) => const DepartamentosScreen(),
        '/proyectos': (context) => const ProyectosScreen(tipo: TipoProyecto.cliente),
        '/proyectos-aseguradora': (context) => const ProyectosScreen(tipo: TipoProyecto.aseguradora),
        '/compras': (context) => const ComprasScreen(),
        '/almacen': (context) => const AlmacenScreen(),
        '/evaluacion': (context) => const EvaluacionScreen(),
        '/proveedores': (context) => const ProveedoresScreen(),
      },
    );
  }
}
