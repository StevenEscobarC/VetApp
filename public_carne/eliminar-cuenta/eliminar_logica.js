// Lógica pura de la página para eliminar la cuenta: sin DOM y sin fetch. Probada con node:test.
// Los textos por caso son los de lib/features/auth/presentation/eliminar_cuenta_textos.dart: si cambia
// uno, cambia el otro. Lo que ocurre de verdad lo decide `eliminar_mi_cuenta` en supabase/schema.sql.

const SE_BORRA_DEL_VET = 'Tu correo, tu teléfono y tu contraseña se borran.';
const AUTORIA =
  'Tu nombre y tu matrícula siguen como autor en las consultas, vacunas y demás registros que hiciste. '
  + 'También la versión y la fecha de los términos que aceptaste, si los aceptaste. Si no hiciste registros, '
  + 'no queda nada tuyo.';

const numero = (v) => (Number.isInteger(v) && v > 0 ? v : 0);

/** Bloques {titulo, puntos} de la confirmación; null si el caso no se reconoce. */
export function bloques(r) {
  const clinica = r?.clinica || 'la clínica';
  const pacientes = numero(r?.pacientes);
  const dias = numero(r?.dias_conservacion) || 30;
  switch (r?.caso) {
    case 'dueno': {
      const resenas = numero(r.resenas);
      const vinculos = numero(r.veterinarias_vinculadas);
      return [
        {
          titulo: 'Qué se borra',
          puntos: [
            'Tu cuenta: nombre, correo, teléfono y contraseña.',
            resenas > 0 && (resenas === 1 ? 'Tu reseña.' : `Tus ${resenas} reseñas.`),
            vinculos > 0
              && `Tu vínculo con ${vinculos === 1 ? '1 veterinaria' : `${vinculos} veterinarias`}. `
                + 'Ya no verás en la app a tus mascotas ni su carné.',
            'Las solicitudes de cita que aún no te han respondido se cancelan.',
          ].filter(Boolean),
        },
        {
          titulo: 'Qué se conserva y por qué',
          puntos: [
            'Cada veterinaria conserva la historia clínica de tus mascotas y la ficha con tus datos que ella '
              + 'escribió, porque hacen parte de su archivo.',
            'Las citas ya aceptadas siguen en pie. Si no vas a ir, llama a la veterinaria.',
          ],
        },
      ];
    }
    case 'colega': {
      const citas = numero(r.mis_citas_futuras);
      return [
        {
          titulo: 'Qué se borra',
          puntos: [
            `Tu acceso a ${clinica} termina de inmediato.`,
            SE_BORRA_DEL_VET,
            'Los códigos de invitación que creaste dejan de servir.',
          ],
        },
        {
          titulo: 'Qué se conserva y por qué',
          puntos: [
            'Los pacientes y la historia clínica siguen en la clínica para el resto del equipo.',
            AUTORIA,
            citas > 0
              && `${citas === 1 ? 'Tu cita futura pasa' : `Tus ${citas} citas futuras pasan`} a otro veterinario `
                + `activo de la clínica. Si hay un administrador, le ${citas === 1 ? 'queda' : 'quedan'} a él.`,
          ].filter(Boolean),
        },
      ];
    }
    case 'retirado':
      return [
        { titulo: 'Qué se borra', puntos: ['Ya no podrás entrar a la app.', SE_BORRA_DEL_VET] },
        {
          titulo: 'Qué se conserva y por qué',
          puntos: ['Los pacientes, la historia clínica y las citas de la clínica siguen igual.', AUTORIA],
        },
      ];
    case 'cierra_clinica':
      return [
        {
          titulo: 'Qué pasa de inmediato',
          puntos: [
            `Eres el único veterinario activo de ${clinica}. La clínica se cierra para todos.`,
            pacientes > 0
              && (pacientes === 1
                ? 'Ningún veterinario podrá abrir la historia de su paciente.'
                : `Ningún veterinario podrá abrir la historia de sus ${pacientes} pacientes.`),
            'Las citas futuras y las solicitudes sin responder se cancelan. Avísales tú a los dueños.',
            'Los enlaces públicos del carné dejan de abrir.',
            SE_BORRA_DEL_VET,
          ].filter(Boolean),
        },
        {
          titulo: `Qué se conserva ${dias} días`,
          puntos: [
            'Los datos de la clínica quedan guardados: pacientes, historia clínica, clientes, citas, inventario '
              + 'y cobros.',
            'Los dueños vinculados siguen viendo el carné de vacunas en la app.',
            AUTORIA,
            `Si cambias de opinión en esos ${dias} días, escríbele a soporte. Las citas canceladas y esta cuenta `
              + 'no se recuperan.',
            `Después de ${dias} días, soporte borra los datos de la clínica para siempre.`,
            pacientes === 0 && 'Si la clínica está vacía, se borra de inmediato.',
          ].filter(Boolean),
        },
        pacientes > 0 && {
          titulo: 'Antes de seguir',
          puntos: [
            'Guarda en PDF las historias clínicas que necesites. Eso se hace en la app: abre cada paciente y toca '
              + '"Exportar historia clínica a PDF".',
          ],
        },
      ].filter(Boolean);
    case 'admin_unico': {
      const colegas = numero(r.colegas);
      return [
        {
          titulo: 'Primero nombra a otro administrador',
          puntos: [
            `Eres el único administrador de ${clinica} y `
              + `${colegas === 1 ? 'hay 1 colega más' : `hay ${colegas} colegas más`} en el equipo. `
              + 'Sin administrador, nadie podría manejar la clínica.',
            'En la app, abre Más y luego Equipo, toca a un colega y elige "Hacer administrador". Después vuelve '
              + 'aquí.',
          ],
        },
      ];
    }
    default:
      return null;
  }
}

/** Texto de la casilla obligatoria; null si el caso no cierra la clínica. */
export function confirmacion(r) {
  if (r?.caso !== 'cierra_clinica') return null;
  const dias = numero(r.dias_conservacion) || 30;
  return `Entiendo que la clínica se cierra para todos y que sus datos se borran después de ${dias} días.`;
}

/** Mensaje para un ingreso rechazado por Supabase Auth. */
export function mensajeIngreso(status, cuerpo) {
  const codigo = cuerpo?.error_code ?? cuerpo?.code;
  const texto = String(cuerpo?.msg ?? cuerpo?.error_description ?? '').toLowerCase();
  if (codigo === 'invalid_credentials' || texto.includes('invalid login credentials')) {
    return 'El correo o la contraseña no son correctos.';
  }
  if (codigo === 'email_not_confirmed' || texto.includes('email not confirmed')) {
    return 'Tu correo está sin confirmar. Abre el mensaje que te enviamos al registrarte y vuelve aquí.';
  }
  if (status === 429) return 'Hiciste muchos intentos seguidos. Espera unos minutos.';
  return 'No pudimos comprobar tu cuenta. Intenta de nuevo.';
}

/**
 * Qué hacer con la respuesta de `eliminar_mi_cuenta`. Solo se afirma que la cuenta sigue activa cuando la base
 * respondió con un rechazo; en cualquier otro caso es 'incierto' y la página relee el estado.
 */
export function clasificarEliminacion(status, cuerpo) {
  if (status === 200 && (cuerpo?.resultado === 'eliminada' || cuerpo?.resultado === 'pendiente')) {
    return { tipo: 'hecho', pendiente: cuerpo.resultado === 'pendiente', clinicaCerrada: cuerpo.clinica_cerrada === true };
  }
  const codigo = typeof cuerpo?.code === 'string' ? cuerpo.code : '';
  if (codigo === 'CU001') return { tipo: 'ingresar', mensaje: 'Pasaron más de 10 minutos. Escribe de nuevo tu contraseña.' };
  if (codigo === 'CU002' || codigo === 'CU003') {
    return { tipo: 'releer', mensaje: 'Tu equipo cambió mientras leías. Revisa de nuevo qué pasa.' };
  }
  if (codigo === 'CU004' || codigo === '42501') return { tipo: 'incierto' };
  if (/^(PGRST[12]\d\d|(?!08)[0-9A-Z]{5})$/.test(codigo)) {
    return { tipo: 'rechazado', mensaje: 'No pudimos eliminar tu cuenta. Sigue activa. Intenta de nuevo.' };
  }
  return { tipo: 'incierto' };
}

/** Estado tras releer `mi_cuenta_resumen`: 'eliminada' | 'cerrada' | 'activa' | 'incierto'. */
export function estadoDespues(status, cuerpo) {
  if (status === 200 && typeof cuerpo?.caso === 'string') return cuerpo.caso === 'cerrada' ? 'cerrada' : 'activa';
  return cuerpo?.code === '42501' ? 'eliminada' : 'incierto';
}
