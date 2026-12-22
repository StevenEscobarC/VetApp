---
quick_id: 261222-w1k
status: complete
date: 2026-12-22
---

# Quick 261222-w1k: aviso del directorio en Inicio (VET-124)

El administrador de una clínica oculta ve en Inicio una tarjeta que le explica que puede aparecer en el directorio y qué se publica.

## Qué cambió

- `aviso_directorio_provider.dart`: decide si se muestra (administrador, clínica oculta y sin descarte previo). El descarte se guarda por clínica en el teléfono, con `shared_preferences`.
- `aviso_directorio_card.dart`: tarjeta al final de Inicio. "Ver opciones" abre Datos de la clínica; "Ahora no" la oculta. No publica nada por sí sola.
- `inicio_screen.dart`: muestra la tarjeta y relee la clínica al refrescar o volver a la app.
- Sin cambios en la base de datos ni dependencias nuevas.

## Comprobado

- Pruebas en rojo antes del cambio (el widget no existía) y en verde después.
- `flutter test` completo en tres partes: 2240 pasan y 1 falla, la de contraste de la tarjeta nueva. Se corrigió el botón y se repitieron los dos archivos afectados: 49 pasan. No se repitió la suite completa tras ese cambio de una línea.
- `flutter analyze` sin hallazgos; compuertas DASH-04 en verde.
- Emulador, con la cuenta QA: tarjeta visible en claro y oscuro (`qa/`), "Ver opciones" abre Datos de la clínica, "Ahora no" la oculta y sigue oculta al reabrir la app.
- Solo con pruebas automáticas: colega sin permiso, clínica ya visible y error de lectura.

## Límites

- El descarte es por teléfono: en otro teléfono, o tras reinstalar, la tarjeta vuelve a salir.

## Hallazgo aparte

El botón de borde (`outlinedButtonTheme`) usa `primary` sobre crema: 2.94:1 en claro sobre las tarjetas, por debajo de AA (4.5:1). Afecta a toda la app y es anterior a esta tarea. El botón de texto ya se corrigió en la Fase 8; este no. Aquí no se tocó.
