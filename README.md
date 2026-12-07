# Kube Effect

Your virtual desktops wrap around a cube you spin with a shortcut. It is the
KDE cube again, written for KWin 6 and Plasma 6 in QML with QtQuick3D. There
is nothing to compile and no native module, and it runs on Wayland only.

[Repository](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

| | |
|---|---|
| ![Polygon cube: four desktops, the aquarium inside, 3D window layers on the faces](docs/screenshots/01-polygon-cube.jpg) | ![Cylinder shape with the same content](docs/screenshots/02-cylinder.jpg) |
| ![Three desktops: a triangular prism with the same aquarium](docs/screenshots/05-triangle-three-desktops.jpg) | ![Solid with no interior: both caps on, the floor mat visible](docs/screenshots/06-solid-without-aquarium.jpg) |
| ![Two-sided flat sheet used with 1-2 desktops, with its floor mirror](docs/screenshots/04-flat-sheet.jpg) | |

## Install

1. Download `kube-effect.tar.gz` from the latest release.
2. Install it from *System Settings → Desktop Effects → Install from file*, or
   run `kpackagetool6 --type KWin/Effect --install kube-effect.tar.gz`.
3. Enable "Kube Effect" and turn the built-in "Cube" off, then press
   **Meta+C**.

The built-in Cube registers Meta+C too. If you leave it on, KWin gives the key
to one of the two. The KCM shows the same warning under *Advanced*.

The bundled models need no setup: the package carries their animation data.
Qt reads a model you pick yourself with `XMLHttpRequest`, and blocks
`file://` unless the session sets `QML_XHR_ALLOW_FILE_READ=1`. Run this once,
then log back in. The KCM shows the same command in *Advanced → About*:

```sh
mkdir -p ~/.config/environment.d && \
  echo QML_XHR_ALLOW_FILE_READ=1 > ~/.config/environment.d/kube-effect.conf
```

The package cannot do it for you. A KPackage holds data and KWin effects have
no install hooks, and KWin reads the variable when the compositor starts.
Without it your own models load but hold their rest pose. Everything else
works.

## Requirements

KWin / Plasma 6.0 or newer on Wayland (6.6 or newer recommended), the
QtQuick3D module of Qt 6 and **assimp**. `qt6-quick3d` lists assimp as an
optional dependency, and without it Qt rejects every `.glb` with
`Unsupported`, so the interior stays empty. Each distribution names them
differently:

| Distro | Required | Optional |
|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (+ `qt6-declarative`) and `assimp` | `qt6-multimedia` |
| KDE Neon | `qml6-module-qtquick3d` (+ `qml6-module-qtquick`) and `libassimp5` | `qml6-module-qtmultimedia` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes`, `libassimp5` | `qml6-module-qtmultimedia` |
| Fedora 41+ | `qt6-qtquick3d` and `assimp` | `qt6-qtmultimedia` |
| openSUSE | `qt6-quick3d` and `libassimp5` | `qt6-multimedia-imports` |

Use your package manager (*Discover* and *GNOME Software* list the same
names), or:

```sh
sudo pacman -S qt6-quick3d qt6-declarative assimp qt6-multimedia   # Arch
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     libassimp5 qml6-module-qtmultimedia                       # Neon / Debian / Ubuntu
sudo dnf install qt6-qtquick3d assimp qt6-qtmultimedia          # Fedora
sudo zypper install qt6-quick3d assimp qt6-multimedia-imports  # openSUSE
```

A missing module costs you one feature. Without `qt6-multimedia` there is no
360° video background. Without the Quick3D helpers the caps and the torus
preset stay hidden. Without `assetutils` the bundled fish and models stay
hidden. Without `qtquick-shapes` the radial gradient falls back to a linear
one. The cube, the window layers, the aquarium, the snow globe and the mirror
keep working. Any GPU that QtQuick3D supports will do (Mesa on Intel and AMD,
the NVIDIA driver on Wayland).

## What it does

- Draws polygon, cylinder and flat-sheet solids, each cap configured on its
  own (colour, gradient or image).
- Floats every window as a flat 3D layer in front of its face. On by default.
- Fills the interior: an Atlantis aquarium (9 species, water, seabed, flora,
  bubbles, breaching jumps, a shake response), a Christmas snow globe
  (decorated tree, snowy pines, gifts, snowman, Santa, a light string with
  four patterns, snow that piles up and blows when you shake it), a bundled
  fox, your own `.glb`/`.gltf`/`.obj`, a 2D image or a torus.
- Mirrors the solid on a geometric floor, draws on one screen at a time, and
  drops detail with distance for the school, the reflection and the window
  layers.
- Exposes 102 settings, translated into 6 languages (es, fr, zh_CN, ja, de,
  pt_BR).

## Settings

Open *System Settings → Desktop Effects → Kube Effect*. Each tab covers one
area. Change the shortcut in *System Settings → Keyboard Shortcuts → KWin →
Toggle Kube Effect* (Meta+C by default).

## Credits and licence

The code is CC0-1.0, a public-domain dedication by Cesar Gerardo Guzman
Lopez. Use it, change it, ship it, with or without attribution. Eight QML
files start from KDE's QML effect example and keep Vlad Zahorodnii's
copyright under the same CC0-1.0 grant.

Bundled assets keep their own licences and appear in
[docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md): Poly Pizza models by Alex
Safayan, Quaternius, jeremy, Chris Lee, J-Toastie, Matt Connors, CreativeTrio,
ParfaitUwU, Jarlan Perez, MiniPoly and Jeff Larson; snow and sand textures
from Poly Haven (CC0); fish from Vinish.dev (CC BY 4.0); the Vuena and tevy
packs (CC0); the Khronos fox sample (CC BY 4.0). The snowflake sprite and the
water caustics are original work (CC0).
