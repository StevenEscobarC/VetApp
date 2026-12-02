/// Enlace `wa.me` con el mensaje prellenado. Se usa `Uri.encodeComponent` y
/// nunca `queryParameters`: esos emiten `+` para los espacios y WhatsApp lo
/// muestra literal. [numero] ya viene normalizado (solo dígitos, ver
/// `numeroWhatsApp`), así que solo el mensaje necesita codificarse.
Uri uriWhatsApp(String numero, String mensaje) =>
    Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent(mensaje)}');
