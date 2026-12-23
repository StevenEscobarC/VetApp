import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/errors/limite_plan.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/theme/colores_tema.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/media/app_photo_picker.dart';
import 'package:vetapp/core/widgets/status/dosis_estado_chip.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/domain/cierre_cuenta.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/cierre_cuenta_providers.dart';
import 'package:vetapp/features/auth/presentation/screens/cuenta_eliminada_screen.dart';
import 'package:vetapp/features/auth/presentation/screens/eliminar_cuenta_screen.dart';
import 'package:vetapp/features/billing/domain/cobro_failure.dart';
import 'package:vetapp/features/billing/domain/entities/cobro.dart';
import 'package:vetapp/features/billing/domain/entities/cobro_item.dart';
import 'package:vetapp/features/billing/presentation/providers/borrador_cobro_provider.dart';
import 'package:vetapp/features/billing/presentation/providers/cobros_providers.dart';
import 'package:vetapp/features/billing/presentation/screens/cobro_detail_screen.dart';
import 'package:vetapp/features/billing/presentation/screens/cobro_form_screen.dart';
import 'package:vetapp/features/billing/presentation/screens/cobros_screen.dart';
import 'package:vetapp/features/billing/presentation/screens/servicios_screen.dart';
import 'package:vetapp/features/billing/presentation/widgets/anular_cobro_sheet.dart';
import 'package:vetapp/features/billing/presentation/widgets/enviar_cobro_sheet.dart';
import 'package:vetapp/features/billing/presentation/widgets/linea_cobro_tile.dart';
import 'package:vetapp/features/billing/presentation/widgets/marcar_pagada_sheet.dart';
import 'package:vetapp/features/billing/presentation/widgets/producto_cobro_sheet.dart';
import 'package:vetapp/features/billing/presentation/widgets/servicio_chip.dart';
import 'package:vetapp/features/billing/presentation/widgets/servicio_sheet.dart';
import 'package:vetapp/features/billing/presentation/widgets/total_cobro_bar.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/presentation/screens/cuenta_screen.dart';
import 'package:vetapp/features/client_portal/presentation/screens/mis_mascotas_screen.dart';
import 'package:vetapp/features/client_portal/presentation/screens/vincular_screen.dart';
import 'package:vetapp/features/clients/domain/entities/cliente.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/clinic/domain/clinica_failure.dart';
import 'package:vetapp/features/clinic/domain/clinica.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinic/presentation/screens/datos_clinica_screen.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/moderacion_resenas.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/screens/autores_bloqueados_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/clinica_detalle_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/directorio_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/resenas_screen.dart';
import 'package:vetapp/features/directory/presentation/screens/solicitud_cita_screen.dart';
import 'package:vetapp/features/directory/presentation/widgets/contactar_clinica_sheet.dart';
import 'package:vetapp/features/directory/presentation/widgets/reportar_resena_sheet.dart';
import 'package:vetapp/features/directory/presentation/widgets/resena_sheet.dart';
import 'package:vetapp/features/home/domain/resumen_inicio.dart';
import 'package:vetapp/features/home/presentation/screens/inicio_screen.dart';
import 'package:vetapp/features/home/presentation/screens/mas_screen.dart';
import 'package:vetapp/features/home/presentation/screens/sin_perfil_screen.dart';
import 'package:vetapp/features/inventory/domain/entities/movimiento_stock.dart';
import 'package:vetapp/features/inventory/domain/entities/producto.dart';
import 'package:vetapp/features/inventory/domain/inventario_failure.dart';
import 'package:vetapp/features/inventory/presentation/providers/inventario_providers.dart';
import 'package:vetapp/features/inventory/presentation/screens/inventario_screen.dart';
import 'package:vetapp/features/inventory/presentation/screens/producto_detail_screen.dart';
import 'package:vetapp/features/inventory/presentation/screens/producto_form_screen.dart';
import 'package:vetapp/features/inventory/presentation/widgets/ajuste_sheet.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/plan/presentation/plan_textos.dart';
import 'package:vetapp/features/plan/presentation/providers/plan_providers.dart';
import 'package:vetapp/features/plan/presentation/screens/mi_plan_screen.dart';
import 'package:vetapp/features/plan/presentation/widgets/limite_plan_sheet.dart';
import 'package:vetapp/features/plan/presentation/widgets/plan_banner.dart';
import 'package:vetapp/features/plan/presentation/widgets/plan_insignia.dart';
import 'package:vetapp/features/plan/presentation/widgets/prueba_clinica_sheet.dart';
import 'package:vetapp/features/plan/presentation/widgets/uso_contador_tile.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';
import 'package:vetapp/features/team/presentation/screens/acceso_revocado_screen.dart';
import 'package:vetapp/features/team/presentation/screens/equipo_screen.dart';
import 'package:vetapp/features/team/presentation/screens/mi_perfil_screen.dart';
import 'package:vetapp/features/team/presentation/widgets/reasignar_citas_sheet.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';

import 'helpers/auditoria_contraste.dart';
import 'helpers/contraste.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_cierre.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_cobros.dart';
import 'helpers/fake_directorio.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_inicio.dart';
import 'helpers/fake_inventario.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_portal_cliente.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_url_launcher.dart';
import 'helpers/fake_vacunas.dart';

// ---------------------------------------------------------------- harness

/// Lunes 16/11/2026 9:00 a. m. Bogotá.
final _ahora = DateTime.utc(2026, 11, 16, 14);

/// Every repository in memory, so any screen of these features can be pumped.
List<Override> _overrides({
  AuthProfile perfil = vetAdminProfile,
  MiPlan? plan,
  FakeCobrosRepository? cobros,
  FakeInventarioRepository? inventario,
  FakeTeamRepository? equipo,
  FakeClinicaRepository? clinica,
  FakeInicioRepository? inicio,
  FakeCitaRepository? citas,
  FakeVacunaRepository? vacunas,
  FakeDirectorioRepository? directorio,
  FakePortalClienteRepository? portal,
  DateTime? ahora,
}) {
  SharedPreferences.setMockInitialValues({});
  return [
    ...planOverrides(plan: plan),
    ...inicioOverrides(inicio: inicio, citas: citas, clinica: clinica),
    ...directorioOverrides(repo: directorio),
    ...portalOverrides(repo: portal),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: perfil),
    ),
    cobrosRepositoryProvider.overrideWithValue(
      cobros ?? FakeCobrosRepository(),
    ),
    inventarioRepositoryProvider.overrideWithValue(
      inventario ?? FakeInventarioRepository(),
    ),
    teamRepositoryProvider.overrideWithValue(equipo ?? FakeTeamRepository()),
    clinicaLogoDatasourceProvider.overrideWithValue(
      FakeClinicaLogoDatasource(),
    ),
    clienteRepositoryProvider.overrideWithValue(
      FakeClienteRepository(clientes: [_laura]),
    ),
    mascotaRepositoryProvider.overrideWithValue(
      FakeMascotaRepository(mascotas: [mascotaRocky]),
    ),
    mascotaFotoDatasourceProvider.overrideWithValue(
      FakeMascotaFotoDatasource(),
    ),
    vacunaRepositoryProvider.overrideWithValue(
      vacunas ?? FakeVacunaRepository(),
    ),
    recordatoriosServiceProvider.overrideWithValue(FakeRecordatoriosService()),
    lanzadorExternoProvider.overrideWithValue(FakeLanzadorExterno()),
    clockProvider.overrideWithValue(() => ahora ?? _ahora),
  ];
}

const _laura = Cliente(
  id: 'cli1',
  clinicaId: 'cli-1',
  nombre: 'Laura Gómez',
  telefono: '3001112233',
);

Future<void> _pantalla(
  WidgetTester tester,
  ThemeData tema,
  Widget pantalla, {
  List<Override>? overrides,
}) async {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: overrides ?? _overrides(),
      child: MaterialApp.router(
        theme: tema,
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: GoRouter(
          initialLocation: '/',
          routes: [GoRoute(path: '/', builder: (_, _) => pantalla)],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Loose widgets inside a Scaffold.
Future<void> _sueltos(
  WidgetTester tester,
  ThemeData tema,
  List<Widget> hijos, {
  List<Override>? overrides,
}) => _pantalla(
  tester,
  tema,
  Scaffold(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: hijos,
    ),
  ),
  overrides: overrides,
);

/// Opens a sheet from an empty screen.
Future<void> _hoja(
  WidgetTester tester,
  ThemeData tema,
  void Function(BuildContext) abrir, {
  List<Override>? overrides,
}) async {
  await _pantalla(
    tester,
    tema,
    Scaffold(
      body: Builder(
        builder: (context) => GestureDetector(
          onTap: () => abrir(context),
          child: const Text('abrir'),
        ),
      ),
    ),
    overrides: overrides,
  );
  await _tocar(tester, 'abrir');
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

/// Same test in both themes.
void _enAmbos(
  String descripcion,
  Future<void> Function(WidgetTester tester, ThemeData tema) cuerpo,
) {
  testWidgets('$descripcion · oscuro', (t) => cuerpo(t, AppTheme.dark));
  testWidgets('$descripcion · claro', (t) => cuerpo(t, AppTheme.light));
}

// ---------------------------------------------------------------- cobros

const _lineas = [
  CobroItem(
    orden: 1,
    tipo: TipoLinea.servicio,
    descripcion: 'Consulta general',
    cantidad: 1,
    precioUnitarioCop: 50000,
  ),
  CobroItem(
    orden: 2,
    tipo: TipoLinea.producto,
    descripcion: 'Amoxicilina',
    cantidad: 2,
    precioUnitarioCop: 25000,
    productoId: 'p1',
  ),
];

final _pendiente = cobroDePrueba(
  id: 'c1',
  items: _lineas,
  clienteCedula: '1020304050',
  citaId: 'cita-1',
  cotizacionOrigenId: 'q3',
  cotizacionOrigenNumero: 2,
);
final _anulada = cobroDePrueba(
  id: 'c4',
  numero: 9,
  items: _lineas,
  estado: EstadoCobro.anulada,
  anuladaAt: DateTime.utc(2026, 11, 13, 17),
  anuladaPorNombre: 'Ana Ruiz',
  motivoAnulacion: 'Error en el precio',
);
final _cotizacion = cobroDePrueba(
  id: 'q1',
  tipo: TipoCobro.cotizacion,
  numero: 4,
  estado: EstadoCobro.abierta,
  validaHasta: DateTime.utc(2026, 11, 20),
);

FakeCobrosRepository _repoCobros() => FakeCobrosRepository(
  cobros: [
    _pendiente,
    cobroDePrueba(
      id: 'c3',
      numero: 10,
      estado: EstadoCobro.pagada,
      metodoPago: MetodoPago.nequi,
      pagadaEl: DateTime.utc(2026, 11, 2),
    ),
    _anulada,
    _cotizacion,
    cobroDePrueba(
      id: 'q2',
      tipo: TipoCobro.cotizacion,
      numero: 3,
      estado: EstadoCobro.abierta,
      validaHasta: DateTime.utc(2026, 10, 16),
    ),
    cobroDePrueba(
      id: 'q3',
      tipo: TipoCobro.cotizacion,
      numero: 2,
      estado: EstadoCobro.convertida,
    ),
  ],
  servicios: [servicioDePrueba()],
  resumenData: const ResumenCobros(
    cobradoMes: 3850000,
    porCobrar: 450000,
    pendientes: 1,
  ),
);

CobroFormScreen _form({String? clienteId}) => CobroFormScreen(
  prefill: (
    modo: ModoFormCobro.nuevo,
    tipo: TipoCobro.cuentaCobro,
    clienteId: clienteId,
    mascotaId: null,
    citaId: null,
    consultaId: null,
    origenId: null,
  ),
);

LineaCobroTile _linea({String? error, String? aviso, bool bloqueada = false}) =>
    LineaCobroTile(
      linea: const LineaBorrador(
        key: 'l1',
        tipo: TipoLinea.producto,
        descripcion: 'Amoxicilina',
        precioUnitarioCop: 25000,
        precioBaseCop: 25000,
        productoId: 'p1',
        stock: 3,
      ),
      onCantidad: (_) {},
      onPrecio: (_) {},
      onDescripcion: (_) {},
      onQuitar: () {},
      notaStock: 'Hay 3 frascos',
      errorStock: error,
      avisoStock: aviso,
      pasosBloqueados: bloqueada,
    );

// ---------------------------------------------------------------- inventario

final _productos = [
  productoDePrueba(id: 'p1', precioVentaCop: 85000, costoCop: 40000),
  productoDePrueba(id: 'p2', nombre: 'Gasas', cantidad: 0),
  productoDePrueba(id: 'p3', nombre: 'Suero', cantidad: 1),
  productoDePrueba(
    id: 'p4',
    nombre: 'Rabia',
    vencimiento: DateTime.utc(2026, 11, 25),
  ),
  productoDePrueba(
    id: 'p5',
    nombre: 'Triple',
    vencimiento: DateTime.utc(2026, 10, 1),
  ),
];

FakeInventarioRepository _repoInventario({Object? errorMover}) =>
    FakeInventarioRepository(
      productos: _productos,
      resumenData: const ResumenInventario(bajos: 2, porVencer: 1),
      errorMover: errorMover,
      movimientos: [
        for (final (i, delta) in [10, -3].indexed)
          MovimientoStock(
            id: 'm$i',
            productoId: 'p1',
            delta: delta,
            cantidadResultante: 5,
            motivo: MotivoMovimiento.compra,
            origen: 'ajuste',
            autorNombre: 'Ana',
            creadoEn: DateTime(2026, 10, 31, 10, 5),
          ),
      ],
    );

// ---------------------------------------------------------------- directorio

const _sol = ClinicaDirectorio(
  id: 'c1',
  nombre: 'Clínica Sol',
  ciudad: 'Bogotá',
  direccion: 'Calle 1 # 2-3',
  telefono: '300 123 4567',
  horario: 'Lunes a viernes, 8 a 5',
  calificacion: 4.6,
  numResenas: 12,
);

Resena _resena(String id, {bool mia = false, bool oculta = false}) => Resena(
  id: id,
  autor: 'Ana P.',
  estrellas: 4,
  comentario: 'Muy buena atención',
  creadaEn: DateTime.utc(2026, 11, 1),
  actualizadaEn: DateTime.utc(2026, 11, 2),
  esMia: mia,
  oculta: oculta,
);

FakeDirectorioRepository _repoDirectorio() {
  final resenas = [_resena('r0', mia: true), _resena('r1'), _resena('r2')];
  return FakeDirectorioRepository(
    clinicas: [_sol],
    detalles: {
      'c1': DetalleClinica(
        clinica: _sol,
        vinculado: true,
        miResena: resenas.first,
        recientes: resenas.sublist(1),
        totalResenas: 12,
      ),
    },
    resenasPorClinica: {'c1': resenas},
  );
}

FakePortalClienteRepository _repoPortal() => FakePortalClienteRepository(
  grupos: [
    GrupoMisMascotas(
      clinica: const ClinicaVinculada(
        id: 'c1',
        nombre: 'Clínica Sol',
        ciudad: 'Bogotá',
        telefono: '',
        enDirectorio: true,
      ),
      mascotas: [
        MascotaCliente(
          id: 'm-luna',
          nombre: 'Luna',
          especie: 'perro',
          fechaNacimiento: DateTime(2023),
        ),
      ],
      citas: [
        for (final (i, estado) in [
          'solicitada',
          'confirmada',
          'cancelada',
        ].indexed)
          CitaCliente(
            id: 'cita-$i',
            fechaHora: deBogota(2026, 11, 20 + i, 14),
            estado: estado,
            franjaPreferida: 'tarde',
            motivo: 'Control',
            motivoRechazo: estado == 'cancelada' ? 'Agenda llena' : null,
            rechazada: estado == 'cancelada',
            esSolicitud: true,
            nombresMascotas: const ['Luna'],
          ),
      ],
    ),
  ],
);

List<Override> _cliente() => _overrides(
  perfil: clienteProfile,
  directorio: _repoDirectorio(),
  portal: _repoPortal(),
);

// ---------------------------------------------------------------- fuente

/// Light-only tokens: fine inside a fixed pair, invisible on a themed one.
final _soloClaro = RegExp(
  r'AppColors\.(textMuted|textSecondary|foreground|success|'
  r'primaryText|primaryStrong|surfaceMuted|surface|background|border|'
  r'warning|destructive)\b',
);

/// Files whose fixed pairs read well in both themes (fill and content fixed).
const _paresFijos = {
  'dosis_estado_chip.dart',
  'estado_cobro_chip.dart',
  'insignia_stock.dart',
  'plan_insignia.dart',
  'rol_badge.dart',
  'plan_banner.dart',
  'resumen_bajos_strip.dart',
  'stock_bajo_card.dart',
  // Solo la caja de solo lectura, la pastilla de bajos y el aviso sin red.
  'mi_plan_screen.dart',
  'mas_screen.dart',
  'cobro_form_screen.dart',
  // Círculos de acceso rápido: relleno fijo con icono blanco.
  'accesos_rapidos.dart',
  // Ya eligen el gemelo oscuro según el tema.
  'inicio_colores.dart',
  'proximas_citas.dart',
};

void main() {
  test('fuente: sin colores solo claros fuera de los pares fijos', () {
    const features = [
      'billing',
      'inventory',
      'plan',
      'team',
      'clinic',
      'home',
      'directory',
      'client_portal',
    ];
    final archivos = [
      File('lib/core/widgets/media/app_photo_picker.dart'),
      for (final f in features)
        ...Directory(
          'lib/features/$f/presentation',
        ).listSync(recursive: true).whereType<File>(),
    ].where((f) => f.path.endsWith('.dart'));
    expect([
      for (final f in archivos)
        if (!_paresFijos.contains(f.uri.pathSegments.last))
          for (final (i, linea) in f.readAsLinesSync().indexed)
            if (_soloClaro.hasMatch(linea))
              '${f.uri.pathSegments.last}:${i + 1} ${linea.trim()}',
    ], isEmpty);
  });

  group('cobros', () {
    _enAmbos('lista de cuentas de cobro', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const CobrosScreen(),
        overrides: _overrides(cobros: _repoCobros()),
      );
      expect(find.text('Anulada'), findsOneWidget);
      auditarContraste(tester, minimo: 15);
    });

    _enAmbos('lista de cotizaciones', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const CobrosScreen(tipoInicial: TipoCobro.cotizacion),
        overrides: _overrides(cobros: _repoCobros()),
      );
      auditarContraste(tester, minimo: 15);
    });

    _enAmbos('listas vacías', (tester, tema) async {
      await _pantalla(tester, tema, const CobrosScreen());
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('nada por cobrar', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const CobrosScreen(),
        overrides: _overrides(
          cobros: FakeCobrosRepository(
            cobros: [cobroDePrueba(estado: EstadoCobro.pagada)],
          ),
        ),
      );
      await tester.tap(find.textContaining('Pendientes').last);
      await tester.pumpAndSettle();
      expect(find.text('Nada por cobrar'), findsOneWidget);
      auditarContraste(tester, minimo: 5);
    });

    for (final c in [_pendiente, _anulada, _cotizacion]) {
      _enAmbos('detalle ${c.numeroTexto}', (tester, tema) async {
        await _pantalla(
          tester,
          tema,
          CobroDetailScreen(cobroId: c.id),
          overrides: _overrides(cobros: _repoCobros()),
        );
        expect(find.text('Detalle'), findsOneWidget);
        auditarContraste(tester, minimo: 10);
      });
    }

    _enAmbos('formulario sin cliente ni servicios', (tester, tema) async {
      await _pantalla(tester, tema, _form());
      expect(find.text('Elige el cliente'), findsOneWidget);
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('formulario con línea y sin conexión', (tester, tema) async {
      final repo = FakeCobrosRepository(
        servicios: [servicioDePrueba()],
        errorCrear: const CobroFailure('x', tipo: ErrorCobro.sinConexion),
      );
      await _pantalla(
        tester,
        tema,
        _form(clienteId: 'cli1'),
        overrides: _overrides(cobros: repo),
      );
      await _tocar(tester, 'Consulta · \$ 50.000');
      auditarContraste(tester, minimo: 12);
      await _tocar(tester, 'Emitir cuenta de cobro');
      auditarContraste(tester, minimo: 12);
      await _tocar(tester, 'Emitir');
      expect(find.text('Descartar'), findsOneWidget);
      auditarContraste(tester, minimo: 12);
    });

    _enAmbos('formulario con error del servidor', (tester, tema) async {
      final repo = FakeCobrosRepository(
        servicios: [servicioDePrueba()],
        errorCrear: const CobroFailure('x'),
      );
      await _pantalla(
        tester,
        tema,
        _form(clienteId: 'cli1'),
        overrides: _overrides(cobros: repo),
      );
      await _tocar(tester, 'Consulta · \$ 50.000');
      await _tocar(tester, 'Emitir cuenta de cobro');
      await _tocar(tester, 'Emitir');
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      auditarContraste(tester, minimo: 12);
    });

    _enAmbos('elegir cliente', (tester, tema) async {
      await _pantalla(tester, tema, _form());
      await _tocar(tester, 'Elige el cliente');
      expect(find.text('Laura Gómez'), findsOneWidget);
      auditarContraste(tester, minimo: 8);
      await tester.enterText(find.byType(TextField).last, 'zzz');
      await tester.pumpAndSettle();
      expect(find.textContaining('No encontramos clientes'), findsOneWidget);
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('línea, chip y barra de total', (tester, tema) async {
      await _sueltos(tester, tema, [
        _linea(error: 'Solo quedan 3 frascos'),
        _linea(aviso: 'Puede que ya no haya 3 frascos', bloqueada: true),
        ServicioChip(nombre: 'Baño', precio: '\$ 40.000', onTap: () {}),
        for (final habilitado in [true, false])
          TotalCobroBar(
            totalCop: 120000,
            etiquetaCta: 'Emitir cuenta de cobro',
            onPressed: () {},
            habilitado: habilitado,
            ayuda: 'Se resta del inventario',
            error: 'Elige el cliente',
          ),
      ]);
      auditarContraste(tester, minimo: 25);
    });

    _enAmbos('servicios con y sin datos', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const ServiciosScreen(),
        overrides: _overrides(cobros: _repoCobros()),
      );
      expect(find.text('Consulta'), findsOneWidget);
      auditarContraste(tester, minimo: 4);
    });

    _enAmbos('servicios vacío', (tester, tema) async {
      await _pantalla(tester, tema, const ServiciosScreen());
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('hoja anular con error', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showAnularCobroSheet(c, _pendiente),
        overrides: _overrides(
          cobros: FakeCobrosRepository(
            cobros: [_pendiente],
            errorAnular: const CobroFailure('x'),
          ),
        ),
      );
      auditarContraste(tester, minimo: 6);
      await tester.enterText(find.byType(TextField), 'Error en el precio');
      await tester.pump();
      await _tocar(tester, 'Anular');
      expect(find.text('No pudimos anular. Intenta de nuevo.'), findsOneWidget);
      auditarContraste(tester, minimo: 6);
    });

    _enAmbos('hoja marcar pagada con error', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showMarcarPagadaSheet(c, _pendiente),
        overrides: _overrides(
          cobros: FakeCobrosRepository(
            cobros: [_pendiente],
            errorPagar: const CobroFailure('x'),
          ),
        ),
      );
      await _tocar(tester, 'Nequi');
      await _tocar(tester, 'Confirmar pago');
      expect(find.textContaining('No pudimos'), findsOneWidget);
      auditarContraste(tester, minimo: 10);
    });

    _enAmbos('hoja enviar', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showEnviarCobroSheet(c, _pendiente),
        overrides: _overrides(cobros: _repoCobros()),
      );
      expect(find.text('Para Laura Gómez'), findsOneWidget);
      auditarContraste(tester, minimo: 6);
    });

    _enAmbos('hoja agregar producto', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showProductoCobroSheet(c, esCuentaCobro: true),
        overrides: _overrides(inventario: _repoInventario()),
      );
      expect(find.text('Gasas'), findsOneWidget);
      auditarContraste(tester, minimo: 10);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Gasas'), findsNothing);
      auditarContraste(tester, minimo: 3);
    });

    _enAmbos('hoja servicio', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showServicioSheet(c, servicio: servicioDePrueba()),
      );
      auditarContraste(tester, minimo: 5);
    });
  });

  group('inventario', () {
    _enAmbos('lista, bajos y vence pronto', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const InventarioScreen(),
        overrides: _overrides(inventario: _repoInventario()),
      );
      expect(find.text('Ver bajos'), findsOneWidget);
      auditarContraste(tester, minimo: 30);
      await _tocar(tester, 'Ver bajos');
      auditarContraste(tester, minimo: 15);
    });

    _enAmbos('vacíos', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const InventarioScreen(),
        overrides: _overrides(
          inventario: FakeInventarioRepository(productos: [_productos.first]),
        ),
      );
      await tester.tap(find.textContaining('Bajos'));
      await tester.pumpAndSettle();
      expect(find.text('Nada por reabastecer'), findsOneWidget);
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('detalle con historial', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const ProductoDetailScreen(productoId: 'p1'),
        overrides: _overrides(inventario: _repoInventario()),
      );
      auditarContraste(tester, minimo: 20);
    });

    _enAmbos('detalle sin movimientos', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const ProductoDetailScreen(productoId: 'p5'),
        overrides: _overrides(
          inventario: FakeInventarioRepository(productos: _productos),
        ),
      );
      expect(find.text('Aún no hay movimientos.'), findsOneWidget);
      auditarContraste(tester, minimo: 10);
    });

    _enAmbos('formulario con detalles', (tester, tema) async {
      await _pantalla(tester, tema, const ProductoFormScreen());
      await _tocar(tester, 'Agregar más detalles');
      auditarContraste(tester, minimo: 20);
    });

    _enAmbos('formulario de edición', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const ProductoFormScreen(productoId: 'p1'),
        overrides: _overrides(inventario: _repoInventario()),
      );
      expect(find.text('Amoxicilina'), findsWidgets);
      auditarContraste(tester, minimo: 10);
    });

    _enAmbos('hoja ajustar stock con error', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => mostrarAjusteSheet(
          c,
          producto: _productos.first,
          motivoInicial: MotivoMovimiento.compra,
        ),
        overrides: _overrides(
          inventario: _repoInventario(errorMover: const InventarioFailure('x')),
        ),
      );
      auditarContraste(tester, minimo: 8);
      await tester.enterText(find.byType(TextField), '4');
      await tester.pump();
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      auditarContraste(tester, minimo: 8);
    });
  });

  group('plan', () {
    for (final (nombre, plan) in [
      ('gratis al tope', planGratisAlTope),
      ('prueba pro', planProTrial),
      ('fundador', planProPagadoFundador),
      ('gracia', planGracia),
      ('solo lectura', planSoloLectura),
    ]) {
      _enAmbos('mi plan: $nombre', (tester, tema) async {
        await _pantalla(
          tester,
          tema,
          const MiPlanScreen(),
          overrides: [
            ..._overrides(plan: plan),
            soporteWhatsappProvider.overrideWithValue('573000000000'),
          ],
        );
        expect(find.text('Plan de interés'), findsOneWidget);
        auditarContraste(tester, minimo: 15);
      });

      _enAmbos('mi plan de un colega: $nombre', (tester, tema) async {
        await _pantalla(
          tester,
          tema,
          const MiPlanScreen(),
          overrides: _overrides(perfil: vetColegaProfile, plan: plan),
        );
        auditarContraste(tester, minimo: 12);
      });
    }

    for (final (nombre, plan) in [
      ('al tope', planGratisAlTope),
      ('gracia', planGracia),
      ('solo lectura', planSoloLectura),
    ]) {
      _enAmbos('banner: $nombre', (tester, tema) async {
        await _pantalla(
          tester,
          tema,
          const Scaffold(body: PlanBanner()),
          overrides: _overrides(plan: plan),
        );
        expect(find.text('Ver mi plan'), findsOneWidget);
        auditarContraste(tester, minimo: 4);
      });
    }

    for (final limite in LimitePlan.values) {
      _enAmbos('hoja de límite: ${limite.name}', (tester, tema) async {
        await _hoja(
          tester,
          tema,
          (c) => mostrarLimitePlanSheet(
            c,
            limite: limite,
            plan: planGratisAlTope,
            esAdmin: true,
          ),
        );
        auditarContraste(tester, minimo: 4);
      });
    }

    _enAmbos('hoja prueba Clínica', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => mostrarPruebaClinicaSheet(c, miembros: 5, activar: () async {}),
      );
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('insignias', (tester, tema) async {
      await _sueltos(tester, tema, [
        for (final e in EstiloPlan.values)
          PlanInsignia(texto: e.name, estilo: e),
      ]);
      auditarContraste(tester, minimo: EstiloPlan.values.length * 2);
    });

    _enAmbos('la barra de uso se distingue de su fondo', (tester, tema) async {
      await _sueltos(tester, tema, const [
        UsoContadorTile(
          icono: Icons.pets_outlined,
          texto: '10 de 50',
          progreso: 0.2,
          ayuda: 'Te quedan 40',
        ),
        UsoContadorTile(
          icono: Icons.pets_outlined,
          texto: '48 de 50',
          progreso: 0.96,
        ),
      ]);
      auditarContraste(tester, minimo: 5);
      for (final barra in tester.widgetList<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      )) {
        expect(
          razonContraste(barra.color!, barra.backgroundColor!),
          greaterThanOrEqualTo(3),
          reason: 'barra al ${barra.value}',
        );
      }
    });
  });

  group('equipo y clínica', () {
    _enAmbos('acceso revocado', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const AccesoRevocadoScreen(),
        overrides: _overrides(perfil: vetRetiradoProfile),
      );
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('equipo con código y retirados', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const EquipoScreen(),
        overrides: _overrides(
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis, miembroRetirado],
          )..invitacion = invitacionFixture,
          // Código por vencer: usa el color de aviso.
          ahora: invitacionFixture.expiraEn.subtract(const Duration(hours: 2)),
        ),
      );
      await _tocar(tester, 'Retirados (1)');
      expect(find.text('Retirado'), findsOneWidget);
      auditarContraste(tester, minimo: 20);
      await tester.tap(find.textContaining('Luis Gómez'));
      await tester.pumpAndSettle();
      expect(find.text('Hacer administrador'), findsOneWidget);
      auditarContraste(tester, minimo: 20);
    });

    _enAmbos('equipo de una sola persona', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const EquipoScreen(),
        overrides: _overrides(
          equipo: FakeTeamRepository(miembrosFixture: [miembroAna]),
          plan: planClinicaTrial,
        ),
      );
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('equipo visto por un colega', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const EquipoScreen(),
        overrides: _overrides(
          perfil: vetColegaProfile,
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis],
          ),
        ),
      );
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('hoja reasignar citas', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => elegirDestinoCitas(
          c,
          nombre: 'Marta Ruiz',
          n: 3,
          candidatos: [miembroAna, miembroLuis],
          yoId: 'vet-1',
        ),
      );
      auditarContraste(tester, minimo: 8);
    });

    _enAmbos('mi perfil', (tester, tema) async {
      await _pantalla(tester, tema, const MiPerfilScreen());
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('datos de la clínica con error', (tester, tema) async {
      final repo = FakeClinicaRepository();
      await _pantalla(
        tester,
        tema,
        const DatosClinicaScreen(),
        overrides: _overrides(clinica: repo),
      );
      auditarContraste(tester, minimo: 10);
      repo.error = const ClinicaFailure('No pudimos guardar los datos.');
      await tester.enterText(find.byType(TextFormField).first, 'El Roble');
      await tester.pump();
      await _tocar(tester, 'Guardar cambios');
      expect(find.text('No pudimos guardar los datos.'), findsOneWidget);
      auditarContraste(tester, minimo: 10);
    });

    _enAmbos('datos de la clínica de un colega', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const DatosClinicaScreen(),
        overrides: _overrides(perfil: vetColegaProfile),
      );
      auditarContraste(tester, minimo: 5);
    });
  });

  group('inicio y más', () {
    _enAmbos('inicio con avisos', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const Scaffold(body: InicioScreen()),
        overrides: _overrides(
          inventario: _repoInventario(),
          inicio: FakeInicioRepository(
            resumenData: const ResumenInicio(
              consultasMes: 42,
              ingresosMes: 3849999,
              pacientesNuevos: 7,
            ),
          ),
          vacunas: FakeVacunaRepository(
            resumenData: const ResumenVacunas(
              vencidas: 3,
              proximas: 5,
              ocultasAntiguas: 0,
            ),
          ),
          clinica: FakeClinicaRepository(
            clinica: const Clinica(
              id: 'cli-1',
              nombre: 'El Roble',
              ciudad: 'Medellín',
              direccion: 'Cra 70',
              telefono: '',
              logoPath: null,
              visibleEnDirectorio: false,
            ),
          ),
          citas: FakeCitaRepository(
            citas: [
              Cita(
                id: 'cita-prox',
                clinicaId: 'cli-1',
                clienteId: 'cli1',
                veterinarioId: 'vet-1',
                fechaHora: deBogota(2026, 11, 16, 10),
                duracionMin: 30,
                modalidad: ModalidadCita.consultorio,
                motivo: 'Control',
                estado: EstadoCita.confirmada,
                clienteNombre: 'Laura Gómez',
                mascotas: const [
                  MascotaDeCita(id: 'm1', nombre: 'Luna', especie: 'perro'),
                ],
              ),
            ],
          ),
        ),
      );
      expect(find.text('Revisa qué hay que reabastecer.'), findsOneWidget);
      expect(
        find.text('Tu clínica no aparece en el directorio'),
        findsOneWidget,
      );
      auditarContraste(tester, minimo: 25);
    });

    _enAmbos('inicio vacío', (tester, tema) async {
      await _pantalla(tester, tema, const Scaffold(body: InicioScreen()));
      expect(find.text('No tienes citas próximas.'), findsOneWidget);
      auditarContraste(tester, minimo: 15);
    });

    _enAmbos('más', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const MasScreen(),
        overrides: _overrides(inventario: _repoInventario()),
      );
      expect(find.text('2 bajos'), findsOneWidget);
      auditarContraste(tester, minimo: 20);
    });

    _enAmbos('sin perfil', (tester, tema) async {
      await _pantalla(tester, tema, const SinPerfilScreen());
      auditarContraste(tester, minimo: 2);
    });
  });

  group('directorio y portal del cliente', () {
    for (final (nombre, pantalla, minimo) in <(String, Widget, int)>[
      ('directorio', const DirectorioScreen(), 6),
      ('detalle', const ClinicaDetalleScreen(clinicaId: 'c1'), 15),
      ('reseñas', const ResenasScreen(clinicaId: 'c1'), 8),
      ('solicitar cita', const SolicitudCitaScreen(clinicaId: 'c1'), 8),
      ('mis mascotas', const MisMascotasScreen(), 10),
      ('cuenta', const CuentaScreen(), 4),
      ('vincular', const VincularScreen(), 4),
    ]) {
      _enAmbos(nombre, (tester, tema) async {
        await _pantalla(tester, tema, pantalla, overrides: _cliente());
        auditarContraste(tester, minimo: minimo);
      });
    }

    _enAmbos('hoja contactar', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showContactarClinicaSheet(
          c,
          clinicaNombre: _sol.nombre,
          telefono: _sol.telefono,
        ),
        overrides: _cliente(),
      );
      auditarContraste(tester, minimo: 4);
    });

    _enAmbos('hoja reseña', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showResenaSheet(
          c,
          clinicaId: 'c1',
          clinicaNombre: _sol.nombre,
          existente: _resena('r0', mia: true),
        ),
        overrides: _cliente(),
      );
      auditarContraste(tester, minimo: 8);
    });

    for (final (nombre, mia, puede) in [
      ('mi reseña oculta', true, false),
      ('oculta que se puede reemplazar', true, true),
      ('sin poder calificar', false, false),
    ]) {
      _enAmbos('detalle: $nombre', (tester, tema) async {
        await _pantalla(
          tester,
          tema,
          const ClinicaDetalleScreen(clinicaId: 'c1'),
          overrides: _overrides(
            perfil: clienteProfile,
            directorio: _repoDirectorio()
              ..detalles['c1'] = DetalleClinica(
                clinica: _sol,
                vinculado: true,
                miResena: mia ? _resena('r0', mia: true, oculta: true) : null,
                totalResenas: 2,
                puedeResenar: puede,
              ),
          ),
        );
        auditarContraste(tester, minimo: 15);
      });
    }

    _enAmbos('reseñas de tu clínica, oculta y vacía', (tester, tema) async {
      const pantalla = ResenasScreen(clinicaId: 'c1', propia: true);
      final repo = _repoDirectorio()..detalles.clear();
      await _pantalla(
        tester,
        tema,
        pantalla,
        overrides: _overrides(directorio: repo),
      );
      auditarContraste(tester, minimo: 10);
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      auditarContraste(tester, minimo: 10);
      await _tocar(tester, 'Bloquear autor');
      expect(find.byType(AlertDialog), findsOneWidget);
      auditarContraste(tester, minimo: 12);
      await _tocar(tester, 'Bloquear');
      expect(
        find.textContaining('No hay reseñas para mostrar'),
        findsOneWidget,
      );
      auditarContraste(tester, minimo: 4);
    });

    _enAmbos('autores bloqueados', (tester, tema) async {
      final repo = FakeDirectorioRepository(
        bloqueados: [
          AutorBloqueado(id: 'b1', autor: 'Ana P.', bloqueadoEn: _ahora),
        ],
      );
      await _pantalla(
        tester,
        tema,
        const AutoresBloqueadosScreen(),
        overrides: _overrides(directorio: repo),
      );
      auditarContraste(tester, minimo: 4);
      await _tocar(tester, 'Desbloquear');
      auditarContraste(tester, minimo: 3);
    });

    _enAmbos('hoja reportar con error', (tester, tema) async {
      await _hoja(
        tester,
        tema,
        (c) => showReportarResenaSheet(c, _resena('r1')),
        overrides: _overrides(
          directorio: FakeDirectorioRepository()
            ..errorEscritura = const DirectorioFailure(kTopeReportes),
        ),
      );
      await _tocar(tester, 'Otro motivo');
      await _tocar(tester, 'Enviar reporte');
      expect(find.text(kTopeReportes), findsOneWidget);
      auditarContraste(tester, minimo: 10);
      // El radio se pinta en canvas: el barrido no lo ve.
      final radio = tester.element(find.text('Otro motivo'));
      final fondo = Theme.of(radio).colorScheme.surface;
      for (final color in [
        ColoresTema.acentoFuerte(radio),
        ColoresTema.textoSecundario(radio),
      ]) {
        expect(razonContraste(color, fondo), greaterThanOrEqualTo(3));
      }
    });
  });

  group('eliminar cuenta', () {
    _enAmbos('cerrar la clínica, con error', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const EliminarCuentaScreen(),
        overrides: [
          ..._overrides(),
          ...cierreOverrides(
            FakeCierreRepository(
                const ResumenCuenta(
                  caso: CasoCierre.cierraClinica,
                  clinica: 'Clínica Patitas',
                  pacientes: 12,
                ),
              )
              ..errorEliminar = const CierreFailure(
                'La contraseña no es correcta.',
                MotivoCierre.contrasena,
              ),
          ),
        ],
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.enterText(find.byType(TextFormField), 'x');
      await tester.pump();
      await _tocar(tester, 'Mostrar contraseña');
      auditarContraste(tester, minimo: 20);
      await _tocar(tester, 'Eliminar mi cuenta');
      expect(find.text('La contraseña no es correcta.'), findsOneWidget);
      auditarContraste(tester, minimo: 20);
    });

    _enAmbos('único administrador', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const EliminarCuentaScreen(),
        overrides: [
          ..._overrides(),
          ...cierreOverrides(
            FakeCierreRepository(
              const ResumenCuenta(caso: CasoCierre.adminUnico, colegas: 2),
            ),
          ),
        ],
      );
      auditarContraste(tester, minimo: 5);
    });

    _enAmbos('aviso de cuenta eliminada', (tester, tema) async {
      await _pantalla(
        tester,
        tema,
        const CuentaEliminadaScreen(),
        overrides: [
          ..._overrides(),
          soporteWhatsappProvider.overrideWithValue('570000000000'),
          ...cierreOverrides(FakeCierreRepository()..accesoQuitado = false),
        ],
      );
      await tester.runAsync(
        () =>
            ProviderScope.containerOf(
                  tester.element(find.byType(CuentaEliminadaScreen)),
                )
                .read(cierreCuentaProvider.notifier)
                .terminar(
                  const ResultadoCierre(
                    accesoPendiente: true,
                    clinicaCerrada: true,
                  ),
                ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Escribir a soporte'), findsOneWidget);
      auditarContraste(tester, minimo: 8);
    });
  });

  group('compartidos', () {
    _enAmbos('chips de dosis y foto vacía', (tester, tema) async {
      await _sueltos(tester, tema, [
        for (final e in DosisEstado.values) DosisEstadoChip(estado: e),
        AppPhotoPicker(onTomarFoto: () {}, onElegirGaleria: () {}),
      ]);
      auditarContraste(tester, minimo: DosisEstado.values.length * 2 + 3);
    });

    _enAmbos('el hueco de la foto sigue el tema', (tester, tema) async {
      await _sueltos(tester, tema, const [AppPhotoPicker()]);
      final hueco = tester.element(find.byIcon(Icons.pets));
      final caja = tester.widget<Container>(
        find
            .ancestor(
              of: find.byIcon(Icons.pets),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (caja.decoration! as BoxDecoration).color,
        ColoresTema.superficieSuave(hueco),
      );
    });
  });
}
