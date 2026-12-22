/// Mínimo de caracteres de una contraseña nueva (registro y recuperación).
const int kMinContrasena = 8;

bool contrasenaValida(String valor) => valor.length >= kMinContrasena;
