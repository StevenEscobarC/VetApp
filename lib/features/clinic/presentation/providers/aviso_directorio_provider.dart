import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../appointments/presentation/providers/recordatorios_providers.dart'
    show sharedPreferencesProvider;
import 'clinica_providers.dart';
import 'datos_clinica_providers.dart';

String _clave(String clinicaId) => 'aviso_directorio_descartado_$clinicaId';

/// Si Inicio debe avisar que la clínica no sale en el directorio: solo al
/// administrador, con la clínica oculta y sin "Ahora no" previo. Las clínicas
/// nacen ocultas (D-05), así que sin este aviso nadie sabría que puede
/// encenderla. El descarte se guarda por clínica en este teléfono.
class AvisoDirectorio extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    if (!ref.watch(puedeEditarClinicaProvider)) return false;
    final clinica = await ref.watch(miClinicaProvider.future);
    if (clinica == null || clinica.visibleEnDirectorio) return false;
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    return !(prefs.getBool(_clave(clinica.id)) ?? false);
  }

  Future<void> descartar() async {
    final id = ref.read(miClinicaProvider).value?.id;
    if (id == null) return;
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool(_clave(id), true);
    if (ref.mounted) state = const AsyncData(false);
  }
}

final avisoDirectorioProvider =
    AsyncNotifierProvider.autoDispose<AvisoDirectorio, bool>(
      AvisoDirectorio.new,
    );
