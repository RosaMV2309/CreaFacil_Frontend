import 'package:creafacil_app/core/design_system/cf_components.dart';
import 'package:creafacil_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/envolver.dart';

void main() {
  group('CfCheckbox', () {
    testWidgets('toda la fila es pulsable, en coral y con 48 px', (
      tester,
    ) async {
      final cambios = <bool>[];
      await montar(
        tester,
        CfCheckbox(label: 'Fomix', value: true, onChanged: cambios.add),
      );

      final casilla = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(casilla.activeColor, AppColors.primario);
      expect(
        tester.getSize(find.byType(CfCheckbox)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('Fomix'));
      await tester.tap(find.byType(Checkbox));
      expect(cambios, [false, false]);
    });

    testWidgets('deshabilitada no responde', (tester) async {
      await montar(
        tester,
        const CfCheckbox(label: 'Fomix', value: false, onChanged: null),
      );
      await tester.tap(find.text('Fomix'));
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNull);
    });
  });

  group('CfSelectButton', () {
    const opciones = [
      CfSelectOption(value: 1, label: 'Baja', description: 'Sencillo'),
      CfSelectOption(value: 2, label: 'Alta'),
    ];

    Future<List<int>> montarGrupo(WidgetTester tester, double ancho) async {
      final elegidos = <int>[];
      await montar(
        tester,
        SizedBox(
          width: ancho,
          child: CfSelectButton<int>(
            label: 'Complejidad',
            value: 1,
            onChanged: elegidos.add,
            options: opciones,
          ),
        ),
      );
      return elegidos;
    }

    testWidgets('en fila desde 520 px y elige al tocar', (tester) async {
      final elegidos = await montarGrupo(tester, 600);

      expect(find.text('Complejidad'), findsOneWidget);
      expect(find.text('Sencillo'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Baja')).dy,
        tester.getTopLeft(find.text('Alta')).dy,
      );
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await tester.tap(find.text('Alta'));
      expect(elegidos, [2]);
      expect(
        tester.getSemantics(find.text('Baja')),
        isSemantics(
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('apiladas en pantallas estrechas', (tester) async {
      await montarGrupo(tester, 300);
      expect(
        tester.getTopLeft(find.text('Alta')).dy,
        greaterThan(tester.getTopLeft(find.text('Baja')).dy),
      );
    });

    testWidgets('sin onChanged no responde', (tester) async {
      await montar(
        tester,
        const CfSelectButton<int>(
          value: null,
          onChanged: null,
          options: opciones,
        ),
      );
      await tester.tap(find.text('Alta'));
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    });
  });

  testWidgets('CfTextarea: etiqueta, ayuda y límite', (tester) async {
    final controlador = TextEditingController();
    addTearDown(controlador.dispose);
    await montar(
      tester,
      SizedBox(
        width: 300,
        child: CfTextarea(
          label: 'Detalles',
          helper: 'Ayuda',
          controller: controlador,
          maxLength: 5,
        ),
      ),
    );
    expect(find.text('Detalles'), findsOneWidget);
    expect(find.text('Ayuda'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1234567');
    expect(controlador.text, '12345');
  });
}
