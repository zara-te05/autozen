import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/catalogos.dart';
import 'almacen_store.dart';
import 'api_client.dart';
import 'avisos_store.dart';
import 'catalogos_store.dart';
import 'compras_store.dart';
import 'notificaciones_service.dart';
import 'proveedores_store.dart';
import 'proyectos_store.dart';
import 'tablero_store.dart';

/// Sesión actual.
///
/// - **Modo demo** (cuentas de prueba, solo en debug): todo vive en memoria con datos de ejemplo.
/// - **Modo API**: los datos se cargan del backend y cada cambio se guarda ahí.
class Sesion {
  Sesion._();

  /// Mientras nadie inicie sesión con una cuenta real, la app trabaja en memoria.
  static bool modoDemo = true;
  static String rol = 'Admin';
  static String nombre = '';

  /// Área del usuario (Proyectos, Compras, Almacen, Evaluacion). Null para el Admin.
  static String? area;

  /// La contraseña es temporal (la puso el Admin o un jefe): se pide cambiarla al entrar.
  static bool debeCambiarPassword = false;

  static bool get esAdmin => rol == 'Admin';

  /// Jefe de departamento (Proyecto_Lider, Compras_Admin, Almacen_Admin, Evaluacion_Admin).
  static bool get esJefe => esRolJefe(rol);

  /// Admin y jefes administran usuarios (los jefes solo los de su área).
  static bool get gestionaUsuarios => esAdmin || esJefe;

  // ---------------------------------------------------------------- Permisos de lectura
  // Admin y jefes leen todas las áreas; un 'Usuario' solo la suya (el backend aplica lo mismo).

  static bool _lee(List<String> areas) => esAdmin || esJefe || (area != null && areas.contains(area));

  /// Proyectos de clientes y de aseguradora (la evaluación de daños vive dentro del proyecto).
  static bool get veProyectos => _lee(const ['Proyectos', 'Evaluacion']);

  /// Evaluación de Daños (captura de proyectos nuevos).
  static bool get veEvaluacion => _lee(const ['Evaluacion']);

  /// Compras y proveedores.
  static bool get veCompras => _lee(const ['Compras']);

  static bool get veAlmacen => _lee(const ['Almacen']);

  // ---------------------------------------------------------------- Permisos de escritura
  // Mismas reglas que el backend (Security/Roles.cs → Edicion). Si no hay permiso, el botón no se muestra.

  static bool _rolEn(List<String> roles) => roles.contains(rol);

  /// Editar proyectos: datos, etapas, avanzar etapa, archivar y restaurar.
  static bool get editaProyectos => _rolEn(const ['Admin', 'Proyecto_Lider']);

  /// Eliminar definitivamente proyectos archivados: solo el Admin, porque no se puede deshacer.
  static bool get eliminaProyectos => esAdmin;

  /// Crear proyectos (Evaluación de Daños) y subir o borrar sus fotos y PDFs.
  static bool get creaProyectos => _rolEn(const ['Admin', 'Proyecto_Lider', 'Evaluacion_Admin']);

  /// Aprobar o rechazar solicitudes, órdenes de compra y proveedores.
  static bool get editaCompras => _rolEn(const ['Admin', 'Compras_Admin']);

  /// Solicitar compras para un proyecto.
  static bool get solicitaCompras => _rolEn(const ['Admin', 'Proyecto_Lider', 'Compras_Admin']);

  /// Artículos, categorías y resguardos de almacén.
  static bool get editaAlmacen => _rolEn(const ['Admin', 'Almacen_Admin']);

  /// Vales de material y préstamo o devolución de herramientas.
  static bool get registraVales => _rolEn(const ['Admin', 'Almacen_Admin', 'Proyecto_Lider']);

  /// Texto para la cabecera del dashboard.
  static String get descripcionVista {
    if (esAdmin) return 'Vista de Administrador';
    if (esJefe) return 'Jefe de ${areasSistema[area] ?? area ?? ''}';
    return area == null ? 'Usuario sin área asignada' : 'Usuario de ${areasSistema[area] ?? area}';
  }

  static void iniciarDemo({required String rol}) {
    modoDemo = true;
    Sesion.rol = rol;
    area = areaDeRol(rol);
    nombre = switch (rol) {
      'Admin' => 'Administrador (demo)',
      'Proyecto_Lider' => 'Jefe de Proyectos (demo)',
      'Compras_Admin' => 'Jefe de Compras (demo)',
      'Almacen_Admin' => 'Jefe de Almacén (demo)',
      'Evaluacion_Admin' => 'Jefe de Evaluación (demo)',
      _ => 'Usuario (demo)',
    };
    reiniciarDatosDemo();
  }

  /// Llamar después de un login exitoso contra la API. Devuelve un error si no se pudo sincronizar.
  static Future<String?> iniciarConApi(Map<String, dynamic> respuestaLogin) async {
    modoDemo = false;
    ApiClient.token = respuestaLogin['token'] as String?;
    ApiClient.rol = respuestaLogin['rol'] as String?;
    rol = respuestaLogin['rol'] as String? ?? 'Usuario';
    nombre = respuestaLogin['nombre'] as String? ?? '';
    area = (respuestaLogin['area'] as String?) ?? areaDeRol(rol);
    debeCambiarPassword = respuestaLogin['debeCambiarPassword'] as bool? ?? false;
    // Fuera los datos de ejemplo: si la carga falla se ven listas vacías, nunca camiones inventados
    _vaciarTodo();
    await _guardarSesion(respuestaLogin);
    AvisosStore.instancia.iniciarSondeo();
    return sincronizar();
  }

  static void _vaciarTodo() {
    ProyectosStore.instancia.vaciar();
    AlmacenStore.instancia.vaciar();
    ProveedoresStore.instancia.vaciar();
    ComprasStore.instancia.vaciar();
    CatalogosStore.instancia.vaciar();
    TableroStore.instancia.vaciar();
  }

  // ---------------------------------------------------------------- Sesión recordada
  // Solo en el teléfono (almacenamiento privado de la app) y hasta que venza el token (8 horas).
  // En Windows no se guarda: la computadora del taller puede ser compartida.

  static const String _claveSesion = 'sesion_guardada';
  static bool _restauracionIntentada = false;
  static bool get _recuerdaSesion => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> _guardarSesion(Map<String, dynamic> datos) async {
    if (!_recuerdaSesion) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_claveSesion, jsonEncode(datos));
    } catch (e) {
      debugPrint('No se pudo guardar la sesión: $e');
    }
  }

  static Future<void> _olvidarSesion() async {
    if (!_recuerdaSesion) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_claveSesion);
    } catch (e) {
      debugPrint('No se pudo borrar la sesión guardada: $e');
    }
  }

  /// Sesión vigente guardada en el teléfono, para no pedir la contraseña cada vez que se abre la app.
  /// Solo se intenta una vez por arranque; null si no hay o ya venció.
  static Future<Map<String, dynamic>?> sesionGuardada() async {
    if (_restauracionIntentada || !_recuerdaSesion) return null;
    _restauracionIntentada = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(_claveSesion);
      if (texto == null) return null;
      final datos = Map<String, dynamic>.from(jsonDecode(texto) as Map);
      final expira = DateTime.tryParse(datos['expira'] as String? ?? '');
      if (datos['token'] == null || expira == null || !expira.isAfter(DateTime.now().add(const Duration(minutes: 5)))) {
        await prefs.remove(_claveSesion);
        return null;
      }
      return datos;
    } catch (_) {
      return null;
    }
  }

  static DateTime? _ultimaSincronizacion;
  static bool _refrescando = false;

  /// Actualiza en segundo plano (al volver a la app o cada pocos minutos) si los datos ya tienen más de 2 minutos.
  static Future<void> refrescar() async {
    if (modoDemo || _refrescando) return;
    final ultima = _ultimaSincronizacion;
    if (ultima != null && DateTime.now().difference(ultima) < const Duration(minutes: 2)) return;
    _refrescando = true;
    try {
      await sincronizar();
    } finally {
      _refrescando = false;
    }
  }

  /// Vuelve a leer todo del backend.
  static Future<String?> sincronizar() async {
    if (modoDemo) return null;
    _ultimaSincronizacion = DateTime.now();
    // Solo se carga lo que el usuario puede leer: lo demás respondería 403 (y se vacía para no mostrar datos ajenos)
    if (!veProyectos) ProyectosStore.instancia.vaciar();
    if (!veAlmacen) AlmacenStore.instancia.vaciar();
    if (!veCompras) {
      ProveedoresStore.instancia.vaciar();
      ComprasStore.instancia.vaciar();
    }
    final resultados = await Future.wait([
      if (veProyectos) ProyectosStore.instancia.cargar(),
      if (veAlmacen) AlmacenStore.instancia.cargar(),
      if (veCompras) ProveedoresStore.instancia.cargar(),
      if (veCompras) ComprasStore.instancia.cargar(),
      CatalogosStore.instancia.cargar(),
      AvisosStore.instancia.cargar(),
      TableroStore.instancia.cargar(),
    ]);
    final errores = resultados.whereType<String>().toSet();
    if (errores.isNotEmpty) debugPrint('Errores al sincronizar: $errores');
    return errores.isEmpty ? null : errores.first;
  }

  static void cerrar() {
    ApiClient.logout();
    unawaited(_olvidarSesion());
    unawaited(NotificacionesService.instancia.cancelarProgramadas());
    modoDemo = true;
    rol = 'Admin';
    nombre = '';
    area = null;
    debeCambiarPassword = false;
    reiniciarDatosDemo();
  }

  /// El usuario cambia su propia contraseña. El backend cierra sus otras sesiones y devuelve
  /// un token nuevo para que esta continúe. Devuelve un mensaje de error, o null si se cambió.
  static Future<String?> cambiarPassword({required String actual, required String nueva}) async {
    if (modoDemo) {
      debeCambiarPassword = false;
      return null;
    }
    try {
      final datos = Map<String, dynamic>.from(await ApiClient().post('/Auth/cambiar-password', {'actual': actual, 'nueva': nueva}) as Map);
      ApiClient.token = datos['token'] as String? ?? ApiClient.token;
      debeCambiarPassword = false;
      await _guardarSesion(datos);
      return null;
    } on ApiException catch (e) {
      return e.mensaje;
    }
  }

  static void reiniciarDatosDemo() {
    ProyectosStore.instancia.reiniciarDemo();
    AlmacenStore.instancia.reiniciarDemo();
    ProveedoresStore.instancia.reiniciarDemo();
    ComprasStore.instancia.reiniciarDemo();
    CatalogosStore.instancia.reiniciarDemo();
    AvisosStore.instancia.reiniciarDemo();
    TableroStore.instancia.reiniciarDemo();
  }
}
