# Kube Effect

Virtual desktop cube for KWin, a clone of the classic KDE cube. Pure QML with
QtQuick3D: nothing to compile, everything in runtime. Wayland only.

## Features

- Draws the virtual desktops on a cube: N-gon polygon or isometric cylinder;
  with 1-2 desktops it uses a flat sheet or the three-position drum.
- Configurable hull: color, gradient (linear/radial, fixed or rotating with
  the center), 360° equirectangular image (SkyBox) or background video.
  Ships with an included 360 panorama as the default background (Image mode
  with an empty SkyBox); pick your own in the KCM.
- Top and bottom caps with an orientation marker (arrow + quadrant).
- Optional 3D window layers: each window floats in front of its face by its
  stacking order, with an exact hole in the grab, thickness (slab with a lit
  edge) and a per-face cost budget (LOD).
- Decorative interior object: a single object — your 3D model (local
  .glb/.gltf/.obj), a 2D image (PNG with alpha) or factory procedural
  shapes — with anchors, signed offsets (percentage or pixels),
  Solid/View/Quiet frame, its own rotation and an orientable light.
- Animated .glb clips played in-effect: skeletal glTF animation parsed and
  sampled at runtime in pure QML/JS — no external conversion. Pick the clip
  index in the Interior tab (one-time setup below).
- Included 3D examples, selectable in the KCM (Interior tab): melatonin,
  clownfish and fox, one binary .glb each (~1.4 MB total) — see what loads
  without hunting for a file. The fox is the installation default:
  textured and animated (3 clips), normalized by the auto-fit. The
  "Model source" combo is the single picker: an example hides the custom
  file field (its page explains the choice); "Custom file… (None)" brings
  the field back. Only .glb animates; .gltf/.obj stay supported through
  your own file and stay static.
- Mirror floor on by default: a true geometric reflection under the cube
  (a flipped copy, exact at any angle, no post passes), pure mirror out of
  the box (mat opacity 0); raise the opacity for a semi-transparent mat.
  The hull always reflects; window layers and the interior object are
  optional (Reflection tab). Windows share the already-captured textures
  (zero extra captures); the interior loads a second copy of its source while
  the floor is visible. Every default is modifiable in the KCM.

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

### Animated models (one-time setup)

Only binary .glb animates: the effect reads the file's JSON+BIN chunks at
runtime and plays the chosen clip (0-based index, Interior tab). Animation
reads local files through QML's XMLHttpRequest, which is blocked unless
`QML_XHR_ALLOW_FILE_READ=1` is set in the session environment. Enable it
once:

```sh
mkdir -p ~/.config/environment.d
printf 'QML_XHR_ALLOW_FILE_READ=1\n' > ~/.config/environment.d/kube-effect.conf
```

Then re-login (the session reads environment.d at start). Without it the
model still loads but stays static, and the journal warns once with this
instruction.

Security note: this opt-in relaxes local file reads for ALL QML code of the
session, not just this effect. Enable it only if you trust the QML your
session runs.

Limits: skeletal clips with LINEAR/STEP float32 channels; morph targets and
CUBICSPLINE samplers are not supported; .gltf/.obj and static .glb stay
static. The mirror floor runs a second copy of the model (its own read and
playback clock).

## Translations

Available in es, fr, de, ja, pt_BR, zh_CN.

## License

GPL-2.0-or-later. The included fox example model is CC-BY 4.0 (model by
PixelMannen, animation by @tomkranis and @AsoboStudio with @scurest; the
full attribution travels embedded in fox.glb). The melatonin
example is generated with RDKit (ETKDGv3 + MMFF) from the PubChem CID 896
structure. The clownfish example is the Sea Fish model by Vinish.dev
(CC BY 4.0, attribution embedded in clownfish.glb). The included 360
panorama is CC-BY 4.0 as declared by the project owner, with generic
attribution (no retrievable author listing).
