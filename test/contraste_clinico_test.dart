import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vetapp/core/data/clock_provider.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_spacing.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/presentation/agenda_routes.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/appointments/presentation/providers/recordatorios_providers.dart';
import 'package:vetapp/features/appointments/presentation/screens/recordatorios_screen.dart';
import 'package:vetapp/features/appointments/presentation/widgets/asignar_veterinario_sheet.dart';
import 'package:vetapp/features/appointments/presentation/widgets/cita_card.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/billing/presentation/providers/cobros_providers.dart';
import 'package:vetapp/features/clients/presentation/clientes_routes.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/clinical_history/domain/entities/consulta.dart';
import 'package:vetapp/features/clinical_history/presentation/providers/consultas_providers.dart';
import 'package:vetapp/features/clinical_history/presentation/widgets/historia_clinica_timeline.dart';
import 'package:vetapp/features/patients/domain/entities/peso_registro.dart';
import 'package:vetapp/features/patients/presentation/pacientes_routes.dart';
import 'package:vetapp/features/patients/presentation/providers/mascota_foto_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/team/presentation/providers/team_providers.dart';
import 'package:vetapp/features/vaccination/domain/entities/carne.dart';
import 'package:vetapp/features/vaccination/domain/entities/protocolo.dart';
import 'package:vetapp/features/vaccination/presentation/providers/vacuna_providers.dart';
import 'package:vetapp/features/vaccination/presentation/screens/protocolos_screen.dart';
import 'package:vetapp/features/vaccination/presentation/vacunacion_routes.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/anular_dosis_sheet.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/compartir_carne_sheet.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/mascota_search_sheet.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/protocolo_edit_sheet.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/proxima_preview.dart';
import 'package:vetapp/features/vaccination/presentation/widgets/vacunas_pendientes_card.dart';

import 'helpers/barrido_contraste.dart';
import 'helpers/fake_auth.dart';
import 'helpers/fake_citas.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_cobros.dart';
import 'helpers/fake_consultas.dart';
import 'helpers/fake_fotos.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_plan.dart';
import 'helpers/fake_recordatorios.dart';
import 'helpers/fake_team.dart';
import 'helpers/fake_vacunas.dart';

// ---------------------------------------------------------------- harness

typedef _Montar = Future<void> Function(WidgetTester tester, ThemeData tema);

/// Runs the same case in light and dark: [montar] leaves the screen in the
/// wanted state and [textos] proves that state is on screen.
void _caso(String nombre, _Montar montar, {required List<String> textos}) {
  for (final oscuro in [false, true]) {
    testWidgets('$nombre (oscuro: $oscuro)', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await montar(tester, oscuro ? AppTheme.dark : AppTheme.light);
      esperarPantallaAA(tester, textos: textos);
    });
  }
}

/// Boots the feature routes at [inicial], or [hijo] inside a Scaffold.
Future<void> _abrir(
  WidgetTester tester,
  ThemeData tema, {
  String inicial = '/',
  Widget? hijo,
  FakeCitaRepository? citas,
  FakeClienteRepository? clientes,
  FakeMascotaRepository? mascotas,
  FakeVacunaRepository? vacunas,
  FakeConsultaRepository? consultas,
  FakeTeamRepository? equipo,
  bool permiso = true,
  AuthProfile perfil = vetProfile,
  MiPlan? plan,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...planOverrides(plan: plan ?? planBeta),
        authProfileProvider.overrideWith(
          () => FakeAuthProfileNotifier(profile: perfil),
        ),
        clockProvider.overrideWithValue(() => deBogota(2026, 9, 30, 9, 35)),
        citaRepositoryProvider.overrideWithValue(citas ?? FakeCitaRepository()),
        clienteRepositoryProvider.overrideWithValue(
          clientes ??
              FakeClienteRepository(clientes: [clienteRita, clientePedro]),
        ),
        mascotaRepositoryProvider.overrideWithValue(
          mascotas ??
              FakeMascotaRepository(mascotas: [mascotaRocky, mascotaLuna]),
        ),
        mascotaFotoDatasourceProvider.overrideWithValue(
          FakeMascotaFotoDatasource(),
        ),
        vacunaRepositoryProvider.overrideWithValue(
          vacunas ?? FakeVacunaRepository(),
        ),
        consultaRepositoryProvider.overrideWithValue(
          consultas ?? FakeConsultaRepository(),
        ),
        teamRepositoryProvider.overrideWithValue(
          equipo ?? FakeTeamRepository(miembrosFixture: [miembroAna]),
        ),
        cobrosRepositoryProvider.overrideWithValue(FakeCobrosRepository()),
        recordatoriosServiceProvider.overrideWithValue(
          FakeRecordatoriosService()..permiso = permiso,
        ),
      ],
      child: MaterialApp.router(
        theme: tema,
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: GoRouter(
          initialLocation: inicial,
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) =>
                  Scaffold(body: SingleChildScrollView(child: hijo)),
            ),
            GoRoute(
              path: '/recordatorios',
              builder: (_, _) => const RecordatoriosScreen(),
            ),
            GoRoute(
              path: '/protocolos',
              builder: (_, _) => const ProtocolosScreen(),
            ),
            agendaRoute,
            clientesRoute,
            pacientesRoute,
            ...vacunacionRoutes,
          ],
        ),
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

/// A button that opens a sheet with [abrir].
Widget _lanzador(void Function(BuildContext context) abrir) => Builder(
  builder: (context) => GestureDetector(
    onTap: () => abrir(context),
    child: const SizedBox(height: 60, child: Text('ABRIR')),
  ),
);

// ---------------------------------------------------------------- fixtures

final _enviado = deBogota(2026, 9, 29, 18);

/// Same vet, overlapping [citaLunaHoy], reminder already sent.
final _cruzada = citaRockyLunaHoy.copyWith(
  fechaHora: deBogota(2026, 9, 30, 10, 45),
  recordatorioEnviadoAt: _enviado,
);

/// Assigned to somebody who is no longer in the team.
final _huerfana = citaColegaFixture.copyWith(
  veterinarioId: 'vet-9',
  veterinarioNombre: 'Marta Ruiz',
  fechaHora: deBogota(2026, 9, 30, 16),
);

SolicitudCita _solicitud() => SolicitudCita(
  id: 's-1',
  fechaPreferida: deBogota(2026, 10, 9, 14),
  franja: FranjaSolicitud.tarde,
  motivo: 'Control',
  recibidaEn: deBogota(2026, 9, 29, 10),
  clienteNombre: 'Rita Gómez',
  mascotas: const [
    MascotaDeCita(id: 'm-luna', nombre: 'Luna', especie: 'perro'),
  ],
  veterinarioId: 'vet-1',
);

const _polivalente = Protocolo(
  codigo: 'polivalente',
  nombre: 'Polivalente',
  tipo: TipoDosis.vacuna,
  especies: ['perro'],
  edadMinDias: 42,
  dosisSerie: 3,
  intervaloSerieDias: 21,
  intervaloRefuerzoDias: 365,
  opcionesDuracionDias: [365],
  personalizado: true,
  esSemilla: true,
  activo: true,
);

const _vetRetirado = VeterinarioDosis(
  nombre: 'Laura Gómez',
  matricula: '12345',
  activo: false,
);

DosisCarne _dosis({bool anulada = false}) => DosisCarne(
  id: anulada ? 'd-0' : 'd-1',
  codigoProtocolo: 'polivalente',
  biologicoNombre: 'Polivalente',
  tipo: TipoDosis.vacuna,
  fechaAplicacion: DateTime.utc(2026, 8, anulada ? 1 : 30),
  etiquetaDosis: 'Dosis 1 de 3',
  esUltima: !anulada,
  producto: 'Nobivac',
  lote: 'A123',
  externa: false,
  esRefuerzo: false,
  anulada: anulada,
  motivoAnulacion: anulada ? 'Error de registro' : null,
  anuladaAt: anulada ? DateTime.utc(2026, 8, 2) : null,
  veterinario: _vetRetirado,
);

Carne _carne(EstadoCarne? estado, {String telefono = '3001234567'}) => Carne(
  hoy: DateTime.utc(2026, 9, 30),
  mascotaId: 'm-1',
  mascotaNombre: 'Rocky',
  especie: 'perro',
  raza: 'Labrador',
  duenoNombre: 'Rita Gómez',
  duenoTelefono: telefono,
  clinicaNombre: 'Clínica Patitas',
  clinicaCiudad: 'Bogotá',
  biologicos: [
    if (estado != null)
      BiologicoCarne(
        codigoProtocolo: 'polivalente',
        biologicoNombre: 'Polivalente',
        tipo: TipoDosis.vacuna,
        ultimaDosisId: 'd-1',
        ultimaFecha: DateTime.utc(2026, 8, 30),
        posicion: 1,
        dosisSerie: 3,
        proximaFecha: DateTime.utc(2026, 9, 20),
        etiquetaProxima: 'Dosis 2 de 3',
        estado: estado,
        diasVencida: estado == EstadoCarne.vencida ? 10 : 0,
        ventanaDias: 30,
        sugerirReiniciar: false,
      ),
  ],
  dosis: [
    if (estado != null) ...[_dosis(), _dosis(anulada: true)],
  ],
);

FakeVacunaRepository _vacunas({
  EstadoCarne? estado,
  String telefono = '3001234567',
  Object? errorEnlace,
}) => FakeVacunaRepository(
  carnes: {'m-1': _carne(estado, telefono: telefono)},
  protocolosData: const [_polivalente],
  productos: const [(producto: 'Nobivac', lote: 'A123')],
  preview: PrevisualizacionDosis(
    posicion: 1,
    dosisSerie: 3,
    etiquetaDosis: 'Dosis 2 de 3',
    proximaFecha: DateTime.utc(2026, 10, 21),
    etiquetaProxima: 'Dosis 3 de 3',
    sugerirReiniciar: true,
  ),
  errorEnlace: errorEnlace,
);

PendienteVacuna _pendiente(
  String mascota,
  EstadoCarne estado, {
  String telefono = '3001112222',
  DateTime? enviado,
}) => PendienteVacuna(
  mascotaId: 'm-$mascota',
  mascotaNombre: mascota,
  mascotaEspecie: 'perro',
  clienteId: 'c-1',
  clienteNombre: 'Rita Gómez',
  clienteTelefono: telefono,
  codigoProtocolo: 'polivalente',
  biologicoNombre: 'Polivalente',
  tipo: TipoDosis.vacuna,
  ultimaDosisId: 'd-$mascota',
  posicion: 1,
  dosisSerie: 3,
  etiquetaProxima: 'Dosis 2 de 3',
  proximaFecha: DateTime.utc(2026, estado == EstadoCarne.vencida ? 9 : 10, 5),
  estado: estado,
  diasVencida: estado == EstadoCarne.vencida ? 25 : 0,
  recordatorioEnviadoAt: enviado,
);

FakeVacunaRepository _pendientes(List<PendienteVacuna> lista) =>
    FakeVacunaRepository(
      pendientesData: lista,
      resumenData: const ResumenVacunas(
        vencidas: 1,
        proximas: 1,
        ocultasAntiguas: 2,
      ),
    );

final _consultaDeRetirado = Consulta(
  id: 'con-9',
  mascotaId: 'm-1',
  veterinarioId: 'vet-9',
  fecha: DateTime(2026, 5, 1),
  diagnostico: 'Otitis',
  tratamiento: 'Gotas',
  veterinarioNombre: 'Laura Gómez',
  veterinarioActivo: false,
);

// ---------------------------------------------------------------- tests

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('agenda', () {
    _caso(
      'Agenda: avisos, próxima, cruce y recordatorio enviado',
      (tester, tema) async {
        SharedPreferences.setMockInitialValues({
          'permiso_notificaciones_explicado': true,
        });
        await _abrir(
          tester,
          tema,
          inicial: '/agenda',
          permiso: false,
          citas: FakeCitaRepository(
            citas: [citaLunaHoy, _cruzada, citaCanceladaHoy, citaNocheBoundary],
            solicitudesData: [_solicitud()],
          ),
        );
      },
      textos: [
        '1 solicitud de cita',
        'Recordatorios desactivados',
        'Activa las notificaciones',
        'Activar',
        'Próxima: Luna',
        'Se cruza con Luna',
        'Recordatorio enviado',
        'Agregar teléfono',
        'Cancelada',
      ],
    );

    _caso(
      'Agenda de equipo: cita de un veterinario retirado',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/agenda',
          citas: FakeCitaRepository(citas: [citaLunaHoy, _huerfana]),
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis],
          ),
        );
        await _tocar(tester, find.text('Todas'));
      },
      textos: ['Sin atender', 'Marta'],
    );

    _caso(
      'Agenda: día sin citas',
      (tester, tema) => _abrir(tester, tema, inicial: '/agenda'),
      textos: ['Sin citas este día'],
    );

    _caso(
      'Agenda: recordatorios de mañana ya enviados',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/agenda?dia=2026-10-01',
        citas: FakeCitaRepository(
          citas: [_cruzada.copyWith(fechaHora: deBogota(2026, 10, 1, 9))],
        ),
      ),
      textos: ['Todos los recordatorios de mañana enviados'],
    );

    _caso(
      'Hoja Recordar a los de mañana',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/agenda?dia=2026-10-01',
          citas: FakeCitaRepository(
            citas: [
              for (final (i, enviada) in [false, true].indexed)
                Cita(
                  id: 'cita-m$i',
                  clinicaId: 'cli-1',
                  clienteId: 'c-1',
                  veterinarioId: 'vet-1',
                  veterinarioNombre: 'Ana Ramírez',
                  fechaHora: deBogota(2026, 10, 1, 9 + i),
                  duracionMin: 30,
                  modalidad: ModalidadCita.consultorio,
                  motivo: 'Control',
                  estado: EstadoCita.pendiente,
                  clienteNombre: enviada ? 'Beto Dos' : 'Ana Uno',
                  clienteTelefono: '3001234567',
                  recordatorioEnviadoAt: enviada ? _enviado : null,
                  mascotas: const [
                    MascotaDeCita(id: 'm-1', nombre: 'Luna', especie: 'perro'),
                  ],
                ),
            ],
          ),
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis],
          ),
        );
        await _tocar(tester, find.textContaining('Recordar a todos'));
        await _tocar(tester, find.text('Marcar como enviado'));
      },
      textos: ['Recordar a los de mañana', 'Enviado', 'recordaste a 1 cliente'],
    );

    _caso(
      'Solicitudes de cita',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/agenda/solicitudes',
        citas: FakeCitaRepository(solicitudesData: [_solicitud()]),
      ),
      textos: ['Prefiere:', 'Recibida el'],
    );

    _caso(
      'Recordatorios sin permiso',
      (tester, tema) =>
          _abrir(tester, tema, inicial: '/recordatorios', permiso: false),
      textos: ['Recordatorios desactivados', 'Se aplica a todas tus citas.'],
    );

    _caso('Hoja Asignar a', (tester, tema) async {
      await _abrir(
        tester,
        tema,
        hijo: _lanzador(
          (context) => elegirVeterinario(
            context,
            activos: [miembroAna, miembroLuis],
            seleccionadoId: 'vet-1',
            yoId: 'vet-1',
            indices: const {},
          ),
        ),
      );
      await _tocar(tester, find.text('ABRIR'));
    }, textos: ['Asignar a', '(Tú)', 'Luis Gómez']);
  });

  group('cita', () {
    _caso(
      'Detalle de cita completada en equipo',
      (tester, tema) async {
        // Desde la agenda: así el equipo ya está cargado al abrir la cita.
        await _abrir(
          tester,
          tema,
          inicial: '/agenda',
          citas: FakeCitaRepository(
            citas: [
              citaRockyLunaHoy.copyWith(
                estado: EstadoCita.completada,
                veterinarioNombre: 'Ana Ramírez',
                mascotasConConsulta: {'m-luna'},
              ),
            ],
          ),
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis],
          ),
        );
        await _tocar(tester, find.byType(CitaCard));
      },
      textos: [
        'Consulta registrada',
        'Sin consulta',
        '(Tú)',
        'Sin registrar',
        'Recordatorio',
      ],
    );

    _caso(
      'Formulario de cita: sin mascotas elegidas, en equipo',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/agenda/nueva?fecha=2026-09-30&clienteId=c-1&mascotaId=m-1',
          equipo: FakeTeamRepository(
            miembrosFixture: [miembroAna, miembroLuis],
          ),
        );
        await _tocar(tester, find.text('Rocky'));
      },
      textos: [
        'Elige al menos una mascota.',
        'Agregar más detalles',
        '(Tú)',
        '+ Agregar mascota',
      ],
    );

    _caso(
      'Formulario de cita: fallan mascotas y equipo',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/agenda/nueva?fecha=2026-09-30&clienteId=c-1',
        mascotas: FakeMascotaRepository(error: Exception('x')),
        equipo: FakeTeamRepository(error: Exception('x')),
      ),
      textos: [
        'No pudimos cargar las mascotas.',
        'No pudimos cargar el equipo.',
      ],
    );

    _caso(
      'Formulario de cita: falla la búsqueda de clientes',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/agenda/nueva?fecha=2026-09-30',
          clientes: FakeClienteRepository(error: Exception('x')),
        );
        await tester.enterText(find.byType(TextFormField).first, 'rita');
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();
      },
      textos: ['No pudimos buscar clientes.'],
    );

    _caso(
      'Completar cita: consulta registrada, omitida y oferta de dosis',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/agenda/cita-2/completar',
          citas: FakeCitaRepository(
            citas: [
              citaRockyLunaHoy.copyWith(mascotasConConsulta: {'m-luna'}),
            ],
          ),
          vacunas: FakeVacunaRepository(
            dosisDeCitaData: const [
              (mascotaId: 'm-luna', biologicoNombre: 'Polivalente'),
            ],
          ),
        );
        await _tocar(tester, find.text('Omitir'));
      },
      textos: [
        'Consulta registrada',
        'Omitida',
        'Dosis registrada: Polivalente',
        'Registrar dosis aplicada',
        'Puedes registrarla ahora',
      ],
    );

    _caso(
      'Completar cita: ya cancelada',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/agenda/cita-3/completar',
        citas: FakeCitaRepository(citas: [citaCanceladaHoy]),
      ),
      textos: ['Está cancelada.'],
    );
  });

  group('vacunas', () {
    _caso(
      'Protocolos en plan Gratis',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/protocolos',
        vacunas: _vacunas(),
        perfil: vetColegaProfile,
        plan: planGratis,
      ),
      textos: [
        'Los cambios aplican',
        'En el plan Gratis',
        'Personalizado',
        '3 dosis cada 21 días',
        'Solo los administradores',
      ],
    );

    _caso(
      'Hoja de edición de protocolo',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          vacunas: _vacunas(),
          hijo: _lanzador(
            (c) => showProtocoloEditSheet(c, protocolo: _polivalente),
          ),
        );
        await _tocar(tester, find.text('ABRIR'));
      },
      textos: ['Edad mínima: 6 semanas', 'Restablecer valores estándar'],
    );

    _caso(
      'Hoja de biológico nuevo con errores',
      (tester, tema) async {
        await _abrir(tester, tema, hijo: _lanzador(showProtocoloEditSheet));
        await _tocar(tester, find.text('ABRIR'));
        await _tocar(tester, find.text('1 año').last);
        await _tocar(tester, find.text('Guardar cambios'));
      },
      textos: [
        'Escribe el nombre del biológico.',
        'Elige al menos una duración.',
      ],
    );

    _caso(
      'Registrar dosis: serie por reiniciar, detalles y aplicador',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/dosis/nueva?mascotaId=m-1&codigo=polivalente',
          vacunas: _vacunas(estado: EstadoCarne.vencida),
        );
        await _tocar(tester, find.text('Agregar más detalles'));
      },
      textos: [
        'Próxima: 21/10/2026',
        'Dosis 3 de 3',
        'Se calcula sola con el protocolo.',
        'Pasó mucho tiempo',
        'Reiniciar serie',
        'Último lote: A123',
        'Aplicó: Dr(a). Ana Ramírez',
      ],
    );

    _caso(
      'Registrar dosis: sin biológico y hoja del catálogo',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/dosis/nueva?mascotaId=m-1',
          vacunas: _vacunas(estado: EstadoCarne.vencida),
        );
        esperarPantallaAA(tester, textos: ['Elige un biológico']);
        await _tocar(tester, find.text('Elige un biológico'));
      },
      textos: ['Dosis 2 de 3', 'Otro...'],
    );

    for (final (nombre, preview, texto) in [
      (
        'sin fecha',
        const AsyncData<PrevisualizacionDosis?>(null),
        'Se calcula sola',
      ),
      (
        'con error',
        AsyncError<PrevisualizacionDosis?>('x', StackTrace.empty),
        'No pudimos calcular la próxima fecha.',
      ),
    ]) {
      _caso(
        'Vista previa de la próxima dosis $nombre',
        (tester, tema) => _abrir(
          tester,
          tema,
          hijo: ProximaPreview(
            preview: preview,
            hoy: DateTime.utc(2026, 9, 30),
            iniciaSerie: false,
            onReiniciar: (_) {},
          ),
        ),
        textos: [texto],
      );
    }

    _caso(
      'Vacunas pendientes con vencida, próxima y ocultas',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/vacunas',
        vacunas: _pendientes([
          _pendiente('Rocky', EstadoCarne.vencida, enviado: _enviado),
          _pendiente('Misu', EstadoCarne.proxima, telefono: ''),
        ]),
      ),
      textos: [
        'Vencidas (1)',
        'Próximas (1)',
        'Venció',
        'Recordatorio enviado el',
        'Sin teléfono',
        'Se ocultan las vacunas',
      ],
    );

    _caso(
      'Vacunas pendientes: todo al día',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/vacunas',
        vacunas: _pendientes(const []),
      ),
      textos: ['No hay vacunas vencidas ni próximas'],
    );

    _caso(
      'Hoja Descartar o posponer con una opción elegida',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/vacunas',
          vacunas: _pendientes([_pendiente('Rocky', EstadoCarne.vencida)]),
        );
        await _tocar(tester, find.text('Descartar o posponer'));
        await _tocar(tester, find.byIcon(Icons.radio_button_unchecked).first);
      },
      textos: ['¿Qué hacemos con esta alerta?'],
    );

    _caso(
      'Tarjeta de vacunas de Inicio, al día',
      (tester, tema) =>
          _abrir(tester, tema, hijo: const VacunasPendientesCard()),
      textos: ['Todo al día'],
    );

    _caso(
      'Carné vencido: historial anulado y menú de la dosis',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/carne/m-1',
          vacunas: _vacunas(estado: EstadoCarne.vencida),
        );
        await _tocar(tester, find.text('Historial (1)'));
        await _tocar(tester, find.byIcon(Icons.more_vert).first);
      },
      textos: ['Venció', '(retirado)', 'Anulada:', 'Anular dosis'],
    );

    _caso('Hoja Anular dosis', (tester, tema) async {
      await _abrir(
        tester,
        tema,
        hijo: _lanzador(
          (c) => showAnularDosisSheet(c, _dosis(), mascotaId: 'm-1'),
        ),
      );
      await _tocar(tester, find.text('ABRIR'));
    }, textos: ['La dosis quedará tachada']);

    for (final (nombre, vacunas, textos) in [
      (
        'con enlace',
        () => _vacunas(estado: EstadoCarne.alDia),
        ['Quien tenga el enlace', 'Dueño: Rita Gómez', 'Regenerar enlace'],
      ),
      (
        'sin teléfono y sin enlace',
        () => _vacunas(
          estado: EstadoCarne.alDia,
          telefono: '',
          errorEnlace: Exception('x'),
        ),
        ['No pudimos crear el enlace.', 'Sin teléfono registrado'],
      ),
    ]) {
      _caso('Hoja Compartir carné $nombre', (tester, tema) async {
        await _abrir(
          tester,
          tema,
          vacunas: vacunas(),
          hijo: _lanzador((c) => showCompartirCarneSheet(c, mascotaId: 'm-1')),
        );
        await _tocar(tester, find.text('ABRIR'));
      }, textos: textos);
    }

    _caso('Hoja ¿A quién vacuna?', (tester, tema) async {
      await _abrir(tester, tema, hijo: _lanzador(showMascotaSearchSheet));
      await _tocar(tester, find.text('ABRIR'));
      await tester.enterText(find.byType(TextFormField), 'lu');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }, textos: ['Gato · Rita Gómez']);
  });

  group('clientes', () {
    _caso(
      'Lista de clientes',
      (tester, tema) => _abrir(tester, tema, inicial: '/clientes'),
      textos: ['3001234567', '2 mascotas', 'Sin mascotas'],
    );

    _caso(
      'Ficha de cliente con mascotas y teléfono dudoso',
      (tester, tema) async {
        await _abrir(tester, tema, inicial: '/clientes/c-1');
        await tester.enterText(find.byType(TextFormField).at(1), '123');
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
      },
      textos: ['Parece que este número', 'Rocky', 'Perro'],
    );

    _caso(
      'Ficha de cliente sin mascotas',
      (tester, tema) => _abrir(tester, tema, inicial: '/clientes/c-2'),
      textos: ['Usa “Nueva mascota”'],
    );

    _caso('Hoja Vincular cuenta', (tester, tema) async {
      await _abrir(tester, tema, inicial: '/clientes/c-1');
      await _tocar(tester, find.text('Vincular cuenta'));
    }, textos: ['482915', 'Copiar código']);

    _caso(
      'Nuevo cliente con teléfono dudoso y fecha mala',
      (tester, tema) async {
        await _abrir(tester, tema, inicial: '/clientes/nuevo');
        await tester.enterText(find.byType(TextFormField).at(1), '123');
        await _tocar(tester, find.text('Agregar más detalles'));
        await tester.enterText(find.byType(TextFormField).at(4), '99/99/9999');
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
      },
      textos: ['Parece que este número', 'Agregar más detalles'],
    );
  });

  group('pacientes e historia clínica', () {
    _caso(
      'Lista de pacientes',
      (tester, tema) => _abrir(tester, tema, inicial: '/pacientes'),
      textos: ['Rocky', 'Rita Gómez'],
    );

    _caso(
      'Ficha de mascota al día, con pesos y consulta abierta',
      (tester, tema) async {
        await _abrir(
          tester,
          tema,
          inicial: '/pacientes/m-1',
          mascotas: FakeMascotaRepository(
            mascotas: [mascotaRocky],
            pesosPorMascota: {
              'm-1': [
                PesoRegistro(
                  id: 'p-1',
                  mascotaId: 'm-1',
                  pesoKg: 10,
                  registradoEn: DateTime(2026, 1, 10),
                ),
              ],
            },
          ),
          consultas: FakeConsultaRepository(consultas: [consultaControl]),
          vacunas: _vacunas(estado: EstadoCarne.alDia),
        );
        await _tocar(tester, find.text('Control general'));
      },
      textos: [
        'Vacunas al día',
        'Dueño',
        'Rita Gómez',
        '10/01/2026',
        'Sin registrar',
        '1 dosis',
      ],
    );

    _caso(
      'Ficha de mascota sin registros',
      (tester, tema) =>
          _abrir(tester, tema, inicial: '/pacientes/m-1', vacunas: _vacunas()),
      textos: [
        'Usa “Registrar peso”',
        'Usa “Nueva consulta”',
        'Sin vacunas registradas',
      ],
    );

    _caso(
      'Consulta atendida por un veterinario retirado',
      (tester, tema) => _abrir(
        tester,
        tema,
        hijo: const HistoriaClinicaTimeline(mascotaId: 'm-1'),
        consultas: FakeConsultaRepository(consultas: [_consultaDeRetirado]),
      ),
      textos: ['Atendió: Dr(a). Laura Gómez', '(retirado)'],
    );

    _caso(
      'Nueva consulta desde una cita',
      (tester, tema) => _abrir(
        tester,
        tema,
        inicial: '/agenda/cita-1/completar/consulta/m-1',
        citas: FakeCitaRepository(citas: [citaLunaHoy]),
      ),
      textos: ['Cita del', 'Agregar más detalles'],
    );

    testWidgets('Dueño: enlace de 48 dp que abre la ficha del cliente', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _abrir(
        tester,
        AppTheme.light,
        inicial: '/pacientes/m-1',
        vacunas: _vacunas(),
      );
      final enlace = find.ancestor(
        of: find.text('Rita Gómez'),
        matching: find.byWidgetPredicate(
          (w) =>
              (w is InkWell && w.onTap != null) ||
              (w is GestureDetector && w.onTap != null),
        ),
      );
      expect(
        tester.getSize(enlace.first).height,
        greaterThanOrEqualTo(AppSpacing.touchTarget),
      );
      await tester.tap(find.text('Rita Gómez'));
      await tester.pumpAndSettle();
      expect(find.text('Cliente'), findsOneWidget);
    });
  });

  group('claro sin cambios', () {
    Color? relleno(WidgetTester tester, Finder hijo) {
      for (final c in tester.widgetList<Container>(
        find.ancestor(of: hijo, matching: find.byType(Container)),
      )) {
        final d = c.decoration;
        if (d is BoxDecoration && d.color != null) return d.color;
        if (c.color != null) return c.color;
      }
      return null;
    }

    testWidgets('los recuadros conservan surfaceMuted y warningBg', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'permiso_notificaciones_explicado': true,
      });
      await _abrir(tester, AppTheme.light, inicial: '/agenda', permiso: false);
      expect(
        relleno(tester, find.text('Recordatorios desactivados')),
        AppColors.warningBg,
      );
    });

    testWidgets('la serie por reiniciar conserva sus dos fondos', (
      tester,
    ) async {
      await _abrir(
        tester,
        AppTheme.light,
        hijo: ProximaPreview(
          preview: AsyncData(
            PrevisualizacionDosis(
              posicion: 1,
              dosisSerie: 3,
              etiquetaDosis: 'Dosis 2 de 3',
              proximaFecha: DateTime.utc(2026, 10, 21),
              etiquetaProxima: 'Dosis 3 de 3',
              sugerirReiniciar: true,
            ),
          ),
          hoy: DateTime.utc(2026, 9, 30),
          iniciaSerie: false,
          onReiniciar: (_) {},
        ),
      );
      expect(
        relleno(tester, find.textContaining('Pasó mucho')),
        AppColors.warningBg,
      );
      expect(
        relleno(tester, find.textContaining('Próxima:')),
        AppColors.surfaceMuted,
      );
    });
  });
}
