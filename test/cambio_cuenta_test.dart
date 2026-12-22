import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clients/presentation/providers/clientes_providers.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';
import 'package:vetapp/features/plan/presentation/aviso_plan.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_clientes.dart';
import 'helpers/fake_mascotas.dart';

/// Otra veterinaria, de otra clínica, que entra en el mismo teléfono.
const _otraVet = AuthProfile(
  id: 'vet-9',
  nombre: 'Sara León',
  email: 'sara@vetapp.co',
  rol: 'VETERINARIO',
  telefono: '',
  clinicaId: 'cli-9',
  clinicaNombre: 'Clínica Sur',
  rolClinica: 'admin',
);

ProviderContainer _contenedor(FakeAuthRepository auth) {
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      clienteRepositoryProvider.overrideWithValue(
        FakeClienteRepository(clientes: [clienteRita, clientePedro]),
      ),
      mascotaRepositoryProvider.overrideWithValue(
        FakeMascotaRepository(mascotas: [mascotaRocky, mascotaLuna]),
      ),
    ],
  );
  addTearDown(c.dispose);
  // El router escucha el perfil durante toda la vida de la app.
  c.listen(authProfileProvider, (_, _) {});
  return c;
}

/// Cierra la sesión como la app: el router desmonta el shell y por tanto
/// nadie escucha ya las listas. Luego entra [_otraVet].
Future<void> _cambiarCuenta(ProviderContainer c, FakeAuthRepository a) async {
  await c.read(authProfileProvider.notifier).signOut();
  await c.pump();
  a
    ..perfil = _otraVet
    ..sesion = sesionFalsa();
  c.invalidate(authProfileProvider);
  await c.read(authProfileProvider.future);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('los avisos de plan cerrados vuelven al cambiar de cuenta y siguen '
      'cerrados al releer el mismo perfil (M-5)', () async {
    final auth = FakeAuthRepository();
    final c = _contenedor(auth);
    await c.read(authProfileProvider.future);
    c
        .read(avisosDescartadosProvider.notifier)
        .descartar(TipoAviso.pacientes80);

    c.invalidate(authProfileProvider);
    await c.read(authProfileProvider.future);
    expect(c.read(avisosDescartadosProvider), {TipoAviso.pacientes80});

    await _cambiarCuenta(c, auth);
    expect(c.read(avisosDescartadosProvider), isEmpty);
  });
}
