---
phase: 11-mejoras-de-valor
plan: 01
status: complete
completed: 2026-12-23
---

# Fase 11: Mejoras de valor, etapa 1

## Objetivo

Cerrar tres huecos del trabajo diario detectados al comparar VetApp con otros programas veterinarios.

## Qué se entrega

- **Mascota fallecida:** la ficha permite marcarla con fecha y confirmación, y deshacerlo. Conserva la historia, no genera avisos de vacunas y no admite citas nuevas. El dueño ve la fecha en Mis mascotas y no puede solicitar cita para ella.
- **Cómo pagar:** campo opcional en Datos de la clínica (300 caracteres). Sale en el PDF y en el mensaje de WhatsApp solo cuando la cuenta de cobro está pendiente. No se publica en el directorio.
- **Fórmula en PDF:** "Compartir fórmula" en cada consulta, visible solo para quien la atendió. Lleva clínica, paciente, indicaciones y espacio para firma y matrícula. No incluye el diagnóstico.
- **Corrección:** el PDF de la historia clínica fallaba si un campo no cabía en una hoja; ahora el texto continúa en la siguiente.
- **Corrección:** los calendarios atenúan los días que no se pueden elegir.

## Decisiones

- El servidor rechaza la cita de una mascota fallecida; la app solo evita ofrecerla. Una cita que ya existía se puede editar.
- La edad se detiene en la fecha de fallecimiento.
- La fórmula usa el tratamiento tal como se escribió, sin campos nuevos.

## Límites conocidos

- Las citas futuras de una mascota fallecida no se cancelan solas: la app pide cancelarlas en la agenda.
- Una mascota fallecida sigue contando para el límite de 50 pacientes del plan gratis.
- Marcar como fallecida necesita señal.
- Los requisitos legales de la fórmula están pendientes de revisión por un abogado.
