# Kube Effect

Tus escritorios virtuales giran alrededor de un cubo que mueves con un atajo.
Es el cubo de KDE otra vez, escrito para KWin 6 y Plasma 6 en QML con
QtQuick3D. No hay nada que compilar ni módulo nativo, y solo funciona en
Wayland.

[Repositorio](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

| | |
|---|---|
| ![Cubo polígono: cuatro escritorios, el acuario dentro y capas de ventana 3D en las caras](docs/screenshots/01-polygon-cube.jpg) | ![Forma de cilindro con el mismo contenido](docs/screenshots/02-cylinder.jpg) |
| ![Tres escritorios: prisma triangular con el mismo acuario](docs/screenshots/05-triangle-three-desktops.jpg) | ![Sólido sin interior: ambas tapas activas y el tapete del suelo visible](docs/screenshots/06-solid-without-aquarium.jpg) |
| ![Hoja plana de dos caras con 1-2 escritorios y su espejo de suelo](docs/screenshots/04-flat-sheet.jpg) | |

## Instalación

1. Descarga `kube-effect.tar.gz` de la última release.
2. Instálalo desde *Preferencias del sistema → Efectos de escritorio →
   Instalar desde archivo*, o ejecuta
   `kpackagetool6 --type KWin/Effect --install kube-effect.tar.gz`.
3. Activa «Kube Effect», desactiva el «Cube» integrado y pulsa **Meta+C**.

El Cube integrado también registra Meta+C. Si lo dejas activo, KWin da la
tecla a uno de los dos. El KCM muestra el mismo aviso en *Avanzado*.

Los modelos incluidos no necesitan configuración: el paquete lleva sus datos
de animación. Un modelo que elijas tú lo lee Qt con `XMLHttpRequest`, que
bloquea `file://` salvo que la sesión defina `QML_XHR_ALLOW_FILE_READ=1`.
Ejecuta esto una vez y vuelve a iniciar sesión. El KCM muestra el mismo
comando en *Avanzado → Acerca de*:

```sh
mkdir -p ~/.config/environment.d && \
  echo QML_XHR_ALLOW_FILE_READ=1 > ~/.config/environment.d/kube-effect.conf
```

El paquete no puede hacerlo por ti. Un KPackage lleva datos, los efectos de
KWin no tienen hooks de instalación, y KWin lee la variable al arrancar el
compositor. Sin ella tus modelos cargan pero se quedan en su pose de reposo.
El resto funciona igual.

## Requisitos

KWin / Plasma 6.0 o superior en Wayland (6.6 o superior recomendado), el
módulo QtQuick3D de Qt 6 y **assimp**. `qt6-quick3d` declara assimp como
dependencia opcional, y sin ella Qt rechaza todo `.glb` con `Unsupported`:
el interior se queda vacío. Cada distribución los nombra distinto:

| Distribución | Necesario | Opcional |
|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (+ `qt6-declarative`) y `assimp` | `qt6-multimedia` |
| KDE Neon | `qml6-module-qtquick3d` (+ `qml6-module-qtquick`) y `libassimp5` | `qml6-module-qtmultimedia` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes`, `libassimp5` | `qml6-module-qtmultimedia` |
| Fedora 41+ | `qt6-qtquick3d` y `assimp` | `qt6-qtmultimedia` |
| openSUSE | `qt6-quick3d` y `libassimp5` | `qt6-multimedia-imports` |

Usa tu gestor de paquetes (*Descubrir* y *GNOME Software* listan los mismos
nombres), o:

```sh
sudo pacman -S qt6-quick3d qt6-declarative assimp qt6-multimedia   # Arch
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     libassimp5 qml6-module-qtmultimedia                       # Neon / Debian / Ubuntu
sudo dnf install qt6-qtquick3d assimp qt6-qtmultimedia          # Fedora
sudo zypper install qt6-quick3d assimp qt6-multimedia-imports  # openSUSE
```

Cada módulo que falte te cuesta una función. Sin `qt6-multimedia` no hay
fondo de vídeo 360°. Sin los helpers de Quick3D no aparecen las tapas ni el
preset de toro. Sin `assetutils` no aparecen los peces ni los modelos
incluidos. Sin `qtquick-shapes` el degradado radial pasa a lineal. El cubo,
las capas de ventana, el acuario, la bola de nieve y el espejo siguen
funcionando. Sirve cualquier GPU que QtQuick3D soporte (Mesa en Intel y AMD,
el driver de NVIDIA en Wayland).

## Qué hace

- Dibuja sólidos de polígono, cilindro y hoja plana, con cada tapa
  configurada por su lado (color, degradado o imagen).
- Flota cada ventana como una capa 3D plana delante de su cara. Activo por
  defecto.
- Rellena el interior: un acuario Atlantis (9 especies, agua, suelo, flora,
  burbujas, saltos, respuesta al agitado), una bola de nieve navideña (árbol
  decorado, pinos nevados, regalos, muñeco, Papá Noel, una cadena de luces con
  cuatro patrones, nieve que se acumula y vuela al agitar), el zorro incluido,
  tu propio `.glb`/`.gltf`/`.obj`, una imagen 2D o un toro.
- Refleja el sólido en un suelo geométrico, dibuja en una pantalla cada vez y
  baja el detalle con la distancia en el cardumen, el reflejo y las capas de
  ventana.
- Expone 102 ajustes, traducidos a 6 idiomas (es, fr, zh_CN, ja, de, pt_BR).

## Ajustes

Abre *Preferencias del sistema → Efectos de escritorio → Kube Effect*. Cada
pestaña cubre un área. El atajo se cambia en *Preferencias del sistema →
Atajos → KWin → Toggle Kube Effect* (Meta+C por defecto).

## Créditos y licencia

El código es CC0-1.0, una dedicación al dominio público de Cesar Gerardo
Guzman Lopez. Úsalo, modifícalo y distribúyelo, con atribución o sin ella.
Ocho archivos QML parten del ejemplo de efecto QML de KDE y conservan el
copyright de Vlad Zahorodnii con la misma licencia CC0-1.0.

Los assets incluidos conservan sus licencias y aparecen en
[docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md): modelos de Poly Pizza de Alex
Safayan, Quaternius, jeremy, Chris Lee, J-Toastie, Matt Connors, CreativeTrio,
ParfaitUwU, Jarlan Perez, MiniPoly y Jeff Larson; texturas de nieve y arena de
Poly Haven (CC0); peces de Vinish.dev (CC BY 4.0); los packs de Vuena y tevy
(CC0); el zorro de ejemplo de Khronos (CC BY 4.0). El sprite del copo y las
cáusticas del agua son trabajo propio (CC0).
