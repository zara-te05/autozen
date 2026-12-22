import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:autozen/models/proyecto_taller.dart';
import 'package:autozen/services/almacen_store.dart';
import 'package:autozen/services/proyectos_store.dart';
import 'package:autozen/services/sesion.dart';
import 'package:autozen/views/detalle_proyecto_screen.dart';
import 'package:autozen/views/proyectos_screen.dart';

void main() {
  final proyectos = ProyectosStore.instancia;

  tearDown(() => Sesion.iniciarDemo(rol: 'Admin'));

  Future<void> abrirDetalle(WidgetTester tester, ProyectoTaller proyecto) async {
    tester.view.physicalSize = const Size(1200, 9000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DetalleProyectoScreen(proyecto: proyecto)));
    await tester.pumpAndSettle();
  }

  testWidgets('El checklist empieza vacío y guarda las tareas en el proyecto', (tester) async {
    final proyecto = proyectos.activos.first;
    await abrirDetalle(tester, proyecto);
    expect(find.text('Aún no hay tareas para esta unidad.'), findsOneWidget);

    await tester.tap(find.text('Agregar tarea'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Soldar soporte');
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(proyecto.tareas.single.titulo, 'Soldar soporte');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(proyecto.tareas.single.completada, isTrue);
    expect(find.text('100% completado'), findsOneWidget);
  });

  testWidgets('Un usuario de Proyectos no ve material ni compras en cero', (tester) async {
    Sesion.iniciarDemo(rol: 'Usuario');
    Sesion.area = 'Proyectos';
    await abrirDetalle(tester, proyectos.activos.first);
    expect(find.text('Dinero invertido'), findsNothing);
    expect(find.text('Compras del proyecto'), findsNothing);
    expect(find.text('Agregar tarea'), findsNothing);
  });

  test('La versión del servidor se conserva y se reenvía al guardar', () {
    final p = ProyectoTaller.fromJson({
      'codigo': 'PC-009', 'id': 9, 'tipo': 'Cliente', 'fechaIngreso': '2026-12-21T00:00:00', 'version': 4,
      'tareas': [{'id': 1, 'titulo': 'Pintar', 'completada': true, 'completadaPor': 'Ana'}],
    });
    expect(p.tareas.single.completadaPor, 'Ana');
    expect(p.toJsonGuardar(incluirEvaluacion: false)['version'], 4);
  });

  test('Editar un artículo conservando su nombre no se toma como repetido', () async {
    final almacen = AlmacenStore.instancia;
    final a = almacen.articulos.first;
    expect(
      await almacen.guardarArticulo(existente: a, nombre: a.nombre, categoria: a.categoria, tipo: a.tipo, unidad: a.unidad, existencia: a.existencia, costoUnitario: 99),
      isNull,
    );
  });

  for (final tipo in TipoProyecto.values) {
    testWidgets('Un proyecto archivado de ${tipo.name} se puede eliminar definitivamente', (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final proyecto = proyectos.listar(tipo, archivados: false).first;
      expect(await proyectos.eliminar(proyecto), isNotNull, reason: 'Un proyecto activo no se elimina');
      await proyectos.archivar(proyecto);

      await tester.pumpWidget(MaterialApp(home: ProyectosScreen(tipo: tipo)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Proyectos Archivados'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Eliminar definitivamente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, eliminar'));
      await tester.pumpAndSettle();
      expect(proyectos.porId(proyecto.id), isNull);
    });
  }
}
