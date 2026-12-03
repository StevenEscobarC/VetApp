import '../../../core/utils/formato.dart';
import 'clinica_directorio.dart';

/// Filtro local del directorio (D-03/D-06): [consulta] busca en nombre o
/// ciudad sin tildes ni mayúsculas, [ciudad] es la clave normalizada del
/// chip (`null` = "Todas") y ambos se combinan con AND. Nunca reordena: el
/// orden del servidor (calificación desc, luego nombre) se conserva.
List<ClinicaDirectorio> filtrarDirectorio(
  List<ClinicaDirectorio> lista, {
  String consulta = '',
  String? ciudad,
}) {
  final q = normalizarBusqueda(consulta);
  return [
    for (final c in lista)
      if ((ciudad == null || normalizarBusqueda(c.ciudad) == ciudad) &&
          (q.isEmpty ||
              normalizarBusqueda(c.nombre).contains(q) ||
              normalizarBusqueda(c.ciudad).contains(q)))
        c,
  ];
}

/// Un chip por ciudad normalizada, A-Z ignorando tildes. La etiqueta es la
/// forma guardada más frecuente (empate: la primera vista); las ciudades
/// vacías no generan chip.
List<({String clave, String etiqueta})> ciudadesDistintas(
  List<ClinicaDirectorio> lista,
) {
  final conteos = <String, Map<String, int>>{};
  for (final c in lista) {
    final clave = normalizarBusqueda(c.ciudad);
    if (clave.isEmpty) continue;
    final formas = conteos.putIfAbsent(clave, () => <String, int>{});
    final forma = c.ciudad.trim();
    formas[forma] = (formas[forma] ?? 0) + 1;
  }
  final chips = [
    for (final e in conteos.entries)
      (
        clave: e.key,
        etiqueta: e.value.entries
            .reduce((a, b) => b.value > a.value ? b : a)
            .key,
      ),
  ];
  chips.sort((a, b) => a.clave.compareTo(b.clave));
  return chips;
}
