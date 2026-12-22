import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../appointments/presentation/providers/citas_providers.dart';
import '../../../patients/domain/entities/mascota.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../vaccination/presentation/providers/invalidar_vacunas.dart';
import '../../../vaccination/presentation/providers/vacuna_providers.dart';
import 'clientes_providers.dart';

/// Refresca toda lectura que trae dentro los datos de un cliente o de una
/// mascota tras editar su ficha. Las ramas del shell siguen montadas: sin
/// esto Agenda, solicitudes y alertas conservan el nombre y el teléfono
/// anteriores, y un recordatorio de WhatsApp sale al número viejo. Los cobros
/// no entran: guardan su propia copia al emitirse.
///
/// Guarda el [Ref] del provider (no un `WidgetRef`): la pantalla lo lee antes
/// de guardar y funciona aunque se cierre mientras tanto.
class RefrescarFichas {
  RefrescarFichas(this._ref);

  final Ref _ref;

  void trasEditarCliente(String clienteId) {
    _ref.invalidate(clienteProvider(clienteId));
    _ref.invalidate(todosLosClientesProvider);
    _ref.invalidate(busquedaClientesCitaProvider);
    // `refrescar` y no `invalidate`: conserva lo escrito en el buscador.
    if (_ref.exists(clientesProvider)) {
      _ref.read(clientesProvider.notifier).refrescar();
    }
    // Pacientes y el carné muestran al dueño.
    _ref.invalidate(mascotaProvider);
    _ref.invalidate(carneProvider);
    invalidarAlertasVacunas(_ref);
    _refrescarPacientesYCitas();
  }

  void trasEditarMascota(Mascota mascota) {
    _ref.invalidate(mascotaProvider(mascota.id));
    _ref.invalidate(mascotasDeClienteProvider(mascota.duenoId));
    invalidarVacunas(_ref, mascotaId: mascota.id);
    _refrescarPacientesYCitas();
  }

  void _refrescarPacientesYCitas() {
    if (_ref.exists(mascotasProvider)) {
      _ref.read(mascotasProvider.notifier).refrescar();
    }
    _ref.invalidate(agendaSemanaProvider);
    _ref.invalidate(citaProvider);
    // Solicitudes, próximas citas y los recordatorios del teléfono, cuyo
    // texto lleva los nombres.
    _ref.read(citasRevisionProvider.notifier).incrementar();
  }
}

final refrescarFichasProvider = Provider<RefrescarFichas>(RefrescarFichas.new);
