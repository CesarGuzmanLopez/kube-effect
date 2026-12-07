# Kube Effect

Kube Effect hace girar tus escritorios virtuales alrededor de un cubo para
KWin 6 y Plasma 6 en Wayland. QML puro con QtQuick3D: nada que compilar, sin
módulo nativo.

[Repositorio](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

## Galería

Todas las capturas usan el HDRI de estudio incluido como casco. Los
escritorios usan el fondo de Plasma `fondo-1.jpg`.

| | |
|---|---|
| **01 · Polígono, acuario en alta calidad**<br>12 peces en tamaño 22, sin capas de ventana, espejo en el suelo, sin tapas<br>![Polígono con el acuario Atlantis](docs/screenshots/01-polygon-aquarium-hd.jpg) | **02 · Polígono, cardumen denso**<br>16 peces en tamaño 26, agua al 72%, sin capas de ventana<br>![Polígono sin capas de ventana](docs/screenshots/02-polygon-aquarium-hd-nolayers.jpg) |
| **03 · Cilindro**<br>Atlantis en alta calidad, 12 peces en tamaño 22, sin capas de ventana<br>![Cilindro con el acuario Atlantis](docs/screenshots/03-cylinder-aquarium-hd.jpg) | **04 · Calidad baja**<br>12 peces de sprite en tamaño 22, sin .glb cargado<br>![Polígono en calidad baja](docs/screenshots/04-polygon-aquarium-low.jpg) |
| **05 · Bola de nieve, alta calidad**<br>5 árboles, 6 regalos, muñeco, Papá Noel, luces de persecución, nieve al 70%<br>![Bola de nieve navideña](docs/screenshots/05-christmas-hd.jpg) | **06 · Bola de nieve, calidad baja**<br>Árbol y Papá Noel procedurales, luces de parpadeo<br>![Bola de nieve en calidad baja](docs/screenshots/06-christmas-low.jpg) |
| **07 · Bola de nieve con tapas**<br>Degradado azul y dorado en la tapa superior al 80%, capas de ventana<br>![Bola de nieve con tapa superior](docs/screenshots/07-christmas-hd-caps.jpg) | **08 · Sin interior, con tapas**<br>Degradados en ambas tapas, tapete del suelo al 30%<br>![Sólido con tapas y tapete](docs/screenshots/08-solid-caps.jpg) |
| **09 · Preset de toro**<br>Toro cian, capas de ventana<br>![Toro interior](docs/screenshots/09-torus.jpg) | **10 · Zorro incluido**<br>Girando<br>![Modelo de zorro](docs/screenshots/10-fox-model.jpg) |
| **11 · Pez payaso incluido**<br>Girando<br>![Modelo de pez payaso](docs/screenshots/11-clownfish-model.jpg) | **12 · Melatonina incluida**<br>Girando<br>![Modelo de melatonina](docs/screenshots/12-melatonin-model.jpg) |
| **13 · Imagen 2D**<br>El JPG de estudio incluido, cartel<br>![Imagen 2D interior](docs/screenshots/13-image-2d.jpg) | **14 · Imagen en la tapa**<br>Tapa superior con la imagen de estudio, tapa inferior de color, tapete al 30%<br>![Imagen en la tapa superior](docs/screenshots/14-caps-image.jpg) |
| **15 · Sin suelo**<br>Atlantis en alta calidad, reflejo del suelo apagado<br>![Acuario sin el suelo](docs/screenshots/15-no-floor.jpg) | **16 · Sin agua**<br>Atlantis en alta calidad sin agua ni burbujas, 16 peces en tamaño 26<br>![Acuario sin la capa de agua](docs/screenshots/16-no-water.jpg) |
| **17 · 3 escritorios**<br>Prisma triangular, Atlantis en alta calidad<br>![Prisma triangular con el acuario](docs/screenshots/17-triangle-aquarium-hd.jpg) | **18 · 3 escritorios, bola de nieve**<br>Alta calidad<br>![Prisma triangular con la bola de nieve](docs/screenshots/18-triangle-christmas-hd.jpg) |
| **19 · 2 escritorios**<br>Hoja plana; Atlantis necesita 3+ escritorios, así que queda oculto<br>![Hoja plana](docs/screenshots/19-sheet-aquarium.jpg) | **20 · Hoja plana con tapas**<br>Ambas tapas y el tapete del suelo<br>![Hoja plana con tapas](docs/screenshots/20-sheet-caps.jpg) |

## Instalación

1. Descarga `kube-effect-<version>.tar.gz` de la última release.
2. Instálalo desde *Preferencias del sistema → Efectos de escritorio →
   Instalar desde archivo*, o ejecuta
   `kpackagetool6 --type KWin/Effect --install kube-effect-<version>.tar.gz`.
3. Activa **Kube Effect**, desactiva el **Cube** integrado y pulsa **Meta+C**.

El Cube integrado también registra Meta+C. Si lo dejas activo, KWin da la
tecla a uno de los dos. El KCM muestra el mismo aviso en *Avanzado*.

## Arranque rápido

- Crea 3 o más escritorios virtuales para ver el acuario y la bola de nieve.
- Con 1 o 2 escritorios el sólido se aplana en una hoja y ambas escenas
  quedan ocultas a propósito.
- El atajo se cambia en *Preferencias del sistema → Atajos → KWin → Toggle
  Kube Effect*.

## Opciones

Abre *Preferencias del sistema → Efectos de escritorio → Kube Effect*. El KCM
tiene 6 pestañas y 102 ajustes, traducidos a 6 idiomas.

| Pestaña | Qué ajustas |
|---|---|
| General | Forma, geometría, calidad, bordes y esquinas de activación, atajo |
| Fondo | Color, degradado, imagen o vídeo 360°; mapeo, ajuste, rotación |
| Apariencia | Opacidad de caras, tapas, suelo y reflejo |
| Ventanas | Capas 3D planas de ventana |
| Interior | Fuente, acuario, bola de nieve, modelo, imagen, toro |
| Avanzado | Atenuación, pantalla, diagnóstico, dependencias, comando de modelos animados, Acerca de |

Valores de fábrica:

- Forma: Polígono. Fondo: Imagen con el HDRI EXR de estudio incluido como
  casco.
- Interior: el acuario Atlantis con calidad baja activada, así no necesita
  nada instalado: 7 peces sprite en tamaño 9, agua, suelo y burbujas activos.
- Capas de ventana 3D desactivadas. Caras totalmente opacas en reposo
  (`FaceOpacity` 1) y muy transparentes al girar (`FaceRotationOpacity`
  0.3; la pila de ventanas la sigue con `WindowLayerRotationOpacity` 0.3).
  Espejo del suelo activo con opacidad 0 e IOR 1.5. Tapas activas. Ratón
  invertido en ambos ejes. El interior no gira.
- Calidad baja apagada carga los peces `.glb` incluidos y necesita assimp.
  `ModelExample` sigue en Fox; la fuente activa es Atlantis.

## Tutoriales

### Acuario

1. Pon *Interior → Fuente* en Atlantis.
2. Ajusta peces (1-40), tamaño, velocidad, nivel y opacidad del agua, suelo,
   burbujas, salto y semilla.
3. La alta calidad carga los .glb y necesita assimp. La calidad baja los
   cambia por un sprite.

### Bola de nieve

1. Pon *Interior → Fuente* en Christmas.
2. Activa árboles, regalos, muñeco, Papá Noel, el patrón de luces
   (fija/parpadeo/persecución/titileo), cantidad de nieve y suelo.
3. La alta calidad usa los props incluidos; la baja dibuja un árbol y un Papá
   Noel procedurales.

### Tu propio modelo

1. Pon *Interior → Fuente* en Modelo y elige un archivo .glb, .gltf o .obj.
2. Elige un índice de clip para un .glb animado. .gltf y .obj quedan
   estáticos.
3. Tu archivo necesita `QML_XHR_ALLOW_FILE_READ=1` (el KCM muestra el
   comando). Los modelos incluidos llevan sus clips y no lo necesitan.

### Imagen 2D

1. Pon *Interior → Fuente* en Imagen y elige una imagen local.
2. Cartel mantiene el plano mirando a la cámara; Rígida lo fija al marco.

### Tapas

1. Abre *Apariencia → Tapa superior* o *Tapa inferior*.
2. Cada lado tiene su propio encendido, contenido (color, degradado, imagen),
   color, tipo de degradado, ajuste de imagen y opacidad.

### Espejo del suelo

1. Abre *Apariencia → Suelo*.
2. Opacidad 0 da un espejo puro; 100 da un tapete sólido. El IOR de 1 a 3 fija
   la fuerza del reflejo. Elige qué partes se reflejan.

### Capas de ventana

1. Abre la pestaña *Ventanas*.
2. Cada ventana flota como un quad plano delante de su cara. Ajusta
   separación, opacidad, sombra, placa y LOD.

### Formas del sólido

1. Abre *General → Forma*.
2. Elige polígono o cilindro. Con 1-2 escritorios obtienes la hoja plana.

### Fondo

1. Abre la pestaña *Fondo* y elige color, degradado, imagen o vídeo 360°.
2. El mapeo equirectangular envuelve la imagen como panorama; Plano pinta una
   capa. Ajusta el encaje y la rotación.

### Activación

1. Abre *General → Activación* y define los bordes y esquinas de pantalla.
2. El atajo es Meta+C por defecto. Desactiva el Cube integrado para que la
   tecla llegue a Kube Effect.

### Varias pantallas

1. *Avanzado* dibuja el cubo solo en la pantalla donde lo activaste.
2. Las otras pantallas no muestran nada, y un clic allí cierra el cubo.

## Requisitos

KWin / Plasma 6.0 o superior en Wayland (6.6 o superior recomendado), el
módulo QtQuick3D de Qt 6 y **assimp**. `qt6-quick3d` declara assimp como
dependencia opcional, y sin ella Qt rechaza todo .glb con `Unsupported`: el
interior queda vacío. El fondo 360 incluido es un EXR y necesita el plugin de
imagen EXR de Qt.

| Distribución | Necesario | Opcional | Plugin EXR |
|---|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (`qt6-declarative`), `assimp` | `qt6-multimedia` | `qt6-imageformats` |
| Fedora 41+ | `qt6-qtquick3d`, `assimp` | `qt6-qtmultimedia` | `qt6-qtimageformats` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes`, `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| KDE Neon | `qml6-module-qtquick3d` (`qml6-module-qtquick`), `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| openSUSE | `qt6-quick3d`, `libassimp5` | `qt6-multimedia-imports` | `qt6-imageformats` |

Usa tu gestor de paquetes, o:

```sh
sudo pacman -S qt6-quick3d qt6-declarative assimp qt6-imageformats qt6-multimedia   # Arch
sudo dnf install qt6-qtquick3d assimp qt6-qtimageformats qt6-qtmultimedia          # Fedora
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     libassimp5 qt6-image-formats-plugins qml6-module-qtmultimedia   # Neon / Debian / Ubuntu
sudo zypper install qt6-quick3d libassimp5 qt6-imageformats qt6-multimedia-imports  # openSUSE
```

Cada módulo que falte cuesta una función. Sin `qt6-multimedia` no hay fondo
de vídeo 360°. Sin los helpers de Quick3D no hay tapas ni preset de toro. Sin
assetutils no hay peces ni modelos incluidos. Sin `qtquick-shapes` el
degradado radial pasa a lineal. El cubo, las capas de ventana, el acuario, la
bola de nieve y el espejo siguen funcionando. Sirve cualquier GPU que
QtQuick3D soporte.

## Problemas frecuentes

- **El interior queda vacío**: instala assimp.
- **El casco muestra un color en vez del HDRI**: instala el plugin de imagen
  EXR.
- **Meta+C no abre nada**: desactiva el Cube integrado o cambia el atajo.
- **Un cambio de QML no aparece**: KWin cachea el QML del efecto por proceso
  compositor. Reinicia KWin o la sesión anidada.
- **Tu modelo se queda en su pose de reposo**: define
  `QML_XHR_ALLOW_FILE_READ=1` y vuelve a iniciar sesión. El KCM muestra el
  comando exacto en *Avanzado*.

## Créditos y licencia

El código es CC0-1.0, una dedicación al dominio público de Cesar Gerardo
Guzman Lopez. Úsalo, modifícalo y distribúyelo, con atribución o sin ella.
Ocho archivos QML parten del ejemplo de efecto QML de KDE y conservan el
copyright de Vlad Zahorodnii con la misma licencia.

Los assets incluidos conservan sus licencias, todas redistribuibles, y
aparecen en [docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md). El HDRI de estudio
y las texturas de nieve y arena de Poly Haven son CC0. Los peces de Vinish son
CC BY 4.0. Los packs de Vuena y tevy son CC0. El zorro de ejemplo de Khronos
es CC BY 4.0. El sprite del copo y las cáusticas del agua son trabajo propio,
CC0. El fondo de escritorio de las capturas es el fondo de Plasma
`fondo-1.jpg`.
