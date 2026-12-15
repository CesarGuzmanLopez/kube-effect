# Kube Effect

Kube Effect spins your virtual desktops around a cube for KWin 6 and Plasma 6
on Wayland. Pure QML and QtQuick3D.

[Repository](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

## Gallery

All shots use the included studio HDRI on the hull; the desktops use the KDE
wallpaper `fondo-1.jpg`.

| | |
|---|---|
| ![Aquarium, high quality](docs/screenshots/01-polygon-aquarium-hd.jpg)<br>Polygon, Atlantis aquarium | ![Dense school](docs/screenshots/02-polygon-aquarium-hd-nolayers.jpg)<br>16 fish, no window layers |
| ![Cylinder shell](docs/screenshots/03-cylinder-aquarium-hd.jpg)<br>Cylinder shape | ![Low quality sprites](docs/screenshots/04-polygon-aquarium-low.jpg)<br>LowQuality: sprite fish, no .glb |
| ![Snow globe](docs/screenshots/05-christmas-hd.jpg)<br>Christmas scene, high quality | ![Snow globe low quality](docs/screenshots/06-christmas-low.jpg)<br>Procedural props |
| ![Caps](docs/screenshots/07-christmas-hd-caps.jpg)<br>Gradient caps | ![Solid caps and mat](docs/screenshots/08-solid-caps.jpg)<br>No interior, floor mat |
| ![Torus](docs/screenshots/09-torus.jpg)<br>Torus preset | ![Fox](docs/screenshots/10-fox-model.jpg)<br>Bundled fox model |
| ![Clownfish](docs/screenshots/11-clownfish-model.jpg)<br>Bundled clownfish | ![Melatonin](docs/screenshots/12-melatonin-model.jpg)<br>Bundled melatonin |
| ![Image interior](docs/screenshots/13-image-2d.jpg)<br>2D image billboard | ![Cap image](docs/screenshots/14-caps-image.jpg)<br>Image on the top cap |
| ![No floor](docs/screenshots/15-no-floor.jpg)<br>Reflection off | ![No water](docs/screenshots/16-no-water.jpg)<br>Water and bubbles off |
| ![Triangle](docs/screenshots/17-triangle-aquarium-hd.jpg)<br>3 desktops, aquarium | ![Triangle globe](docs/screenshots/18-triangle-christmas-hd.jpg)<br>3 desktops, snow globe |
| ![Sheet](docs/screenshots/19-sheet-aquarium.jpg)<br>2 desktops flatten to a sheet | ![Sheet with caps](docs/screenshots/20-sheet-caps.jpg)<br>Sheet, both caps |

## Video

![The aquarium swimming inside the cube](docs/video/demo.gif)

[![Kube effect walkthrough](https://img.youtube.com/vi/q2pRkBp-pHw/maxresdefault.jpg)](https://www.youtube.com/watch?v=q2pRkBp-pHw)

## Requirements

KWin / Plasma 6.5+ on Wayland (Qt 6.9; 6.7+ recommended for the per-screen
APIs), the QtQuick3D module of Qt 6 and **assimp**. `qt6-quick3d` lists
assimp as optional: without it Qt rejects every .glb, and the effect switches
the aquarium and the snow globe to their sprites and simple props by itself
(each affected subsystem logs one `kube-effect:` line naming assimp). The
default 360 background is an EXR and needs Qt's EXR image plugin.

| Distro | Required | Optional | EXR plugin |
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

A missing module costs one feature: no multimedia means no 360° video, no
helpers means no caps or torus preset, no assetutils means no bundled models,
no shapes falls back to a linear gradient. The cube itself always works.

## Install

From the KDE Store: [https://store.kde.org/p/2383743/](https://store.kde.org/p/2383743/)

### One command

The installer works on Arch/Manjaro, Debian/Ubuntu, Fedora and openSUSE: it
picks the package manager, stops below **Plasma/KWin 6.5** or **Qt 6.9**,
installs the dependencies, adds the effect with `kpackagetool6` and writes
`LowQuality=false` plus `kube-effectEnabled=true` in `kwinrc` (no other
key is touched).

```sh
# per-user install (the same line on all four distros)
curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash

# system-wide, no prompts
curl -fsSL https://raw.githubusercontent.com/CesarGuzmanLopez/kube-effect/main/scripts/install.sh | bash -s -- --system --yes

# from a checkout: print every command first
scripts/install.sh --dry-run
```

Flags: `--yes`, `--dry-run`, `--system`, `--no-deps`, `--ref <tag|branch>`.
It follows the repository's default branch: re-run the same command to update
an installed effect, and `--ref` pins a tag or branch. Piping a script into a
shell is a trust decision: read [scripts/install.sh](scripts/install.sh)
before running it.

### Manually

1. Download `kube-effect-<version>.tar.gz` from the latest release.
2. Install it from *System Settings → Desktop Effects → Install from file*, or
   run `kpackagetool6 --type KWin/Effect --install kube-effect-<version>.tar.gz`.
3. Enable **Kube Effect** and disable the built-in **Cube**, then press
   **Meta+C**.

## Activate

Open *System Settings → Desktop Effects*, enable **Kube Effect**, disable the
built-in **Cube**, and press **Meta+C**. The built-in Cube also registers
Meta+C; if both are on, KWin gives the key to one of them.

Rebind the shortcut under *System Settings → Keyboard Shortcuts → KWin →
Toggle Kube Effect*.

## Keys

| Key | Action |
|---|---|
| Meta+C | open / close (rebindable) |
| h / l | turn left / right |
| j / k | tilt down / up |
| Left / Right or a / d | previous / next desktop |
| Up / Down or w / s | zoom in / out (held) |
| Enter / Space | switch to the centred desktop |
| Esc | close |

A tap applies one immediate step: 5° for h/l/j/k and one zoom step for
Up/Down (or w/s), with no animation. Keep the key held and it continues at 8 steps per
second (40°/s). The keys combine: turn, tilt and zoom at once; opposite keys
cancel. Left/Right stop at the edges of a limited shape instead of wrapping to
the next face. The cube opens only on the screen where you activated it, and a
click elsewhere closes it.

## Options

*System Settings → Desktop Effects → Kube Effect*: 6 tabs, 113 settings, 6
languages.

| Tab | What you set |
|---|---|
| General | Shape, geometry, screen, quality, mouse inversion, shortcut |
| Background | Colour, gradient, image or 360° video; mapping, fit, rotation |
| Appearance | Face opacity, semi-transparency while rotating, caps, floor and reflection |
| Windows | 3D window layers (surface-following or flat) |
| Interior | Source (aquarium, snow globe, model, image, torus), placement |
| Advanced | Dim, diagnostics, dependencies, animated-models env command |

Factory: polygon shape, the included studio HDRI on the hull, the Atlantis
aquarium with the bundled .glb models, mirror floor, caps on,
3D window layers off, faces opaque at rest and semi-transparent (0.3) while
turning (RotationTransparency on).

## Features

- **Aquarium (Atlantis)**: *Interior → Source → Atlantis*. Boids school of 1-40
  animated .glb fish (9 species), water surface with a GPU swell on by default,
  seabed, bubbles, wander, panic jumps under fast spin. Needs 3+ desktops.
- **Snow globe (Christmas)**: seeded trees, gifts, snowman, Santa, chase
  lights, falling snow. Needs 3+ desktops.
- **Your own model**: *Interior → Source → Model*, a .glb/.gltf/.obj file.
  Only .glb animates (pick a clip index). User files need
  `QML_XHR_ALLOW_FILE_READ=1`; the KCM shows the command under *Advanced*.
- **Your own presets**: a JSON file with the eight overlay keys (shape, gap,
  zoom, both caps, background, interior, floor) in
  `~/.local/share/kwin/effects/kube-effect/presets/`. Name it in *General →
  Preset*: it wins over the factory presets and your manual values, and a
  missing or broken file logs one warning and falls back. Reading it needs
  `QML_XHR_ALLOW_FILE_READ=1` (as user models do); `scripts/kube-preset.sh`
  saves, loads and deletes these files.
- **2D image interior**: Billboard faces the camera; Rigid stays in the frame.
- **Caps**: each side has its own background (colour, gradient or its own
  image), fit and opacity under *Appearance*. The globe paints those caps as
  they are. The *Background* choice is optional continuity with the hull,
  never the default.
- **Floor mirror**: opacity 0 is a pure mirror, 100 a solid mat; IOR sets
  reflection strength; pick which parts reflect (3D window layers reflect
  only with window layers on).
- **Window layers** (*Windows* tab): each window floats in front of its face
  and bends with it by default (a curved patch on the sphere, the cylinder
  arc, or two halves over the star fold); it stays flat on the tangent plane
  with the deform switch off. Gap, opacity, plate and LOD are tunable.

## Quality

The bundled .glb models ship with the effect and load without an extra file.
`LowQuality` (in *General*) is off by default and swaps them for sprite fish
and simple snow-globe props when you turn it on. If Qt cannot read a .glb,
usually because assimp is missing, the effect falls back to that sprite or
simple variant by itself for the affected scenes; the journal line starts with
`kube-effect:` and names assimp.

## Troubleshooting

- **Sprites instead of models**: Qt could not read the .glb, usually because
  assimp is missing. Install assimp and log back in.
- **Hull shows a colour instead of the HDRI**: install the EXR image plugin.
- **Meta+C opens nothing**: disable the built-in Cube, or rebind the shortcut.
- **A QML change does not appear**: KWin caches effect QML per compositor
  process; restart KWin or the nested session.
- **Your model holds its rest pose**: set `QML_XHR_ALLOW_FILE_READ=1` and log
  back in (the KCM shows the exact command under *Advanced*).

## Credits and licence

The code, configuration, documentation, screenshots and the procedural
textures are GPL-3.0-or-later (Cesar Gerardo Guzman Lopez): you may use,
study, share and modify them, and derivative works stay free software. The
QML files that start from KDE's QML effect example keep Vlad Zahorodnii's
copyright and ship under the same licence, since their original CC0 grant
allowed relicensing. Bundled third-party assets keep their own licences
(CC0-1.0 or CC BY 4.0) and appear in
[docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md).

---

[Leer en español](README.es.md)
