# Probar VetApp en un iPhone con TestFlight, desde Windows

El Mac lo pone Codemagic en la nube. La configuración está en [`codemagic.yaml`](../codemagic.yaml). Los pasos 1 a 5 se hacen una sola vez.

## 1. Cuenta de desarrollador de Apple

Inscríbete como persona natural en <https://developer.apple.com/programs/enroll/> o en la app **Apple Developer** del iPhone. Cuesta 99 USD al año y se renueva sola. Necesitas doble factor activo, tu nombre legal en la cuenta de Apple, un documento de identidad y una tarjeta a tu nombre. No sigas hasta que Apple la active.

## 2. Registrar la app

1. En <https://developer.apple.com/account/resources/identifiers> crea un **App ID** de tipo App:
   - Description: `VetApp`
   - Bundle ID, opción Explicit: `com.vetapp.vetapp`
   - Sin capacidades adicionales.
2. En <https://appstoreconnect.apple.com/apps> crea una **New App**: iOS, idioma Spanish (Latin America), ese Bundle ID y SKU `vetapp`.

El nombre debe ser único en la App Store y se puede cambiar después. El Bundle ID no se puede cambiar después de subir la primera versión; los usuarios no lo ven.

## 3. Clave de API de Apple

En App Store Connect, **Users and Access > Integrations > App Store Connect API**, genera una clave de equipo con acceso **App Manager**. Descarga el archivo `.p8` (solo se puede una vez) y anota el **Issuer ID** y el **Key ID**.

Si la firma falla por permisos en el paso 6, crea otra clave con acceso **Admin**.

## 4. Clave del certificado

En PowerShell, fuera del repositorio:

```powershell
New-Item -ItemType Directory -Force "$HOME\.vetapp-ios" | Out-Null; ssh-keygen -t rsa -b 2048 -m PEM -f "$HOME\.vetapp-ios\certificado" -N '""'
```

Guarda una copia de esa carpeta en un lugar seguro. Nunca la subas al repositorio ni la pegues en un chat.

## 5. Codemagic

1. Entra a <https://codemagic.io> con GitHub, en una cuenta personal, y agrega el repositorio `VetApp` como app de Flutter con `codemagic.yaml`.
2. En las integraciones de tu cuenta, **Developer Portal**, agrega la clave del paso 3 con el nombre exacto `vetapp`.
3. En la app, **Environment variables**, crea estas tres en el grupo `vetapp`, marcadas como **Secret**:

| Variable | Valor |
|---|---|
| `SUPABASE_URL` | El de `dart_define.json` |
| `SUPABASE_ANON_KEY` | El de `dart_define.json` |
| `CERTIFICATE_PRIVATE_KEY` | Todo el contenido de `certificado`, el archivo sin `.pub` |

## 6. Compilar y probar

1. En Codemagic, **Start new build**, rama `master`, flujo **iPhone a TestFlight**.
2. En App Store Connect, pestaña **TestFlight**, crea un grupo de **Internal Testing** con distribución automática y agrégate.
3. Instala **TestFlight** en el iPhone, acepta la invitación e instala VetApp.

Cada versión vence a los 90 días. Para probar cambios nuevos basta repetir el punto 1.

## Qué cambia frente a Android

- Los avisos de citas programados en el celular solo existen en Android.
- El icono es el de Flutter hasta que se decida la marca. Hay que cambiarlo antes de publicar en la App Store.
- `ITSAppUsesNonExemptEncryption` está en `false` porque la app solo usa el cifrado estándar de HTTPS. Si eso cambia, hay que revisarlo.

## Comprobación sin cuenta de Apple

El flujo **iOS compila** de GitHub Actions compila la app sin firmarla cada vez que cambian `ios/` o las dependencias. No genera nada instalable.
