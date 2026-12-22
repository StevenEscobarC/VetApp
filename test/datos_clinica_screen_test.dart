import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/core/errors/limite_plan.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/utils/captura_foto.dart';
import 'package:vetapp/core/widgets/inputs/app_text_field.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clinic/domain/clinica_failure.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinic/presentation/providers/datos_clinica_providers.dart';
import 'package:vetapp/features/clinic/presentation/screens/datos_clinica_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/home/presentation/screens/mas_screen.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/team/presentation/equipo_routes.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';

import 'helpers/fake_inventario.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_directorio.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_team.dart';
import 'helpers/router_harness.dart';

const _textoSoloAdmin =
    'Solo los administradores pueden cambiar los datos de la clínica.';

List<Override> _overrides(
  FakeClinicaRepository repo,
  FakeClinicaLogoDatasource logos,
  AuthProfile perfil, {
  CapturadorFoto? capturador,
  AuthProfileNotifier Function()? auth,
  MiPlan? plan,
}) {
  SharedPreferences.setMockInitialValues({});
  return [
    authProfileProvider.overrideWith(
      auth ?? () => FakeAuthProfileNotifier(profile: perfil),
    ),
    clinicaRepositoryProvider.overrideWithValue(repo),
    clinicaLogoDatasourceProvider.overrideWithValue(logos),
    capturadorFotoProvider.overrideWithValue(
      capturador ?? capturadorFalso(kFotoPrueba),
    ),
    recortadorCuadradoProvider.overrideWithValue((Uint8List b) async => b),
    teamRepositoryProvider.overrideWithValue(
      FakeTeamRepository(miembrosFixture: []),
    ),
    citaRepositoryProvider.overrideWithValue(FakeCitaRepository()),
    recordatoriosServiceProvider.overrideWithValue(FakeRecordatoriosService()),
    ...planOverrides(plan: plan),
    ...directorioOverrides(),
    inventarioRepositoryProvider.overrideWithValue(FakeInventarioRepository()),
  ];
}

Future<void> _abrir(
  WidgetTester tester,
  FakeClinicaRepository repo,
  FakeClinicaLogoDatasource logos, {
  AuthProfile perfil = vetProfile,
  String initial = '/mas/clinica',
  CapturadorFoto? capturador,
  AuthProfileNotifier Function()? auth,
  MiPlan? plan,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    routerHarness(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/mas',
          builder: (_, _) => const MasScreen(),
          routes: masTeamRoutes,
        ),
      ],
      overrides: _overrides(
        repo,
        logos,
        perfil,
        capturador: capturador,
        auth: auth,
        plan: plan,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Perfil cuya recarga queda en espera de [_RecargaPerfil.puerta]: simula el
/// refresco del perfil al volver a la app (AppLifecycleListener.onResume).
class _RecargaPerfil {
  Completer<void>? puerta;
}

class _AuthRecargable extends FakeAuthProfileNotifier {
  _AuthRecargable(this.recarga) : super(profile: vetProfile);

  final _RecargaPerfil recarga;

  @override
  Future<AuthProfile?> build() async {
    final puerta = recarga.puerta;
    if (puerta != null) await puerta.future;
    return super.build();
  }
}

void main() {
  for (final (quien, perfil) in [
    ('admin', vetProfile),
    ('colega (solo lectura)', vetColegaProfile),
  ]) {
    testWidgets('$quien abre "Reseñas de tu clínica"', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
        perfil: perfil,
      );
      await _tocar(tester, find.text('Reseñas de tu clínica'));
      final pantalla = tester.widget<ResenasScreen>(find.byType(ResenasScreen));
      expect(pantalla.clinicaId, 'cli-1');
      expect(pantalla.propia, isTrue);
    });
  }

  testWidgets('admin ve los campos prellenados y Agregar logo', (tester) async {
    await _abrir(tester, FakeClinicaRepository(), FakeClinicaLogoDatasource());
    expect(find.text('Veterinaria El Roble'), findsOneWidget);
    expect(find.text('Medellín'), findsOneWidget);
    expect(find.text('Agregar logo'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.text('Tomar foto'), findsOneWidget);
    expect(find.text('Quitar logo'), findsNothing);
  });

  testWidgets(
    'Tomar foto muestra la vista previa y guarda con la ruta subida',
    (tester) async {
      final repo = FakeClinicaRepository();
      final logos = FakeClinicaLogoDatasource();
      await _abrir(tester, repo, logos);
      await _tocar(tester, find.text('Tomar foto'));
      expect(find.byKey(const Key('logo-clinica')), findsOneWidget);
      await _tocar(tester, find.text('Guardar cambios'));
      expect(logos.subidas, hasLength(1));
      expect(repo.llamadasActualizar.single['logoPath'], logos.subidas.single);
      expect(find.text('Datos de la clínica guardados'), findsOneWidget);
    },
  );

  testWidgets('nombre vacío muestra error y no llama actualizar', (
    tester,
  ) async {
    final repo = FakeClinicaRepository();
    await _abrir(tester, repo, FakeClinicaLogoDatasource());
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Veterinaria El Roble'),
      '',
    );
    await _tocar(tester, find.text('Guardar cambios'));
    expect(find.text('Escribe el nombre de la clínica.'), findsOneWidget);
    expect(repo.llamadasActualizar, isEmpty);
  });

  testWidgets('Quitar logo y guardar envía logoPath null', (tester) async {
    final repo = FakeClinicaRepository(
      clinica: clinicaDePrueba.copyWith(logoPath: 'cli-1/logo-1.jpg'),
    );
    final logos = FakeClinicaLogoDatasource();
    await _abrir(tester, repo, logos);
    await _tocar(tester, find.text('Quitar logo'));
    await _tocar(tester, find.text('Guardar cambios'));
    expect(repo.llamadasActualizar.single['logoPath'], isNull);
    expect(logos.eliminados, ['cli-1/logo-1.jpg']);
  });

  testWidgets('error del servidor se muestra en línea y conserva el form', (
    tester,
  ) async {
    final repo = FakeClinicaRepository();
    await _abrir(tester, repo, FakeClinicaLogoDatasource());
    repo.error = const ClinicaFailure(_textoSoloAdmin);
    // Sólo falla actualizar: la clínica ya está cargada.
    await _tocar(tester, find.text('Guardar cambios'));
    expect(find.text(_textoSoloAdmin), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.text('Veterinaria El Roble'), findsOneWidget);
  });

  testWidgets('no administrador ve solo lectura sin acciones', (tester) async {
    await _abrir(
      tester,
      FakeClinicaRepository(),
      FakeClinicaLogoDatasource(),
      perfil: vetColegaProfile,
    );
    expect(find.text('Veterinaria El Roble'), findsOneWidget);
    expect(find.text('Medellín'), findsOneWidget);
    expect(find.text(_textoSoloAdmin), findsOneWidget);
    expect(find.text('Guardar cambios'), findsNothing);
    expect(find.text('Tomar foto'), findsNothing);
    expect(find.text('Quitar logo'), findsNothing);
  });

  testWidgets('Más muestra Datos de la clínica y navega a /mas/clinica', (
    tester,
  ) async {
    await _abrir(
      tester,
      FakeClinicaRepository(),
      FakeClinicaLogoDatasource(),
      initial: '/mas',
    );
    expect(find.text('Datos de la clínica'), findsOneWidget);
    await _tocar(tester, find.text('Datos de la clínica'));
    expect(find.text('Nombre de la clínica'), findsOneWidget);
  });

  testWidgets('G6: la recarga del perfil al volver del selector conserva vista '
      'previa y campos editados', (tester) async {
    final repo = FakeClinicaRepository();
    final logos = FakeClinicaLogoDatasource();
    final recarga = _RecargaPerfil();
    final selector = Completer<Uint8List?>();
    await _abrir(
      tester,
      repo,
      logos,
      capturador: (_, _) => selector.future,
      auth: () => _AuthRecargable(recarga),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, '3001234567'),
      '30012345709',
    );
    await _tocar(tester, find.text('Elegir de galería'));

    // La app pasa a segundo plano por la galería y al volver se relee el
    // perfil: miClinicaProvider se recarga mientras el selector sigue abierto.
    recarga.puerta = Completer<void>();
    ProviderScope.containerOf(
      tester.element(find.byType(DatosClinicaScreen)),
    ).invalidate(authProfileProvider);
    await tester.pump();
    expect(find.text('Guardar cambios'), findsOneWidget);
    recarga.puerta!.complete();
    await tester.pumpAndSettle();

    selector.complete(kFotoPrueba);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logo-clinica')), findsOneWidget);
    expect(find.text('30012345709'), findsOneWidget);

    await _tocar(tester, find.text('Guardar cambios'));
    expect(logos.subidas, hasLength(1));
    final llamada = repo.llamadasActualizar.single;
    expect(llamada['logoPath'], logos.subidas.single);
    expect(llamada['telefono'], '30012345709');
    expect(find.text('Datos de la clínica guardados'), findsOneWidget);
  });

  group('plan Gratis (logo)', () {
    testWidgets(
      'muestra la pista y Elegir de galería abre la hoja sin selector',
      (tester) async {
        var llamadas = 0;
        await _abrir(
          tester,
          FakeClinicaRepository(),
          FakeClinicaLogoDatasource(),
          plan: planGratis,
          capturador: (_, _) async {
            llamadas++;
            return kFotoPrueba;
          },
        );
        expect(
          find.text('El logo se muestra en Pro y Clínica.'),
          findsOneWidget,
        );
        await _tocar(tester, find.text('Elegir de galería'));
        expect(find.text('El logo es parte de Pro'), findsOneWidget);
        expect(llamadas, 0);
        expect(find.byKey(const Key('logo-clinica')), findsNothing);
      },
    );

    testWidgets('Tomar foto también abre la hoja y no el selector', (
      tester,
    ) async {
      var llamadas = 0;
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
        plan: planGratis,
        capturador: (_, _) async {
          llamadas++;
          return kFotoPrueba;
        },
      );
      await _tocar(tester, find.text('Tomar foto'));
      expect(find.text('El logo es parte de Pro'), findsOneWidget);
      expect(llamadas, 0);
    });

    testWidgets('logo guardado: vista previa, texto y Quitar logo sin hoja', (
      tester,
    ) async {
      final repo = FakeClinicaRepository(
        clinica: clinicaDePrueba.copyWith(logoPath: 'cli-1/logo-1.jpg'),
      );
      final logos = FakeClinicaLogoDatasource();
      await _abrir(
        tester,
        repo,
        logos,
        plan: planGratis.copyWith(logoGuardado: true),
      );
      expect(find.byKey(const Key('logo-clinica')), findsOneWidget);
      expect(
        find.text('Guardado. Se mostrará cuando actives Pro o Clínica.'),
        findsOneWidget,
      );
      await _tocar(tester, find.text('Quitar logo'));
      await _tocar(tester, find.text('Guardar cambios'));
      expect(find.text('El logo es parte de Pro'), findsNothing);
      expect(repo.llamadasActualizar.single['logoPath'], isNull);
      expect(logos.eliminados, ['cli-1/logo-1.jpg']);
    });

    testWidgets('sin logo guardado no aparece el texto de guardado', (
      tester,
    ) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
        plan: planGratis,
      );
      expect(
        find.text('Guardado. Se mostrará cuando actives Pro o Clínica.'),
        findsNothing,
      );
    });

    testWidgets('Guardar datos sin tocar el logo no abre la hoja', (
      tester,
    ) async {
      final repo = FakeClinicaRepository();
      await _abrir(tester, repo, FakeClinicaLogoDatasource(), plan: planGratis);
      await _tocar(tester, find.text('Guardar cambios'));
      expect(find.text('El logo es parte de Pro'), findsNothing);
      expect(repo.llamadasActualizar, hasLength(1));
    });
  });

  testWidgets('plan Beta no muestra la pista del logo', (tester) async {
    await _abrir(tester, FakeClinicaRepository(), FakeClinicaLogoDatasource());
    expect(find.text('El logo se muestra en Pro y Clínica.'), findsNothing);
  });

  testWidgets('LP003 al guardar abre la hoja del logo y conserva los campos', (
    tester,
  ) async {
    final repo = FakeClinicaRepository();
    await _abrir(tester, repo, FakeClinicaLogoDatasource());
    await tester.enterText(
      find.widgetWithText(TextFormField, '3001234567'),
      '30099',
    );
    repo.error = const ClinicaFailure(
      'El logo es parte de Pro y Clínica.',
      limite: LimitePlan.funcion,
    );
    await _tocar(tester, find.text('Guardar cambios'));
    expect(find.text('El logo es parte de Pro'), findsOneWidget);
    expect(find.text('30099'), findsOneWidget);
    expect(find.text('El logo es parte de Pro y Clínica.'), findsNothing);
  });

  group('NIT o cédula (D-04)', () {
    Finder campoNit() => find.descendant(
      of: find.widgetWithText(AppTextField, 'NIT o cédula (opcional)'),
      matching: find.byType(TextFormField),
    );

    testWidgets('aparece después de Teléfono con su ayuda', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      expect(find.text('NIT o cédula (opcional)'), findsOneWidget);
      expect(
        find.text('Aparece en tus cotizaciones y cuentas de cobro.'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Teléfono')).dy <
            tester.getTopLeft(find.text('NIT o cédula (opcional)')).dy,
        isTrue,
      );
      final campo = tester.widget<TextField>(
        find.descendant(of: campoNit(), matching: find.byType(TextField)),
      );
      expect(campo.keyboardType, TextInputType.phone);
      expect(campo.maxLength, 15);
    });

    testWidgets('900.123.456-7 + Guardar cambios guarda 900123456-7', (
      tester,
    ) async {
      final repo = FakeClinicaRepository();
      await _abrir(tester, repo, FakeClinicaLogoDatasource());
      await tester.enterText(campoNit(), '900.123.456-7');
      await _tocar(tester, find.text('Guardar cambios'));
      expect(repo.llamadasActualizar.single['nit'], '900123456-7');
    });

    testWidgets('900-12 muestra el error y no guarda', (tester) async {
      final repo = FakeClinicaRepository();
      await _abrir(tester, repo, FakeClinicaLogoDatasource());
      await tester.enterText(campoNit(), '900-12');
      await _tocar(tester, find.text('Guardar cambios'));
      expect(
        find.text(
          'Usa solo números y, si es NIT, el guion del dígito de verificación.',
        ),
        findsOneWidget,
      );
      expect(repo.llamadasActualizar, isEmpty);
    });

    testWidgets('el NIT guardado se muestra con puntos', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(
          clinica: clinicaDePrueba.copyWith(nit: '900123456-7'),
        ),
        FakeClinicaLogoDatasource(),
      );
      expect(
        tester.widget<TextFormField>(campoNit()).controller!.text,
        '900.123.456-7',
      );
    });

    testWidgets('solo acepta dígitos, puntos y guion', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      await tester.enterText(campoNit(), 'ab9 0.0-1');
      await tester.pump();
      expect(
        tester.widget<TextFormField>(campoNit()).controller!.text,
        '90.0-1',
      );
    });
  });

  group('Directorio: horario y visibilidad (D-05)', () {
    const etiquetaHorario = 'Horario de atención (opcional)';
    const ayudaHorario =
        'Se muestra en el directorio. Si lo dejas vacío, no aparece.';
    const etiquetaSwitch = 'Mostrar mi clínica en el directorio';
    const subSwitch =
        'Los dueños de mascotas podrán encontrarla, ver tus datos de contacto '
        'y calificarla.';
    const ayudaApagado =
        'Tu clínica no aparece en el directorio. Tus clientes vinculados '
        'siguen viendo sus mascotas.';

    Finder campoHorario() => find.descendant(
      of: find.widgetWithText(AppTextField, etiquetaHorario),
      matching: find.byType(TextFormField),
    );

    double y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

    testWidgets('el horario va entre Teléfono y NIT con ayuda y contador', (
      tester,
    ) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      expect(find.text(etiquetaHorario), findsOneWidget);
      expect(find.text(ayudaHorario), findsOneWidget);
      expect(find.text('0/200'), findsOneWidget);
      expect(
        y(tester, find.text('Teléfono')) <
            y(tester, find.text(etiquetaHorario)),
        isTrue,
      );
      expect(
        y(tester, find.text(etiquetaHorario)) <
            y(tester, find.text('NIT o cédula (opcional)')),
        isTrue,
      );
      final campo = tester.widget<TextField>(
        find.descendant(of: campoHorario(), matching: find.byType(TextField)),
      );
      expect(campo.maxLength, 200);
      expect(campo.maxLines, 3);
      expect(campo.textCapitalization, TextCapitalization.sentences);
      expect(
        campo.decoration?.hintText,
        'Lun a vie 8 a. m. – 6 p. m. · Sáb 9 a. m. – 1 p. m.',
      );
    });

    testWidgets('escribir más de 200 caracteres se detiene en 200', (
      tester,
    ) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      await tester.enterText(campoHorario(), 'a' * 230);
      await tester.pump();
      expect(
        tester.widget<TextFormField>(campoHorario()).controller!.text.length,
        200,
      );
      expect(find.text('200/200'), findsOneWidget);
    });

    testWidgets('el horario guardado se precarga', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(
          clinica: clinicaDePrueba.copyWith(horario: 'Lun a vie'),
        ),
        FakeClinicaLogoDatasource(),
      );
      expect(
        tester.widget<TextFormField>(campoHorario()).controller!.text,
        'Lun a vie',
      );
    });

    testWidgets('bloque Directorio después del NIT y antes de Guardar', (
      tester,
    ) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      expect(find.text('Directorio'), findsOneWidget);
      expect(find.text(etiquetaSwitch), findsOneWidget);
      expect(find.text(subSwitch), findsOneWidget);
      final nit = y(tester, find.text('NIT o cédula (opcional)'));
      final titulo = y(tester, find.text('Directorio'));
      final fila = y(tester, find.text(etiquetaSwitch));
      final guardar = y(tester, find.text('Guardar cambios'));
      expect(nit < titulo && titulo < fila && fila < guardar, isTrue);
      expect(
        tester.getSemantics(find.text('Directorio')),
        matchesSemantics(label: 'Directorio', isHeader: true),
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    testWidgets('apagar el switch no guarda al instante; Guardar sí', (
      tester,
    ) async {
      final repo = FakeClinicaRepository();
      await _abrir(tester, repo, FakeClinicaLogoDatasource());
      expect(find.text(ayudaApagado), findsNothing);
      await _tocar(tester, find.byType(Switch));
      expect(repo.llamadasActualizar, isEmpty);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text(ayudaApagado), findsOneWidget);
      await tester.enterText(campoHorario(), ' Lun a vie 8 a. m. – 6 p. m. ');
      await _tocar(tester, find.text('Guardar cambios'));
      final llamada = repo.llamadasActualizar.single;
      expect(llamada['visibleEnDirectorio'], isFalse);
      expect(llamada['horario'], ' Lun a vie 8 a. m. – 6 p. m. ');
    });

    testWidgets('encender de nuevo oculta la ayuda de apagado', (tester) async {
      await _abrir(
        tester,
        FakeClinicaRepository(
          clinica: clinicaDePrueba.copyWith(visibleEnDirectorio: false),
        ),
        FakeClinicaLogoDatasource(),
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text(ayudaApagado), findsOneWidget);
      await _tocar(tester, find.byType(Switch));
      expect(find.text(ayudaApagado), findsNothing);
    });

    testWidgets('la fila del switch es un nodo fusionado y alto de 48', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
      );
      final fila = find.ancestor(
        of: find.text(etiquetaSwitch),
        matching: find.byType(MergeSemantics),
      );
      expect(fila, findsOneWidget);
      expect(
        find.descendant(of: fila, matching: find.byType(Switch)),
        findsOneWidget,
      );
      expect(tester.getSize(fila).height, greaterThanOrEqualTo(48));
      final nodo = tester.getSemantics(find.byType(Switch));
      expect(nodo.label, contains(etiquetaSwitch));
      expect(nodo, isSemantics(hasToggledState: true, isToggled: true));
      handle.dispose();
    });

    testWidgets('no administrador: horario y switch deshabilitado', (
      tester,
    ) async {
      final repo = FakeClinicaRepository(
        clinica: clinicaDePrueba.copyWith(
          horario: 'Lun a vie 8 a. m. – 6 p. m.',
          visibleEnDirectorio: false,
        ),
      );
      await _abrir(
        tester,
        repo,
        FakeClinicaLogoDatasource(),
        perfil: vetColegaProfile,
      );
      expect(find.text('Lun a vie 8 a. m. – 6 p. m.'), findsOneWidget);
      expect(find.text(etiquetaSwitch), findsOneWidget);
      final s = tester.widget<Switch>(find.byType(Switch));
      expect(s.value, isFalse);
      expect(s.onChanged, isNull);
      expect(find.text('Guardar cambios'), findsNothing);
      expect(find.byType(AppTextField), findsNothing);
      await tester.tap(find.byType(Switch), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repo.llamadasActualizar, isEmpty);
    });

    testWidgets('no administrador sin horario no muestra la fila', (
      tester,
    ) async {
      await _abrir(
        tester,
        FakeClinicaRepository(),
        FakeClinicaLogoDatasource(),
        perfil: vetColegaProfile,
      );
      expect(find.text('Horario de atención'), findsNothing);
      expect(find.text(etiquetaHorario), findsNothing);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    testWidgets('tema oscuro: sin excepciones y textos nuevos en ColoresTema', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (retryCount, error) => null,
          overrides: _overrides(
            FakeClinicaRepository(
              clinica: clinicaDePrueba.copyWith(visibleEnDirectorio: false),
            ),
            FakeClinicaLogoDatasource(),
            vetProfile,
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const DatosClinicaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final texto in [subSwitch, ayudaApagado]) {
        final f = find.text(texto);
        expect(f, findsOneWidget);
        final color = tester.widget<Text>(f).style?.color;
        expect(color, ColoresTema.textoTenue(tester.element(f)));
        expect(color, isNot(AppColors.textMuted));
      }
    });
  });

  // W-09: every secondary/muted text of the screen (including the lines
  // older than Phase 9) follows the theme instead of light-only constants.
  group('W-09: textos secundarios y tenues según el tema', () {
    const etiquetasLectura = [
      'Nombre de la clínica',
      'Ciudad',
      'Dirección',
      'Teléfono',
      'Horario de atención',
    ];
    const ayudaLogo =
        'Aparece en el carné de vacunación que compartes con los dueños.';
    const guardadoOculto =
        'Guardado. Se mostrará cuando actives Pro o Clínica.';
    const pistaPlan = 'El logo se muestra en Pro y Clínica.';

    Future<void> abrirConTema(
      WidgetTester tester,
      ThemeData tema, {
      AuthProfile perfil = vetProfile,
      MiPlan? plan,
      String? logoPath,
    }) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (retryCount, error) => null,
          overrides: _overrides(
            FakeClinicaRepository(
              clinica: clinicaDePrueba.copyWith(
                horario: 'Lun a vie 8 a. m. – 6 p. m.',
                logoPath: logoPath,
              ),
            ),
            FakeClinicaLogoDatasource(),
            perfil,
            plan: plan,
          ),
          child: MaterialApp(theme: tema, home: const DatosClinicaScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Color? colorDe(WidgetTester tester, String texto) {
      final f = find.text(texto);
      expect(f, findsOneWidget, reason: texto);
      return tester.widget<Text>(f).style?.color;
    }

    Color? iconoDePista(WidgetTester tester) {
      final fila = find
          .ancestor(of: find.text(pistaPlan), matching: find.byType(Row))
          .first;
      return tester
          .widget<Icon>(
            find.descendant(
              of: fila,
              matching: find.byIcon(Icons.lock_outline),
            ),
          )
          .color;
    }

    // The theme is built inside each test: google_fonts must load within a
    // test zone, never at declaration time.
    for (final oscuro in [true, false]) {
      final nombre = oscuro ? 'oscuro' : 'claro';
      ThemeData tema() => oscuro ? AppTheme.dark : AppTheme.light;

      testWidgets('$nombre: solo lectura usa textoSecundario y textoTenue', (
        tester,
      ) async {
        await abrirConTema(tester, tema(), perfil: vetColegaProfile);
        final contexto = tester.element(find.text(_textoSoloAdmin));
        for (final etiqueta in etiquetasLectura) {
          final color = colorDe(tester, etiqueta);
          expect(
            color,
            ColoresTema.textoSecundario(contexto),
            reason: etiqueta,
          );
          expect(
            color,
            oscuro ? isNot(AppColors.textSecondary) : AppColors.textSecondary,
            reason: etiqueta,
          );
        }
        final soloAdmin = colorDe(tester, _textoSoloAdmin);
        expect(soloAdmin, ColoresTema.textoTenue(contexto));
        expect(
          soloAdmin,
          oscuro ? isNot(AppColors.textMuted) : AppColors.textMuted,
        );
      });

      testWidgets('$nombre: ayuda del logo, guardado y pista usan textoTenue', (
        tester,
      ) async {
        await abrirConTema(
          tester,
          tema(),
          plan: planGratis.copyWith(logoGuardado: true),
          logoPath: 'cli-1/logo-1.jpg',
        );
        final contexto = tester.element(find.text(ayudaLogo));
        final tenue = ColoresTema.textoTenue(contexto);
        for (final texto in [ayudaLogo, guardadoOculto, pistaPlan]) {
          final color = colorDe(tester, texto);
          expect(color, tenue, reason: texto);
          expect(
            color,
            oscuro ? isNot(AppColors.textMuted) : AppColors.textMuted,
            reason: texto,
          );
        }
        expect(iconoDePista(tester), tenue);
        expect(
          iconoDePista(tester),
          oscuro ? isNot(AppColors.textMuted) : AppColors.textMuted,
        );
      });
    }
  });
}
