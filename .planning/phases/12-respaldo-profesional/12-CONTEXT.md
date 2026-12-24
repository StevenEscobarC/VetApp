# Fase 12: Respaldo profesional - Contexto

**Fecha:** 2026-12-23
**Estado:** alcance definido; el código arranca cuando la Fase 11 tenga commit (comparte `schema.sql`, `mascota.dart`, el PDF de la fórmula y cobros).

## Objetivo

Que cada documento que sale de la app tenga detrás a un profesional identificado, y que la app produzca los documentos que piden las normas nuevas.

## Base legal leída (no es asesoría legal)

- Ley 73 de 1985, art. 3 y Ley 576 de 2000, art. 60: solo el médico veterinario o el médico veterinario zootecnista formula.
- Ley 576 de 2000, arts. 62 a 64 y 66: para ejercer se exige título, registro y matrícula. Ejercer sin matrícula es falta grave.
- Ley 576 de 2000, art. 38: el profesional supervisa al personal auxiliar, que no interviene en prescripciones.
- Ninguna de las dos leyes trae excepción para estudiantes o practicantes, en lo leído (Ley 576, arts. 1 a 93). El reglamento del Consejo Profesional no se ha revisado.
- Ley 2480 de 2025, arts. 7.3, 9.3 y 14.4: certificado de salud de máximo 6 meses para guardería, hotel, adiestramiento y paseador. La ley no define su contenido.

## Planes

### 12-01 Microchip
- Campo opcional de 15 dígitos en la mascota, validado en la app y en el servidor.
- Se ve en la ficha, la historia en PDF y el certificado. En el carné público no se muestra: el enlace lo abre cualquiera.
- Aviso, sin bloquear, si otra mascota de la misma clínica ya lo tiene.

### 12-02 Tarjeta profesional
- Reutiliza `perfiles.matricula`. Se pide al registrarse como veterinario.
- Estado de la matrícula: `sin_declarar`, `en_revision`, `verificada`, `rechazada`. Lo cambia solo el servidor.
- Cambiar el número devuelve el estado a `en_revision`, para que nadie verifique un número y luego ponga otro.
- La revisión es manual: se busca el número en la consulta pública del Consejo Profesional y se compara el nombre. Se marca con una función de soporte solo para `service_role`, como la de planes.
- No se pide foto de la tarjeta ni del documento. El número basta para consultar, y guardar esas imágenes suma un riesgo de datos personales sin necesidad.
- Quien ya usa la app no pierde nada: ve un aviso para completar el número y sigue trabajando.

| Función | Sin declarar | En revisión | Verificada |
|---|---|---|---|
| Pacientes, agenda, historia, vacunas, cobros | Sí | Sí | Sí |
| Fórmula en PDF | Como hoy, con espacio para escribir la matrícula | Sí | Sí |
| Certificado de salud | No | No | Sí |
| Insignia "Matrícula verificada" en carné y directorio | No | No | Sí |

### 12-03 Certificado de salud en PDF
- Sale de la ficha, a nombre de quien lo expide, con su matrícula verificada.
- Contenido: clínica, mascota, dueño, microchip si existe, vacunas y desparasitaciones vigentes, fecha del examen, fecha de expedición y vencimiento a 6 meses como máximo.
- El veterinario escribe y confirma la declaración de salud. La app nunca la deduce de los datos.
- Un veterinario con matrícula debe validar el texto antes de publicarlo.

### 12-04 Salud y otros en el cobro
- Cada línea del cobro lleva la marca `salud` u `otro`; el PDF muestra los dos subtotales.
- La app no calcula IVA ni afirma que algo esté excluido.
- Se publica solo con la ley sancionada y la revisión de un contador.

## Fase 13: Estudiante en práctica

Va aparte porque cambia los permisos de casi todas las tablas.

- Entra solo con código de una clínica. No crea clínica propia ni puede ser administrador.
- Declara universidad y semestre. Responde por él el administrador que lo invita, que debe tener matrícula verificada.
- Los permisos se aplican en el servidor (RLS y RPC), no solo escondiendo botones.

| Puede | No puede |
|---|---|
| Ver pacientes, dueños, historia, carné y agenda | Fórmulas y certificados |
| Crear y editar dueños y mascotas, registrar peso | Registrar o anular vacunas y desparasitaciones |
| Agendar y mover citas | Cobros, precios e inventario |
| Escribir una consulta que queda "Pendiente de aval" | Equipo, plan, datos de la clínica y directorio |
| | Exportar la historia y eliminar datos |

- Un veterinario con matrícula verificada avala la consulta. Quedan los dos nombres y la fecha; el aval no reescribe lo que anotó el estudiante.
- Mientras no tenga aval, la consulta no aparece en el PDF ni en lo que ve el dueño.
- Al graduarse declara su matrícula y, una vez verificada, la cuenta pasa a veterinario sin perder su historial.

## Pendiente de confirmar

- Reglamento del Consejo Profesional sobre practicantes.
- Pantalla vigente de consulta de matrículas del Consejo.
- Sanción de la ley con la exclusión de IVA.
