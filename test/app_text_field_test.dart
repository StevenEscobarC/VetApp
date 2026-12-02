import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/inputs/app_text_field.dart';

Widget _envolver(Widget hijo) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: hijo),
);

void main() {
  testWidgets('defaults sin cambios para pantallas existentes', (tester) async {
    await tester.pumpWidget(_envolver(const AppTextField(label: 'Nombre')));
    final campo = tester.widget<TextField>(find.byType(TextField));
    expect(campo.textAlign, TextAlign.start);
    expect(campo.enabled, isTrue);
    expect(campo.textInputAction, isNull);
    expect(campo.decoration!.prefixText, isNull);
  });

  testWidgets('reenvía los parámetros nuevos', (tester) async {
    final foco = FocusNode();
    addTearDown(foco.dispose);
    String? enviado;
    await tester.pumpWidget(
      _envolver(
        AppTextField(
          label: 'Cantidad',
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          prefixText: r'$ ',
          focusNode: foco,
          onFieldSubmitted: (v) => enviado = v,
        ),
      ),
    );
    final campo = tester.widget<TextField>(find.byType(TextField));
    expect(campo.textInputAction, TextInputAction.done);
    expect(campo.textAlign, TextAlign.center);
    expect(campo.decoration!.prefixText, r'$ ');
    expect(campo.focusNode, foco);

    await tester.enterText(find.byType(TextField), '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(enviado, '5');
  });

  testWidgets('enabled false se propaga', (tester) async {
    await tester.pumpWidget(
      _envolver(const AppTextField(label: 'X', enabled: false)),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  group('parámetros de la Fase 9', () {
    testWidgets('readOnly + onTap: no escribe y llama onTap una vez', (
      tester,
    ) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      var toques = 0;
      await tester.pumpWidget(
        _envolver(
          AppTextField(
            label: 'Fecha',
            controller: controlador,
            readOnly: true,
            onTap: () => toques++,
          ),
        ),
      );
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(toques, 1);
      await tester.enterText(find.byType(TextField), 'hola');
      await tester.pump();
      expect(controlador.text, isEmpty);
    });

    testWidgets('minLines llega al TextField', (tester) async {
      await tester.pumpWidget(
        _envolver(
          const AppTextField(label: 'Comentario', minLines: 3, maxLines: 5),
        ),
      );
      final campo = tester.widget<TextField>(find.byType(TextField));
      expect(campo.minLines, 3);
      expect(campo.maxLines, 5);
    });

    testWidgets('autofillHints y style llegan al TextField', (tester) async {
      const estilo = TextStyle(letterSpacing: 4);
      await tester.pumpWidget(
        _envolver(
          const AppTextField(
            label: 'Código',
            autofillHints: [AutofillHints.oneTimeCode],
            style: estilo,
          ),
        ),
      );
      final campo = tester.widget<TextField>(find.byType(TextField));
      expect(campo.autofillHints, [AutofillHints.oneTimeCode]);
      expect(campo.style, estilo);
    });

    testWidgets('por defecto no hay contador visible', (tester) async {
      await tester.pumpWidget(
        _envolver(const AppTextField(label: 'Nota', maxLength: 500)),
      );
      expect(find.textContaining('/'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).readOnly,
        isFalse,
      );
    });

    group('mostrarContador', () {
      Future<TextEditingController> montar(
        WidgetTester tester, {
        ThemeData? tema,
        String texto = 'Hola, gracias',
      }) async {
        final controlador = TextEditingController(text: texto);
        addTearDown(controlador.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: tema ?? AppTheme.light,
            home: Scaffold(
              body: AppTextField(
                label: 'Comentario',
                controller: controlador,
                maxLength: 500,
                maxLines: 5,
                mostrarContador: true,
              ),
            ),
          ),
        );
        return controlador;
      }

      Semantics semanticaDelCampo(WidgetTester tester) =>
          tester.widget<Semantics>(
            find
                .ancestor(
                  of: find.byType(TextFormField),
                  matching: find.byType(Semantics),
                )
                .first,
          );

      testWidgets('muestra {n}/500 y se actualiza al escribir', (tester) async {
        await montar(tester, texto: 'doce letras!');
        expect(find.text('12/500'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'abc');
        await tester.pump();
        expect(find.text('3/500'), findsOneWidget);
      });

      testWidgets('el contador está fuera de la semántica y el hint lo dice', (
        tester,
      ) async {
        await montar(tester, texto: 'doce letras!');
        expect(
          find.ancestor(
            of: find.text('12/500'),
            matching: find.byType(ExcludeSemantics),
          ),
          findsWidgets,
        );
        expect(
          semanticaDelCampo(tester).properties.hint,
          '12 de 500 caracteres',
        );
      });

      testWidgets('bajo el límite usa textoTenue (claro)', (tester) async {
        await montar(tester, texto: 'doce letras!');
        final texto = tester.widget<Text>(find.text('12/500'));
        expect(texto.style?.color, AppColors.textMuted);
        expect(
          tester
              .widget<Align>(
                find
                    .ancestor(
                      of: find.text('12/500'),
                      matching: find.byType(Align),
                    )
                    .first,
              )
              .alignment,
          Alignment.centerRight,
        );
      });

      testWidgets('en el límite usa textoSecundario y no pasa de 500', (
        tester,
      ) async {
        final controlador = await montar(tester, texto: '');
        await tester.enterText(find.byType(TextField), 'a' * 510);
        await tester.pump();
        expect(controlador.text.length, 500);
        final texto = tester.widget<Text>(find.text('500/500'));
        expect(texto.style?.color, AppColors.textSecondary);
      });

      testWidgets('oscuro: tenue = onSurfaceVariant, límite = secundario', (
        tester,
      ) async {
        final controlador = await montar(
          tester,
          tema: AppTheme.dark,
          texto: 'doce letras!',
        );
        expect(
          tester.widget<Text>(find.text('12/500')).style?.color,
          AppTheme.dark.colorScheme.onSurfaceVariant,
        );
        controlador.text = 'a' * 500;
        await tester.pump();
        expect(
          tester.widget<Text>(find.text('500/500')).style?.color,
          AppColors.textSecondaryDark,
        );
      });
    });
  });
}
