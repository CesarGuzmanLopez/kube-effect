# Kube Effect

A desktop-cube effect for KWin 6 on Plasma 6: your virtual desktops wrap around
a cube that you spin with a shortcut, a clone of the classic KDE cube. It is
written in pure QML with QtQuick3D — nothing to compile, no native module —
and it runs on Wayland only.

## Screenshots

![The polygon cube: four desktops, the aquarium inside and 3D window boxes on the faces](docs/screenshots/01-polygon-cube.jpg)

![The cylinder shape with the same content](docs/screenshots/02-cylinder.jpg)

![A custom top cap: arrow content in a custom colour](docs/screenshots/03-top-cap.jpg)

![Three desktops: a triangular prism with the same aquarium](docs/screenshots/05-triangle-three-desktops.jpg)

![A solid with no interior at all: both caps on, the floor mat visible](docs/screenshots/06-solid-without-aquarium.jpg)

![The two-sided flat sheet used with 1–2 desktops, with its floor mirror](docs/screenshots/04-flat-sheet.jpg)

## Features

- **Polygon, cylinder or flat sheet** — an N-gon cube, the same faces bent into
  a cylinder, or (with 1–2 desktops) a two-sided flat sheet.
- **Independent top and bottom caps** — each side has its own content
  (orientation arrow, colour, gradient or image) plus its own colour, gradient
  and opacity.
- **3D window layers** — every window floats as a flat quad in front of its
  face, on by default.
- **Decorative interior** — one object in the middle of the cube, chosen from a
  single source: the Atlantis aquarium, a bundled example (the fox, by
  default), your own `.glb`/`.gltf`/`.obj` model, a 2D image, or the torus
  preset.
- **Atlantis aquarium** — a school of fish drawn from a pool of 9 species with
  skeletal animation, under a water sheet, above sand with static flora and
  rising bubbles. Fish breach with a diagonal re-entry, rest on the sand and
  get random speed surges, and a disturbance only appears when the cube is spun
  fast.
- **A true floor mirror** — a geometric reflection (a flipped copy), exact at
  any angle, with no post-processing passes.
- **Per-screen drawing, on by default** — with several monitors the cube opens
  only on the output under the pointer and the other outputs keep their
  desktop (`CursorScreenOnly`; turn it off to draw on every output). Activate
  by screen edge or a shortcut: Meta+C (the same key as KDE's classic cube,
  which this effect replaces) or Meta+Shift+C, a fallback that never collides
  (the built-in Cube registers Meta+C; another effect or app can keep it even
  after the Cube is disabled). Either binding can be changed in System Settings
  → Shortcuts.

## Requirements

KWin / Plasma 6.0+ on Wayland (6.6+ recommended). The packages to install
vary by distribution:

| Distribution | Required | Optional |
|---|---|---|
| Arch | `qt6-quick3d` (plus the base `qt6-declarative`) | `qt6-multimedia` |
| Fedora | `qt6-qtquick3d` (+ `qt6-qtdeclarative`) | `qt6-qtmultimedia` |
| Debian / Ubuntu | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes` (+ `qml6-module-qtquick`) | `qml6-module-qtmultimedia` |
| openSUSE | `qt6-quick3d` (+ the Qt6 QML/imports package for Qt Quick) | `qt6-multimedia-imports` |

Missing optional or extra modules never break the effect — they only disable
the feature that needs them. The effect is KWin-only (Wayland), portable
across distributions, and needs any GPU QtQuick3D supports (Mesa on
Intel/AMD, the proprietary NVIDIA driver on Wayland).

## Install

1. Download `kube-effect-store.tar.gz` from the latest release.
2. Install it from *System Settings → Window Management → Desktop Effects →
   Install from file*, or:

   ```sh
   kpackagetool6 --type KWin/Effect --install kube-effect-store.tar.gz
   ```

3. Enable "Kube Effect" in the Desktop Effects list, turn off the built-in
   "Cube" effect, and press Meta+C or Meta+Shift+C (the fallback that never
   collides).

**Animated models (one-time setup).** The in-effect glTF player reads the
`.glb` through `XMLHttpRequest`, which Qt blocks for `file://` unless
`QML_XHR_ALLOW_FILE_READ=1` is in the session environment. Create
`~/.config/environment.d/kube-effect.conf` with that variable and log in
again; without it, models load but stay in their rest pose.

## Configuration

92 settings in the KCM (System Settings → Window Management → Desktop Effects →
Kube Effect), translated into 6 languages: es, fr, zh_CN, ja, de, pt_BR.

## Build & release

Nothing to compile. `scripts/verify.sh` runs the whole battery — qmllint,
qmlformat, xmllint, the schema contract, the store-only package check, 379
tests and i18n. `scripts/build-release.sh` produces
`dist/kube-effect-store.tar.gz` (with the `kube-effect/` package folder
inside), and the GitHub workflow publishes that tarball to the release
`v<Version>` on a push to `main`.

## Credits

- Author: Cesar Gerardo Guzman Lopez.
- License: GPL-2.0-or-later.
- Bundled assets: the Vinish.dev clownfish and seahorse (CC-BY 4.0), the Vuena
  and tevy fish packs (CC0), the Khronos fox sample (CC-BY 4.0) and the Poly
  Haven textures (CC0).

If you like it, leave a star on the repository.
