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
- **Per-screen drawing** — draw only the screen under the cursor
  (`CursorScreenOnly`), and activate by screen edge or the Meta+K shortcut.

## Requirements

- Plasma / KWin 6.0+ on Wayland, 6.6+ recommended.
- The `qt6-quick3d` module (provides the `QtQuick3D` QML module).

Optional modules degrade in place: `QtQuick3D.Helpers`,
`QtQuick3D.AssetUtils`, `QtQuick.Shapes` and `QtMultimedia` are only used
for the features they provide.

## Install

1. Download `kube-effect-store.tar.gz` from the latest release.
2. Install it from *System Settings → Window Management → Desktop Effects →
   Install from file*, or:

   ```sh
   kpackagetool6 --type KWin/Effect --install kube-effect-store.tar.gz
   ```

3. Enable "Kube Effect" in the Desktop Effects list and press Meta+K.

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
qmlformat, xmllint, the schema contract, the store-only package check, 376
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
