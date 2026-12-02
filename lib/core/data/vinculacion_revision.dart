import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Contador de "una cuenta CLIENTE se vinculó: el detalle del directorio y
/// Mis mascotas se releen". El portal del cliente lo incrementa tras vincular;
/// vive en `core/` para que el directorio no importe la feature del portal
/// (grafo de imports acíclico, como `inicio_revision.dart`).
class VinculacionRevision extends Notifier<int> {
  @override
  int build() => 0;

  void incrementar() => state++;
}

final vinculacionRevisionProvider = NotifierProvider<VinculacionRevision, int>(
  VinculacionRevision.new,
);
