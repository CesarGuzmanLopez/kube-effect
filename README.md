# Kube Effect

Your virtual desktops wrapped around a cube you spin with a shortcut — the
classic KDE cube, rebuilt for KWin 6 / Plasma 6 in pure QML with QtQuick3D.
Nothing to compile, no native module, Wayland only.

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
   `kpackagetool6 --type KWin/Effect --install kube-effect.tar.gz`.
3. Enable "Kube Effect" and turn the built-in "Cube" off. Press **Meta+C**.

> **Both effects register Meta+C.** If the built-in Cube stays enabled, KWin
> gives the key to only one of them; the KCM shows the same warning under
> *Advanced*.

The bundled models (the aquarium fish, the fox, the clownfish) animate out of
the box: their animation data ships embedded in the package. A model **you**
pick is read with `XMLHttpRequest`, which Qt blocks for `file://` unless the
session carries `QML_XHR_ALLOW_FILE_READ=1`. Run this once and log back in — the same
command is shown, ready to copy, in *Advanced → About*:

```sh
mkdir -p ~/.config/environment.d && \
  echo QML_XHR_ALLOW_FILE_READ=1 > ~/.config/environment.d/kube-effect.conf
```

Nothing can set it for you: a KPackage is data only (KWin effects have no
install hooks) and KWin reads the variable when the compositor starts. Without
it the models load but stay in their rest pose; the rest of the effect is
unaffected.

## Requirements

KWin / Plasma 6.0+ on Wayland (6.6+ recommended) and the QtQuick3D module of
Qt 6. Every distro ships it, under a different name:

| Distro | Required | Optional |
|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (+ `qt6-declarative`) | `qt6-multimedia` |
| KDE Neon | `qml6-module-qtquick3d` (+ `qml6-module-qtquick`) | `qml6-module-qtmultimedia` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes` | `qml6-module-qtmultimedia` |
| Fedora 41+ | `qt6-qtquick3d` | `qt6-qtmultimedia` |
| openSUSE | `qt6-quick3d` | `qt6-multimedia-imports` |

Install them with your package manager (*Discover* or *GNOME Software* shows
the same names), or:

```sh
sudo pacman -S qt6-quick3d qt6-declarative qt6-multimedia      # Arch
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     qml6-module-qtmultimedia                                  # Neon / Debian / Ubuntu
sudo dnf install qt6-qtquick3d qt6-qtmultimedia                # Fedora
```

What a missing module costs: `qt6-multimedia` only disables the 360° video
background; the Quick3D helpers only disable the caps and the torus preset;
`assetutils` only disables the bundled fish and models; `qtquick-shapes` only
disables the radial gradient (it falls back to linear). The cube, the window
layers, the aquarium, the snow globe and the mirror keep working. Any GPU
QtQuick3D supports is enough (Mesa on Intel/AMD, proprietary NVIDIA on
Wayland).

## What you get

- Polygon, cylinder and flat-sheet solids, with independent top and bottom
  caps (colour, gradient or image).
- 3D window layers, one flat quad per window, on by default.
- Interiors: the Atlantis aquarium (9 species, water, seabed, flora, bubbles,
  breaches, a shake disturbance), the Christmas snow globe (decorated tree,
  snowy pines, gifts, snowman, Santa, multicolour light string with four
  patterns, falling snow that piles up and a shake blizzard), a bundled fox,
  your own `.glb`/`.gltf`/`.obj`, a 2D image and a torus.
- A geometric floor mirror, per-screen drawing, and LOD for the school, the
  reflection and the window layers.
- 101 settings, translated into 6 languages (es fr zh_CN ja de pt_BR).

## Settings

Everything lives in the KCM: *System Settings → Desktop Effects → Kube
Effect*, one tab per area. The shortcut is in *System Settings → Keyboard
Shortcuts → KWin → Toggle Kube Effect* (Meta+C by default).

## Credits & licence

The code is **CC0-1.0** (public-domain dedication), © Cesar Gerardo Guzman
Lopez: use it, change it and ship it, commercially or not, with no attribution
required. The eight QML files that start from KDE's QML effect example keep
Vlad Zahorodnii's copyright and the same CC0-1.0 grant.

Bundled assets keep their own licences (CC0-1.0 or CC BY 4.0) and are credited
in [docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md): Poly Pizza models by Alex
Safayan, Quaternius, jeremy, Chris Lee, J-Toastie, Matt Connors, CreativeTrio,
ParfaitUwU, Jarlan Perez, MiniPoly and Jeff Larson; the Poly Haven snow and
sand textures (CC0); the Vinish.dev fish (CC BY 4.0); the Vuena and tevy packs
(CC0); and the Khronos fox sample (CC BY 4.0). The snowflake sprite and the
water caustics are original work (CC0).
