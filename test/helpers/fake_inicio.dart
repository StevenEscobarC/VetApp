import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/home/data/supabase_inicio_repository.dart';
import 'package:vetapp/features/home/domain/resumen_inicio.dart';
import 'package:vetapp/features/home/presentation/providers/inicio_providers.dart';

import 'fake_citas.dart';
import 'fake_clinica.dart';

/// Reemplazo en memoria de [SupabaseInicioRepository]: devuelve
/// [resumenData], lanza [error] si está asignado y registra cada lectura en
/// [llamadas]. Si [bloqueo] está asignado, espera a que se complete antes de
/// responder (sirve para fijar el estado de carga en tests de widget).
class FakeInicioRepository implements SupabaseInicioRepository {
  FakeInicioRepository({
    this.resumenData = const ResumenInicio(),
    this.error,
    this.bloqueo,
  });

  ResumenInicio resumenData;
  Object? error;
  Completer<void>? bloqueo;
  final llamadas = <String>[];

  @override
  Future<ResumenInicio> resumen() async {
    llamadas.add('resumen');
    final b = bloqueo;
    if (b != null) await b.future;
    final e = error;
    if (e != null) throw e;
    return resumenData;
  }
}

/// Overrides listos para cualquier test que lea los providers de Inicio:
/// sus repositorios quedan en memoria (sin red real).
List<Override> inicioOverrides({
  FakeInicioRepository? inicio,
  FakeCitaRepository? citas,
  FakeClinicaRepository? clinica,
}) => [
  clinicaRepositoryProvider.overrideWithValue(
    clinica ?? FakeClinicaRepository(),
  ),
  inicioRepositoryProvider.overrideWithValue(inicio ?? FakeInicioRepository()),
  citaRepositoryProvider.overrideWithValue(citas ?? FakeCitaRepository()),
];

/// Todo test que arranca el router real pinta /inicio: este override deja el
/// repositorio de Inicio y el de la clínica en memoria para que nunca llegue a
/// `Supabase.instance`.
List<Override> inicioShellOverrides({FakeInicioRepository? inicio}) => [
  clinicaRepositoryProvider.overrideWithValue(FakeClinicaRepository()),
  inicioRepositoryProvider.overrideWithValue(inicio ?? FakeInicioRepository()),
];
