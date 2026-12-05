# Kube Effect

Virtual desktop cube for KWin, a clone of the classic KDE cube. Pure QML with
QtQuick3D: nothing to compile, everything in runtime. Wayland only.

## Features

- Draws the virtual desktops on a cube: N-gon polygon or isometric cylinder;
  with 1-2 desktops it uses a flat sheet or the three-position drum.
- Configurable hull: color, gradient (linear/radial, fixed or rotating with
  the center), 360° equirectangular image (SkyBox) or background video.
- Top and bottom caps with an orientation marker (arrow + quadrant).
- Optional 3D window layers: each window floats in front of its face by its
  stacking order, with an exact hole in the grab, thickness (slab with a lit
  edge) and a per-face cost budget (LOD).
- Decorative interior object: a single object — your 3D model (local
  .glb/.gltf/.obj), a 2D image (PNG with alpha) or factory procedural
  shapes — with anchors, signed offsets (percentage or pixels),
  Solid/View/Quiet frame, its own rotation and an orientable light.
- Configurable mirror floor: a semi-transparent mat under the cube with a
  true geometric reflection (a flipped copy, exact at any angle, no post
  passes). The hull always reflects; window layers and the interior object
  are optional (Reflection tab). Windows share the already-captured textures
  (zero extra captures); the interior loads a second copy of its source while
  the floor is visible.

## Requirements

- Plasma / KWin 6.0+ on Wayland with the `QtQuick3D` QML module
  (`qt6-quick3d`); without it the effect fails to load ("module QtQuick3D
  is not installed").
- Recommended KWin 6.6+ (animations limited to 60 Hz before, bug 485927);
  KWin 6.8+ on NVIDIA (bug 522424).

## Install

From the store: System Settings → Window Management → Desktop Effects →
"Get New Effects…" → **Kube Effect**.

Manual (development or testing):

```sh
kpackagetool6 --type KWin/Effect --upgrade package/
```

## Usage

- **Meta+K** toggles the effect (rebindable in System Settings → Shortcuts →
  KWin → "Toggle Kube Effect").
- Screen-edge activation (configurable; the settings number the edges 1..8).
- Settings gear at System Settings → Window Management → Desktop Effects →
  Kube Effect (tabs: Shape, Background, Appearance, Windows, Interior,
  Reflection, Input, Advanced).

Changing QML requires restarting KWin (it caches scripts, bug #514131).

## Translations

Available in es, fr, de, ja, pt_BR, zh_CN.

## License

GPL-2.0-or-later.
