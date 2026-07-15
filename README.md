# hiRar 📦

Descompresor para macOS al estilo WinRAR. Abre y extrae **RAR, ZIP, 7z, TAR, GZ, XZ, BZ2, ISO, CAB** y más, con interfaz nativa y menú de clic derecho en el Finder.

## Características

- ✅ Extrae RAR (v4 y v5), ZIP, 7z, TAR, GZ, TGZ, XZ, BZ2, LZ4, ZST, ISO, CAB, CPIO…
- ✅ Menú de clic derecho en el Finder: **«Extraer aquí»** y **«Extraer en carpeta con su nombre»**, como en Windows
- ✅ Arrastra y suelta cualquier archivo comprimido a la ventana
- ✅ Vista del contenido con tamaños y fechas antes de extraer
- ✅ Extrae todo o solo los archivos seleccionados
- ✅ Soporta archivos protegidos con contraseña
- ✅ Nombres con acentos y caracteres especiales (archivos creados en Windows)
- ✅ No necesita instalar nada más: todas las librerías van incluidas

## Descarga e instalación

1. Descarga **[hiRar-1.0.dmg](https://github.com/Xean001/hiRar/raw/main/hiRar-1.0.dmg)** (descarga directa).
2. Abre el DMG y arrastra **hiRar.app** a la carpeta **Aplicaciones**.
3. (Opcional pero recomendado) Doble clic en **«Instalar menú de clic derecho.command»** para tener las opciones de extraer al hacer clic derecho en el Finder.

### Primera apertura (importante)

macOS bloquea las apps descargadas de internet que no están notarizadas por Apple. Para desbloquearla **(solo la primera vez)**:

1. Haz doble clic en hiRar — aparecerá un aviso de que no se puede abrir.
2. Ve a **Ajustes del Sistema → Privacidad y seguridad**.
3. Baja hasta el final y pulsa **«Abrir de todos modos»**.

Si el `.command` del menú contextual también sale bloqueado: clic derecho sobre él → **Abrir** → **Abrir**.

## Cómo se usa

**Desde el Finder (como WinRAR):** clic derecho sobre un `.rar` (o zip, 7z…) → **Acciones rápidas** →

- **Extraer aquí** — extrae el contenido junto al archivo
- **Extraer en carpeta con su nombre** — crea una carpeta con el nombre del archivo y extrae dentro

Al terminar aparece una notificación.

**Desde la app:** abre hiRar (o doble clic en un archivo comprimido si la pusiste como app por defecto), arrastra el archivo a la ventana, revisa el contenido y pulsa **Extraer todo** o selecciona archivos y pulsa **Extraer selección**. Si el archivo tiene contraseña, te la pedirá.

**Para que el doble clic en un `.rar` abra hiRar:** clic derecho sobre un `.rar` → *Obtener información* → *Abrir con* → hiRar → *Cambiar todo…*

## Requisitos

- macOS 13 (Ventura) o superior
- Mac con Apple Silicon (M1, M2, M3, M4…)

## Compilar desde el código

Necesitas Xcode Command Line Tools y [Homebrew](https://brew.sh):

```bash
brew install libarchive
git clone https://github.com/Xean001/hiRar.git
cd hiRar
./Scripts/build-app.sh          # genera hiRar.app
./Scripts/install-context-menu.sh   # instala los menús de clic derecho
```

## Cómo funciona

La app está escrita en **Swift + SwiftUI** y usa [libarchive](https://www.libarchive.org) como motor de descompresión, embebido dentro del bundle (no hace falta tener Homebrew para usarla). La extracción se hace con protecciones contra rutas maliciosas (`../`) y symlinks.

## Licencia

Uso libre. libarchive se distribuye bajo su [licencia BSD](https://github.com/libarchive/libarchive/blob/master/COPYING).
