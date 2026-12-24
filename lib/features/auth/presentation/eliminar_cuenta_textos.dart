import '../domain/cierre_cuenta.dart';

/// Un bloque de la pantalla: título y frases.
typedef BloqueCierre = ({String titulo, List<String> puntos});

const _seBorraDelVet = 'Tu correo, tu teléfono y tu contraseña se borran.';
const _autoria =
    'Tu nombre y tu matrícula siguen como autor en las consultas, vacunas y '
    'demás registros que hiciste. También la versión y la fecha de los '
    'términos que aceptaste, si los aceptaste. Si no hiciste registros, no '
    'queda nada tuyo.';

String _n(int n, String uno, String varios) => n == 1 ? '1 $uno' : '$n $varios';

/// Lo que se borra y lo que se conserva en cada caso. Cada frase describe lo
/// que hace `eliminar_mi_cuenta` en `supabase/schema.sql`: si cambia allá,
/// cambia aquí.
List<BloqueCierre> bloquesCierre(ResumenCuenta r) {
  final clinica = r.clinica.isEmpty ? 'la clínica' : r.clinica;
  switch (r.caso) {
    case CasoCierre.dueno:
      return [
        (
          titulo: 'Qué se borra',
          puntos: [
            'Tu cuenta: nombre, correo, teléfono y contraseña.',
            if (r.resenas > 0)
              r.resenas == 1 ? 'Tu reseña.' : 'Tus ${r.resenas} reseñas.',
            if (r.veterinariasVinculadas > 0)
              'Tu vínculo con ${_n(r.veterinariasVinculadas, 'veterinaria', 'veterinarias')}. '
                  'Ya no verás aquí a tus mascotas ni su carné.',
            'Las solicitudes de cita que aún no te han respondido se cancelan.',
          ],
        ),
        (
          titulo: 'Qué se conserva y por qué',
          puntos: [
            'Cada veterinaria conserva la historia clínica de tus mascotas y '
                'la ficha con tus datos que ella escribió, porque hacen parte '
                'de su archivo.',
            'Las citas ya aceptadas siguen en pie. Si no vas a ir, llama a la '
                'veterinaria.',
          ],
        ),
      ];
    case CasoCierre.colega:
      return [
        (
          titulo: 'Qué se borra',
          puntos: [
            'Tu acceso a $clinica termina de inmediato.',
            _seBorraDelVet,
            'Los códigos de invitación que creaste dejan de servir.',
          ],
        ),
        (
          titulo: 'Qué se conserva y por qué',
          puntos: [
            'Los pacientes y la historia clínica siguen en la clínica para el '
                'resto del equipo.',
            _autoria,
            if (r.misCitasFuturas > 0)
              '${r.misCitasFuturas == 1 ? 'Tu cita futura pasa' : 'Tus ${r.misCitasFuturas} citas futuras pasan'} '
                  'a otro veterinario activo de la clínica. Si hay un '
                  'administrador, le ${r.misCitasFuturas == 1 ? 'queda' : 'quedan'} a él.',
          ],
        ),
      ];
    case CasoCierre.retirado:
      return [
        (
          titulo: 'Qué se borra',
          puntos: ['Ya no podrás entrar a la app.', _seBorraDelVet],
        ),
        (
          titulo: 'Qué se conserva y por qué',
          puntos: [
            'Los pacientes, la historia clínica y las citas de la clínica '
                'siguen igual.',
            _autoria,
          ],
        ),
      ];
    case CasoCierre.cierraClinica:
      return [
        (
          titulo: 'Qué pasa de inmediato',
          puntos: [
            'Eres el único veterinario activo de $clinica. La clínica se '
                'cierra para todos.',
            if (r.pacientes > 0)
              r.pacientes == 1
                  ? 'Ningún veterinario podrá abrir la historia de su paciente.'
                  : 'Ningún veterinario podrá abrir la historia de sus '
                        '${r.pacientes} pacientes.',
            'Las citas futuras y las solicitudes sin responder se cancelan. '
                'Avísales tú a los dueños.',
            'Los enlaces públicos del carné dejan de abrir.',
            _seBorraDelVet,
          ],
        ),
        (
          titulo: 'Qué se conserva ${r.diasConservacion} días',
          puntos: [
            'Los datos de la clínica quedan guardados: pacientes, historia '
                'clínica, clientes, citas, inventario y cobros.',
            'Los dueños vinculados siguen viendo el carné de vacunas en la '
                'app.',
            _autoria,
            'Si cambias de opinión en esos ${r.diasConservacion} días, '
                'escríbele a soporte. Las citas canceladas y esta cuenta no se '
                'recuperan.',
            'Después de ${r.diasConservacion} días, soporte borra los datos de '
                'la clínica para siempre.',
            if (r.pacientes == 0)
              'Si la clínica está vacía, se borra de inmediato.',
          ],
        ),
        if (r.pacientes > 0)
          (
            titulo: 'Antes de seguir',
            puntos: [
              'Guarda en PDF las historias clínicas que necesites. Abre cada '
                  'paciente y toca "Exportar historia clínica a PDF".',
            ],
          ),
      ];
    case CasoCierre.adminUnico:
      return [
        (
          titulo: 'Primero nombra a otro administrador',
          puntos: [
            'Eres el único administrador de $clinica y '
                '${r.colegas == 1 ? 'hay 1 colega más' : 'hay ${r.colegas} colegas más'} '
                'en el equipo. Sin administrador, nadie podría manejar la '
                'clínica.',
            'En Equipo, toca a un colega y elige "Hacer administrador". '
                'Después vuelve aquí.',
          ],
        ),
      ];
    case CasoCierre.cerrada:
      return const [];
  }
}

String confirmacionCierre(ResumenCuenta r) =>
    'Entiendo que la clínica se cierra para todos y que sus datos se borran '
    'después de ${r.diasConservacion} días.';
