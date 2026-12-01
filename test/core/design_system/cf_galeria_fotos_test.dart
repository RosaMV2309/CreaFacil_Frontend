import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const fotos = [
  'http://localhost:3000/uploads/1.png',
  'http://localhost:3000/uploads/2.png',
  'http://localhost:3000/uploads/3.png',
];

Future<void> montarGaleria(
  WidgetTester tester, {
  List<String> lista = fotos,
  bool? flechas,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.claro(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            child: CfGaleriaFotos(
              fotos: lista,
              titulo: 'Mural',
              mostrarFlechas: flechas,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder texto(String t) => find.text(t);

void main() {
  test('textos de posición y descripción', () {
    expect(CfGaleriaFotos.posicion(0, 3), '1 de 3');
    expect(CfGaleriaFotos.descripcion(1, 3, 'Mural'), 'Foto 2 de 3 de Mural');
  });

  testWidgets('sin fotos: marcador con el logotipo', (tester) async {
    final semantica = tester.ensureSemantics();
    await montarGaleria(tester, lista: const []);

    expect(find.byKey(CfGaleriaFotos.claveSinFotos), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(find.bySemanticsLabel('Sin fotos de Mural'), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('una foto: sin indicador ni miniaturas; la foto rota usa el '
      'marcador', (tester) async {
    await montarGaleria(tester, lista: [fotos.first]);

    expect(find.byKey(CfGaleriaFotos.claveIndicador), findsNothing);
    expect(find.byKey(CfGaleriaFotos.claveMiniatura(0)), findsNothing);
    // En las pruebas no hay red: la imagen falla y se ve el marcador.
    expect(find.byKey(CfGaleriaFotos.claveFotoRota), findsOneWidget);
  });

  testWidgets('desplazar la foto principal cambia el indicador', (
    tester,
  ) async {
    await montarGaleria(tester);
    expect(texto('1 de 3'), findsOneWidget);
    expect(find.byKey(CfGaleriaFotos.claveAnterior), findsNothing);

    await tester.drag(
      find.byKey(CfGaleriaFotos.claveFotoPrincipal),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(texto('2 de 3'), findsOneWidget);
  });

  testWidgets('las miniaturas saltan a cada foto y marcan la elegida', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await montarGaleria(tester);

    await tester.tap(find.byKey(CfGaleriaFotos.claveMiniatura(2)));
    await tester.pumpAndSettle();
    expect(texto('3 de 3'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(CfGaleriaFotos.claveMiniatura(2))),
      matchesSemantics(
        label: 'Ver la foto 3 de 3',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    expect(
      tester.getSize(find.byKey(CfGaleriaFotos.claveMiniatura(0))).height,
      greaterThanOrEqualTo(48),
    );

    // Tocar la que ya está elegida no hace nada.
    await tester.tap(find.byKey(CfGaleriaFotos.claveMiniatura(2)));
    await tester.pumpAndSettle();
    expect(texto('3 de 3'), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('la foto se anuncia como «Foto 1 de 3 de <servicio>»', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await montarGaleria(tester);

    expect(find.bySemanticsLabel('Foto 1 de 3 de Mural'), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('flechas en pantalla (web) y teclas ← →', (tester) async {
    await montarGaleria(tester, flechas: true);
    final anterior = find.descendant(
      of: find.byKey(CfGaleriaFotos.claveAnterior),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(anterior).onPressed, isNull);

    await tester.tap(find.byKey(CfGaleriaFotos.claveSiguiente));
    await tester.pumpAndSettle();
    expect(texto('2 de 3'), findsOneWidget);
    await tester.tap(find.byKey(CfGaleriaFotos.claveAnterior));
    await tester.pumpAndSettle();
    expect(texto('1 de 3'), findsOneWidget);

    // El foco llega a la galería al tocar una miniatura.
    await tester.tap(find.byKey(CfGaleriaFotos.claveMiniatura(0)));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(texto('3 de 3'), findsOneWidget);
    // En la última, → no hace nada y la flecha siguiente se deshabilita.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(texto('3 de 3'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.descendant(
              of: find.byKey(CfGaleriaFotos.claveSiguiente),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(texto('2 de 3'), findsOneWidget);
    // Otras teclas no se consumen.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pumpAndSettle();
    expect(texto('2 de 3'), findsOneWidget);
  });

  testWidgets('visor: se abre en la foto actual, pasa de foto y al cerrar '
      'la galería queda en la misma', (tester) async {
    await montarGaleria(tester);
    await tester.tap(find.byKey(CfGaleriaFotos.claveMiniatura(1)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(CfGaleriaFotos.claveFotoPrincipal));
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(VisorFotos.claveIndicador),
        matching: texto('2 de 3'),
      ),
      findsOneWidget,
    );

    await tester.drag(find.byType(InteractiveViewer), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(VisorFotos.claveIndicador),
        matching: texto('3 de 3'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(VisorFotos.claveCerrar));
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsNothing);
    expect(texto('3 de 3'), findsOneWidget);
  });

  testWidgets('visor: flechas, teclas, Escape y «Atrás» de Android', (
    tester,
  ) async {
    await montarGaleria(tester, flechas: true);
    await tester.tap(find.byKey(CfGaleriaFotos.claveFotoPrincipal));
    await tester.pumpAndSettle();
    Finder indicador(String t) => find.descendant(
      of: find.byKey(VisorFotos.claveIndicador),
      matching: texto(t),
    );

    await tester.tap(find.byKey(VisorFotos.claveSiguiente));
    await tester.pumpAndSettle();
    expect(indicador('2 de 3'), findsOneWidget);
    await tester.tap(find.byKey(VisorFotos.claveAnterior));
    await tester.pumpAndSettle();
    expect(indicador('1 de 3'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(indicador('2 de 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pumpAndSettle();
    expect(indicador('1 de 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsNothing);
    expect(texto('2 de 3'), findsOneWidget);

    // «Atrás» del sistema también cierra el visor.
    await tester.tap(find.byKey(CfGaleriaFotos.claveFotoPrincipal));
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(VisorFotos), findsNothing);
  });

  testWidgets('visor: con zoom, arrastrar no cambia de foto', (tester) async {
    await montarGaleria(tester);
    await tester.tap(find.byKey(CfGaleriaFotos.claveFotoPrincipal));
    await tester.pumpAndSettle();

    // Pellizco con dos dedos para ampliar.
    final centro = tester.getCenter(find.byType(InteractiveViewer));
    final dedo1 = await tester.startGesture(centro - const Offset(20, 0));
    final dedo2 = await tester.startGesture(centro + const Offset(20, 0));
    await tester.pump();
    for (var i = 1; i <= 5; i++) {
      await dedo1.moveTo(centro - Offset(20.0 + i * 30, 0));
      await dedo2.moveTo(centro + Offset(20.0 + i * 30, 0));
      await tester.pump();
    }
    await dedo1.up();
    await dedo2.up();
    await tester.pumpAndSettle();

    final pagina = tester.widget<PageView>(
      find.descendant(
        of: find.byType(VisorFotos),
        matching: find.byType(PageView),
      ),
    );
    expect(pagina.physics, isA<NeverScrollableScrollPhysics>());
  });
}
