# Kube Effect

Kube Effect spins your virtual desktops around a cube for KWin 6 and Plasma 6
on Wayland. Pure QML and QtQuick3D: nothing to compile, no native module.

[Repository](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

## Gallery

Every shot uses the included studio HDRI as the hull. The desktops use the
KDE Plasma wallpaper `fondo-1.jpg`.

| | |
|---|---|
| **01 · Polygon, aquarium in high quality**<br>12 fish at size 22, no window layers, mirror floor, caps off<br>![Polygon with the Atlantis aquarium](docs/screenshots/01-polygon-aquarium-hd.jpg) | **02 · Polygon, dense school**<br>16 fish at size 26, water at 72%, no window layers<br>![Polygon without window layers](docs/screenshots/02-polygon-aquarium-hd-nolayers.jpg) |
| **03 · Cylinder shell**<br>Atlantis high quality, 12 fish at size 22, no window layers<br>![Cylinder with the Atlantis aquarium](docs/screenshots/03-cylinder-aquarium-hd.jpg) | **04 · LowQuality**<br>12 sprite fish at size 22, no .glb loaded<br>![Polygon in low quality](docs/screenshots/04-polygon-aquarium-low.jpg) |
| **05 · Snow globe, high quality**<br>5 trees, 6 gifts, snowman, Santa, chase lights, snow at 70%<br>![Christmas snow globe](docs/screenshots/05-christmas-hd.jpg) | **06 · Snow globe, LowQuality**<br>Procedural tree and Santa, blink lights<br>![Snow globe in low quality](docs/screenshots/06-christmas-low.jpg) |
| **07 · Snow globe with caps**<br>Blue and gold top-cap gradient at 80%, window layers<br>![Snow globe with a top cap](docs/screenshots/07-christmas-hd-caps.jpg) | **08 · No interior, both caps**<br>Top and bottom cap gradients, floor mat at 30%<br>![Solid with caps and floor mat](docs/screenshots/08-solid-caps.jpg) |
| **09 · Torus preset**<br>Cyan torus, window layers<br>![Torus interior](docs/screenshots/09-torus.jpg) | **10 · Bundled fox**<br>Spinning<br>![Fox model](docs/screenshots/10-fox-model.jpg) |
| **11 · Bundled clownfish**<br>Spinning<br>![Clownfish model](docs/screenshots/11-clownfish-model.jpg) | **12 · Bundled melatonin**<br>Spinning<br>![Melatonin model](docs/screenshots/12-melatonin-model.jpg) |
| **13 · 2D image**<br>The included studio JPG, billboard<br>![2D image interior](docs/screenshots/13-image-2d.jpg) | **14 · Cap image**<br>Top cap with the studio image, bottom cap colour, floor mat at 30%<br>![Top cap image](docs/screenshots/14-caps-image.jpg) |
| **15 · No floor**<br>Atlantis high quality, floor reflection off<br>![Aquarium without the floor](docs/screenshots/15-no-floor.jpg) | **16 · No water**<br>Atlantis high quality without water or bubbles, 16 fish at size 26<br>![Aquarium without the water layer](docs/screenshots/16-no-water.jpg) |
| **17 · 3 desktops**<br>Triangular prism, Atlantis high quality<br>![Triangular prism with the aquarium](docs/screenshots/17-triangle-aquarium-hd.jpg) | **18 · 3 desktops, snow globe**<br>High quality<br>![Triangular prism with the snow globe](docs/screenshots/18-triangle-christmas-hd.jpg) |
| **19 · 2 desktops**<br>Flat sheet; the Atlantis source needs 3+ desktops, so it stays hidden<br>![Flat sheet](docs/screenshots/19-sheet-aquarium.jpg) | **20 · Flat sheet with caps**<br>Both caps and the floor mat<br>![Flat sheet with caps](docs/screenshots/20-sheet-caps.jpg) |

## Install

1. Download `kube-effect-<version>.tar.gz` from the latest release.
2. Install it from *System Settings → Desktop Effects → Install from file*, or
   run `kpackagetool6 --type KWin/Effect --install kube-effect-<version>.tar.gz`.
3. Enable **Kube Effect**, disable the built-in **Cube**, then press
   **Meta+C**.

The built-in Cube also registers Meta+C. If you leave it on, KWin gives the
key to one of the two. The KCM shows the same warning under *Advanced*.

## Quick start

- Create 3 or more virtual desktops to see the aquarium and the snow globe.
- With 1 or 2 desktops the solid flattens into a sheet and both scenes stay
  hidden by design.
- Change the shortcut in *System Settings → Keyboard Shortcuts → KWin →
  Toggle Kube Effect*.

## Options

Open *System Settings → Desktop Effects → Kube Effect*. The KCM has 6 tabs
and 102 settings, translated into 6 languages.

| Tab | What you set |
|---|---|
| General | Shape, geometry, quality, activation edges and corners, keyboard shortcut |
| Background | Colour, gradient, image or 360° video; mapping, fit, rotation |
| Appearance | Face opacity, caps, floor and reflection |
| Windows | Flat 3D window layers |
| Interior | Source, aquarium, snow globe, model, image, torus |
| Advanced | Dim, screen, diagnostics, dependencies, animated-models env command, About |

Factory defaults:

- Shape: Polygon. Background: Image with the included studio HDRI EXR as the
  hull.
- Interior: the Atlantis aquarium with LowQuality on, so it needs nothing
  installed: 7 sprite fish at size 9, water, seabed and bubbles on.
- 3D window layers off. Faces fully opaque at rest (`FaceOpacity` 1) and
  heavily transparent while the cube turns (`FaceRotationOpacity` 0.3; the
  window pile follows with `WindowLayerRotationOpacity` 0.3). Mirror floor on
  at opacity 0 and IOR 1.5. Caps on. Mouse inverted on both axes. The interior
  does not spin.
- LowQuality off loads the bundled `.glb` fish and needs assimp.
  `ModelExample` stays at Fox; the active source is Atlantis.

## Tutorials

### Aquarium

1. Set *Interior → Source* to Atlantis.
2. Tune fish count (1-40), size, speed, water level and opacity, seabed,
   bubbles, breach and seed.
3. High quality loads the .glb models and needs assimp. LowQuality swaps them
   for a sprite.

### Snow globe

1. Set *Interior → Source* to Christmas.
2. Toggle trees, gifts, snowman, Santa, the light pattern
   (steady/blink/chase/twinkle), snow amount and ground.
3. High quality uses the bundled props; LowQuality draws a procedural tree and
   Santa.

### Your own model

1. Set *Interior → Source* to Model and pick a .glb, .gltf or .obj file.
2. Choose a clip index for an animated .glb. .gltf and .obj stay static.
3. Your file needs `QML_XHR_ALLOW_FILE_READ=1` (the KCM shows the command).
   The bundled models carry their clips and skip this.

### 2D image

1. Set *Interior → Source* to Image and pick a local image.
2. Billboard keeps the plane facing the camera; Rigid fixes it in the frame.

### Caps

1. Open *Appearance → Top cap* or *Bottom cap*.
2. Each side has its own on/off, content (colour, gradient, image), colour,
   gradient type, image fit and opacity.

### Floor mirror

1. Open *Appearance → Floor*.
2. Opacity 0 gives a pure mirror; 100 gives a solid mat. IOR 1-3 sets the
   reflection strength. Toggle which parts reflect.

### Window layers

1. Open the *Windows* tab.
2. Each window floats as a flat quad in front of its face. Adjust gap,
   opacity, shadow, plate and LOD.

### Solid shapes

1. Open *General → Shape*.
2. Pick polygon or cylinder. With 1-2 desktops you get the flat sheet.

### Background

1. Open the *Background* tab and pick colour, gradient, image or 360° video.
2. Equirect mapping wraps the image as a panorama; Flat paints a plain layer.
   Adjust fit and rotation.

### Activation

1. Open *General → Activation* and set the screen edges and corners.
2. The shortcut is Meta+C by default. Disable the built-in Cube so the key
   reaches Kube Effect.

### Multi-screen

1. *Advanced* draws the cube only on the screen where you activated it.
2. The other screens show nothing, and a click there closes the cube.

## Requirements

KWin / Plasma 6.0 or newer on Wayland (6.6 or newer recommended), the
QtQuick3D module of Qt 6 and **assimp**. `qt6-quick3d` lists assimp as an
optional dependency, and without it Qt rejects every .glb with
`Unsupported`, so the interior stays empty. The included 360 background is
an EXR and needs Qt's EXR image plugin.

| Distro | Required | Optional | EXR plugin |
|---|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (`qt6-declarative`), `assimp` | `qt6-multimedia` | `qt6-imageformats` |
| Fedora 41+ | `qt6-qtquick3d`, `assimp` | `qt6-qtmultimedia` | `qt6-qtimageformats` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes`, `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| KDE Neon | `qml6-module-qtquick3d` (`qml6-module-qtquick`), `libassimp5` | `qml6-module-qtmultimedia` | `qt6-image-formats-plugins` |
| openSUSE | `qt6-quick3d`, `libassimp5` | `qt6-multimedia-imports` | `qt6-imageformats` |

Use your package manager, or:

```sh
sudo pacman -S qt6-quick3d qt6-declarative assimp qt6-imageformats qt6-multimedia   # Arch
sudo dnf install qt6-qtquick3d assimp qt6-qtimageformats qt6-qtmultimedia          # Fedora
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     libassimp5 qt6-image-formats-plugins qml6-module-qtmultimedia   # Neon / Debian / Ubuntu
sudo zypper install qt6-quick3d libassimp5 qt6-imageformats qt6-multimedia-imports  # openSUSE
```

A missing module costs one feature. No `qt6-multimedia`: no 360° video
background. No Quick3D helpers: no caps and no torus preset. No assetutils:
no bundled fish or models. No `qtquick-shapes`: the radial gradient falls
back to a linear one. The cube, window layers, aquarium, snow globe and
mirror keep working. Any GPU QtQuick3D supports will do.

## Troubleshooting

- **Interior stays empty**: install assimp.
- **Hull shows a colour instead of the HDRI**: install the EXR image plugin.
- **Meta+C opens nothing**: disable the built-in Cube, or rebind the shortcut.
- **A QML change does not appear**: KWin caches effect QML per compositor
  process. Restart KWin or the nested session.
- **Your model holds its rest pose**: set `QML_XHR_ALLOW_FILE_READ=1` and log
  back in. The KCM shows the exact command under *Advanced*.

## Credits and licence

The code is CC0-1.0, a public-domain dedication by Cesar Gerardo Guzman
Lopez. Use it, change it, ship it, with or without attribution. Eight QML
files start from KDE's QML effect example and keep Vlad Zahorodnii's
copyright under the same grant.

Bundled assets keep their own licences, all of them redistributable, and
appear in [docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md). The Poly Haven studio
HDRI, snow and sand textures are CC0. Vinish fish are CC BY 4.0. The Vuena
and tevy packs are CC0. The Khronos fox sample is CC BY 4.0. The snowflake
sprite and the water caustics are original work, CC0. The desktop wallpaper in
the screenshots is the KDE Plasma wallpaper `fondo-1.jpg`.
