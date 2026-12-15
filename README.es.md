# Kube Effect

Kube Effect gira tus escritorios virtuales alrededor de un cubo para KWin 6 y
Plasma 6 en Wayland. QML puro con QtQuick3D.

[Repositorio](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Lanzamientos](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Incidencias](https://github.com/CesarGuzmanLopez/kube-effect/issues)

## Galería

Todas las capturas usan el HDRI de estudio incluido en el casco; los
escritorios usan el fondo de KDE `fondo-1.jpg`.

| | |
|---|---|
| ![Acuario en alta calidad](docs/screenshots/01-polygon-aquarium-hd.jpg)<br>Polígono, acuario Atlantis | ![Cardumen denso](docs/screenshots/02-polygon-aquarium-hd-nolayers.jpg)<br>16 peces, sin capas de ventana |
| ![Casco cilíndrico](docs/screenshots/03-cylinder-aquarium-hd.jpg)<br>Forma cilindro | ![Baja calidad](docs/screenshots/04-polygon-aquarium-low.jpg)<br>LowQuality: peces sprite, sin .glb |
| ![Bola de nieve](docs/screenshots/05-christmas-hd.jpg)<br>Escena navideña en alta calidad | ![Bola de nieve baja calidad](docs/screenshots/06-christmas-low.jpg)<br>Atrezo procedural |
| ![Tapas](docs/screenshots/07-christmas-hd-caps.jpg)<br>Tapas con degradado | ![Tapas y tapete](docs/screenshots/08-solid-caps.jpg)<br>Sin interior, tapete de suelo |
| ![Toro](docs/screenshots/09-torus.jpg)<br>Preset toro | ![Zorro](docs/screenshots/10-fox-model.jpg)<br>Modelo de zorro incluido |
| ![Pez payaso](docs/screenshots/11-clownfish-model.jpg)<br>Pez payaso incluido | ![Melatonina](docs/screenshots/12-melatonin-model.jpg)<br>Melatonina incluida |
| ![Imagen 2D](docs/screenshots/13-image-2d.jpg)<br>Billboard de imagen | ![Imagen en tapa](docs/screenshots/14-caps-image.jpg)<br>Imagen en la tapa superior |
| ![Sin suelo](docs/screenshots/15-no-floor.jpg)<br>Reflejo apagado | ![Sin agua](docs/screenshots/16-no-water.jpg)<br>Agua y burbujas apagadas |
| ![Triángulo](docs/screenshots/17-triangle-aquarium-hd.jpg)<br>3 escritorios, acuario | ![Triángulo bola](docs/screenshots/18-triangle-christmas-hd.jpg)<br>3 escritorios, bola de nieve |
| ![Hoja](docs/screenshots/19-sheet-aquarium.jpg)<br>2 escritorios se aplanan a hoja | ![Hoja con tapas](docs/screenshots/20-sheet-caps.jpg)<br>Hoja con ambas tapas |

## Vídeo

![El acuario nadando dentro del cubo](docs/video/demo.gif)

[![Recorrido de Kube effect](https://img.youtube.com/vi/q2pRkBp-pHw/maxresdefault.jpg)](https://www.youtube.com/watch?v=q2pRkBp-pHw)

## Requisitos

KWin / Plasma 6.5+ en Wayland (Qt 6.9; 6.7+ recomendado por las APIs por
pantalla), el módulo QtQuick3D de Qt 6 y **assimp**. `qt6-quick3d` declara
assimp como opcional: sin él Qt rechaza todos los .glb y el efecto pasa solo
el acuario y la bola de nieve a sus sprites y props simples (cada subsistema
afectado escribe una línea del journal que empieza por `kube-effect:` y
nombra assimp). El fondo 360° de fábrica es EXR y necesita el plugin de imagen
EXR de Qt.

| Distro | Necesario | Opcional | Plugin EXR |
|---|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (`qt6-declarative`), `assimp` | `qt6-multimedia` | `qt6-imageformats` |
| Fedora 41+ | `qt6-qtquick3d`, `assimp` | `qt6-qtmultimedia` | `qt6-qtimageformats` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes`, `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| KDE Neon | `qml6-module-qtquick3d` (`qml6-module-qtquick`), `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| openSUSE | `qt6-quick3d`, `qt6-quick3d-imports`, `libassimp6` | `qt6-multimedia-imports` | `qt6-imageformats` |

```sh
sudo pacman -S qt6-quick3d qt6-declarative assimp qt6-imageformats qt6-multimedia   # Arch
sudo dnf install qt6-qtquick3d assimp qt6-qtimageformats qt6-qtmultimedia          # Fedora
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     libassimp5 qt6-image-formats-plugins qml6-module-qtmultimedia   # Neon / Debian / Ubuntu
sudo zypper install qt6-quick3d qt6-quick3d-imports libassimp6 qt6-imageformats \
     qt6-multimedia-imports   # openSUSE
```

Un módulo que falta cuesta una función: sin multimedia no hay vídeo 360°, sin
helpers no hay tapas ni toro, sin assetutils no hay modelos incluidos, sin
shapes el degradado cae a lineal. El cubo siempre funciona.

## Instalación

Desde la KDE Store: [https://store.kde.org/p/2383743/](https://store.kde.org/p/2383743/)

### Un comando

El instalador funciona en Arch/Manjaro, Debian/Ubuntu, Fedora y openSUSE:
elige el gestor de paquetes, se detiene por debajo de **Plasma/KWin 6.5** o
**Qt 6.9**, instala las dependencias, añade el efecto con `kpackagetool6` y
escribe `LowQuality=false` y `kube-effectEnabled=true` en `kwinrc`
(ninguna otra clave se toca).

```sh
# instalación por usuario (misma línea en las cuatro distros)
curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash

# para todo el sistema, sin preguntas
curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash -s -- --system --yes

# desde el checkout: imprime cada comando primero
scripts/install.sh --dry-run
```

Opciones: `--yes`, `--dry-run`, `--system`, `--no-deps`, `--ref <tag|rama>`.
Sigue la rama por defecto del repositorio: vuelve a ejecutar el mismo comando
para actualizar un efecto ya instalado, y `--ref` fija un tag o una rama.
Pasar un script por una tubería es una decisión de confianza: lee
[scripts/install.sh](scripts/install.sh) antes de ejecutarlo.

### A mano

1. Descarga `kube-effect-<versión>.tar.gz` del último lanzamiento.
2. Instálalo desde *Preferencias del sistema → Efectos del escritorio →
   Instalar desde archivo*, o ejecuta
   `kpackagetool6 --type KWin/Effect --install kube-effect-<versión>.tar.gz`.
3. Activa **Kube Effect** y desactiva el **Cubo** integrado, luego pulsa
   **Meta+C**.

## Activar

Abre *Preferencias del sistema → Efectos del escritorio*, activa **Kube
Effect**, desactiva el **Cubo** integrado y pulsa **Meta+C**. El Cubo
integrado también registra Meta+C; con ambos activos, KWin le da la tecla a
uno de los dos.

Reasigna el atajo en *Preferencias del sistema → Atajos de teclado → KWin →
Activar Kube Effect*.

## Teclas

| Tecla | Efecto |
|---|---|
| Meta+C | abrir / cerrar (reasignable) |
| h / l | girar a izquierda / derecha |
| j / k | inclinar abajo / arriba |
| Izquierda / Derecha o a / d | escritorio anterior / siguiente |
| Arriba / Abajo o w / s | acercar / alejar el zoom (mantenido) |
| Intro / Espacio | cambiar al escritorio centrado |
| Esc | cerrar |

Una pulsación corta aplica un paso inmediato: 5° con h/l/j/k y un paso de zoom
con Arriba/Abajo (o w/s), sin animación. Mantén la tecla y sigue a 8 pasos por segundo
(40°/s). Las teclas se combinan: giro, inclinación y zoom a la vez, y las
opuestas se anulan. Izquierda/Derecha se detienen en los bordes de una forma
limitada sin saltar a la cara siguiente. El cubo sale solo en la pantalla donde
lo activaste, y un clic en otra lo cierra.

## Ajustes

*Preferencias del sistema → Efectos del escritorio → Kube Effect*: 6 pestañas,
113 ajustes, 6 idiomas.

| Pestaña | Qué ajustas |
|---|---|
| General | Forma, geometría, pantalla, calidad, inversión del ratón, atajo |
| Fondo | Color, degradado, imagen o vídeo 360°; mapeo, ajuste, rotación |
| Apariencia | Opacidad de caras, semitransparencia al girar, tapas, suelo y reflejo |
| Ventanas | Capas 3D por ventana (siguen la superficie o planas) |
| Interior | Fuente (acuario, bola de nieve, modelo, imagen, toro), colocación |
| Avanzado | Oscurecido, diagnóstico, dependencias, comando de entorno para modelos animados |

De fábrica: polígono, el HDRI de estudio incluido en el casco, el acuario
Atlantis con los modelos .glb incluidos, suelo espejo, tapas activas, capas de
ventana apagadas, caras opacas en reposo y semitransparentes (0.3) mientras
gira (semitransparencia al girar activa).

## Funciones

- **Acuario (Atlantis)**: *Interior → Fuente → Atlantis*. Cardumen Boids de
  1-40 peces .glb animados (9 especies), superficie de agua con oleaje GPU
  encendido por defecto, fondo marino, burbujas, deambulación y saltos de
  pánico con giro rápido. Necesita 3+ escritorios.
- **Bola de nieve (Navidad)**: árboles, regalos, muñeco de nieve, Papá Noel,
  luces y nieve sembrados. Necesita 3+ escritorios.
- **Modelo propio**: *Interior → Fuente → Modelo*, un archivo
  .glb/.gltf/.obj. Solo .glb anima (elige el índice del clip). Los archivos
  del usuario necesitan `QML_XHR_ALLOW_FILE_READ=1`; el KCM muestra el
  comando en *Avanzado*.
- **Tus presets**: un archivo JSON con las ocho claves de overlay (forma, gap,
  zoom, tapas, fondo, interior, suelo) en
  `~/.local/share/kwin/effects/kube-effect/presets/`. Pon su nombre en
  *General → Preset*: gana sobre los presets de fábrica y tus valores
  manuales, y si falta o está roto registra un aviso y usa el de fábrica.
  Para leerlo hace falta `QML_XHR_ALLOW_FILE_READ=1` (igual que los modelos
  propios); `scripts/kube-preset.sh` guarda, carga y borra estos archivos.
- **Imagen 2D en el interior**: Billboard mira a la cámara; Rigid queda fija
  en el marco.
- **Tapas**: cada lado tiene su propio fondo (color, degradado o su propia
  imagen), ajuste y opacidad en *Apariencia*; el globo pinta esas tapas tal
  cual. La opción *Background* es continuidad opcional con el casco, nunca de
  fábrica.
- **Espejo de suelo**: opacidad 0 es espejo puro, 100 un tapete sólido; el IOR
  fija la fuerza del reflejo; eliges qué partes se reflejan (las capas 3D de
  ventana solo se reflejan con las capas de ventana activadas).
- **Capas de ventana** (pestaña *Ventanas*): cada ventana flota delante de su
  cara y se dobla con ella de fábrica (parche curvo en la esfera y el arco del
  cilindro, dos mitades sobre el pliegue de la estrella); queda plana sobre el
  plano tangente con el interruptor de deformación apagado. Separación,
  opacidad, placa y LOD ajustables.

## Calidad

Los modelos .glb incluidos viajan con el efecto y cargan sin un archivo extra.
`LowQuality` (en *General*) viene apagado de fábrica y, al activarlo, cambia
los modelos por peces sprite y atrezo simple de la bola. Si Qt no puede leer
un .glb, normalmente porque falta assimp, el efecto pasa solo a esa variante
sprite o simple para las escenas afectadas; la línea del journal empieza por
`kube-effect:` y nombra assimp.

## Diagnóstico

- **Sprites en vez de modelos**: Qt no pudo leer el .glb, normalmente porque
  falta assimp. Instálalo y vuelve a iniciar sesión.
- **El casco muestra un color en vez del HDRI**: instala el plugin EXR.
- **Meta+C no abre nada**: desactiva el Cubo integrado o reasigna el atajo.
- **Un cambio de QML no aparece**: KWin cachea el QML del efecto por proceso
  del compositor; reinicia KWin o la sesión anidada.
- **Tu modelo queda en su pose de reposo**: define
  `QML_XHR_ALLOW_FILE_READ=1` y vuelve a iniciar sesión (el KCM muestra el
  comando exacto en *Avanzado*).

## Créditos y licencia

El código, la configuración, la documentación, las capturas y las texturas
procedurales son GPL-3.0-or-later (Cesar Gerardo Guzman Lopez): puedes usarlos,
estudiarlos, compartirlos y modificarlos, y las obras derivadas siguen siendo
software libre. Los archivos QML que parten del ejemplo QML de KDE conservan
el copyright de Vlad Zahorodnii y se distribuyen con la misma licencia, porque
su dedicación CC0 original permitía relicenciar. Los assets de terceros
incluidos mantienen su licencia (CC0-1.0 o CC BY 4.0) y están listados en
[docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md).

---

[Read in English](README.md)
