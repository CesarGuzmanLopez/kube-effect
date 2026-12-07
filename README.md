# Kube Effect

Kube Effect is a desktop-cube effect for KWin 6 on Plasma 6: your virtual
desktops wrap around a cube that you spin with a shortcut, a clone of the
classic KDE cube. It is written in pure QML with QtQuick3D — nothing to
compile, no native module — and it runs on Wayland only.

## Screenshots

![The polygon cube: four desktops, the aquarium inside and 3D window boxes on the faces](docs/screenshots/01-polygon-cube.jpg)

![The cylinder shape with the same content](docs/screenshots/02-cylinder.jpg)

![A custom top cap: arrow content in a custom colour](docs/screenshots/03-top-cap.jpg)

![Three desktops: a triangular prism with the same aquarium](docs/screenshots/05-triangle-three-desktops.jpg)

![A solid with no interior at all: both caps on, the floor mat visible](docs/screenshots/06-solid-without-aquarium.jpg)

![The two-sided flat sheet used with 1–2 desktops, with its floor mirror](docs/screenshots/04-flat-sheet.jpg)

## Install

1. Download `kube-effect-store.tar.gz` from the latest release.
2. Install it from *System Settings → Desktop Effects → Install from file*, or:

   ```sh
   kpackagetool6 --type KWin/Effect --install kube-effect-store.tar.gz
   ```

3. Enable "Kube Effect" in the Desktop Effects list. Turn the built-in "Cube"
   effect off — it registers the same Meta+C shortcut. Then press **Meta+C**.

**Animated models (one-time setup).** The in-effect glTF player reads `.glb`
files through `XMLHttpRequest`, which Qt blocks for `file://` unless
`QML_XHR_ALLOW_FILE_READ=1` is in the session environment. Create
`~/.config/environment.d/kube-effect.conf` with that variable and log in
again; without it, animated models load but stay in their rest pose.

## Requirements

KWin / Plasma 6.0+ on Wayland (6.6+ recommended). The packages to install
vary by distribution:

| Distribution | Required | Optional |
|---|---|---|
| Arch | `qt6-quick3d` (plus the base `qt6-declarative`) | `qt6-multimedia` |
| Fedora | `qt6-qtquick3d` (+ `qt6-qtdeclarative`) | `qt6-qtmultimedia` |
| Debian / Ubuntu | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes` (+ `qml6-module-qtquick`) | `qml6-module-qtmultimedia` |
| openSUSE | `qt6-quick3d` (+ the Qt6 QML/imports package for Qt Quick) | `qt6-multimedia-imports` |

A missing optional or extra module only disables the feature that needs it.
The effect is KWin-only (Wayland) and needs any GPU QtQuick3D supports (Mesa
on Intel/AMD, the proprietary NVIDIA driver on Wayland).

## Configuration

Every setting lives in the KCM: *System Settings → Desktop Effects → Kube
Effect*. Below is the complete reference, one table per tab.

### Shape

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Shape (`Shape`) | Polygon | Polygon, Cylinder | Polygon draws flat N-gon faces (the classic cube); Cylinder curves the same faces into a smooth drum. |
| Face displacement (`CubeFaceDisplacement`) | 10 | -500 – 500 | Gap between the faces in pixels; negative makes them overlap. |
| Camera distance (`DistanceFactor`) | 1.75 | 0.5 – 5.0 | Zoom of the camera: higher is further away, lower is closer. |

### Background

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Background mode (`Background`) | Image | Color, Image, Gradient, Video | What fills the cube background: a solid colour, an image, a gradient or a video. |
| Background color (`BackgroundColor`) | #1b3fd8 | — | Solid colour used when the mode is Color. |
| Background image (`SkyBox`) | — | local file | Background image. A 2:1 image is treated as a 360° panorama; a normal photo is drawn flat. Empty uses the bundled panorama. |
| Gradient type (`BackgroundGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Direction of the gradient. |
| Second color (`BackgroundColor2`) | #ff8a00 | — | Second colour of the gradient. |
| Gradient position (`BackgroundGradientStop`) | 50 | 0 – 100 | Where the gradient sits, as a percentage. |
| Background orientation (`BackgroundGradientRotation`) | Fixed | Fixed, Follow cube, Follow cube (inverse) | Whether the gradient stays fixed or moves with the cube. |
| Background video (`BackgroundVideo`) | — | local file | Background video (MP4/WebM); a 2:1 file is treated as 360°. |
| Mapping (`BackgroundImageLayout`) | Equirect (360) | Equirect (360), Flat | How the image or video is mapped: wrapped around the scene, or a flat layer. |
| Fit for flat content (`BackgroundImageFit`) | Cover | Cover, Contain, Stretch | How flat content fills the screen. |
| Rotate with the center (`BackgroundImageRotate`) | on | on / off | Rotate the 360° image or video with the cube (360 only). |

### Appearance

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Opacity at rest (`FaceOpacity`) | 0.75 | 0.1 – 1 | Opacity of the desktop faces at rest. |
| Opacity while rotating (`FaceRotationOpacity`) | 0.5 | 0.1 – 1 | Opacity of the faces while the cube is spinning. |
| Fade (`FaceFadeMs`) | 120 | 0 – 1000 | How long the faces take to fade to the rotating opacity, in milliseconds. |
| Top cap (`CapTop`) | off | on / off | Show the top cap, which closes the solid on top. |
| Bottom cap (`CapBottom`) | off | on / off | Show the bottom cap. |
| Top cap content (`CapTopContent`) | Arrow | Color, Gradient, Image, Arrow | What the top cap shows: colour, gradient, image, or the orientation arrow. |
| Top cap color (`CapTopColor`) | #1b3fd8 | — | Colour of the top cap. |
| Gradient type (`CapTopGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Direction of the top cap gradient. |
| Second color (`CapTopColor2`) | #0a1a5e | — | Second colour of the top cap gradient. |
| Stop position (`CapTopGradientStop`) | 50 | 0 – 100 | Where the top cap gradient sits, as a percentage. |
| Top cap image (`CapTopImage`) | — | local file | Image on the top cap. |
| Image fit (`CapTopImageFit`) | Cover | Cover, Contain, Stretch | How the top cap image fits. |
| Cap opacity (`CapTopOpacity`) | 80 | 0 – 100 | Opacity of the top cap, as a percentage. |
| Bottom cap content (`CapBottomContent`) | Arrow | Color, Gradient, Image, Arrow | What the bottom cap shows. |
| Bottom cap color (`CapBottomColor`) | #1b3fd8 | — | Colour of the bottom cap. |
| Gradient type (`CapBottomGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Direction of the bottom cap gradient. |
| Second color (`CapBottomColor2`) | #0a1a5e | — | Second colour of the bottom cap gradient. |
| Stop position (`CapBottomGradientStop`) | 50 | 0 – 100 | Where the bottom cap gradient sits, as a percentage. |
| Bottom cap image (`CapBottomImage`) | — | local file | Image on the bottom cap. |
| Image fit (`CapBottomImageFit`) | Cover | Cover, Contain, Stretch | How the bottom cap image fits. |
| Cap opacity (`CapBottomOpacity`) | 80 | 0 – 100 | Opacity of the bottom cap, as a percentage. |

### Windows

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Give each window its own 3D layer (`WindowLayering`) | on | on / off | Floats every window as a flat layer in front of its face. Off gives the classic cube look. |
| Layer step (`WindowLayerGap`) | 30 | 0 – 600 | Depth separation between consecutive window layers, in pixels. |
| Layer opacity while rotating (`WindowLayerRotationOpacity`) | 0.5 | 0 – 1 | Opacity of the window layers while the cube rotates. |
| Gap veil opacity (`WindowLayerPlateOpacity`) | 0 | 0 – 1 | Dark veil behind the faces that hides the gaps between windows; 0 turns it off. |
| Shadow band (`WindowLayerShadow`) | 0 | 0 – 120 | Crops the window's built-in shadow, in pixels, so each layer starts at the visible window. |
| Faces with layers (`WindowLayerLodFaces`) | 1 | 0 – 8 | How many ring steps around the current desktop's face get window layers (0 = all; N=1 pays the current, left and right faces, up to 2N+1). |

### Interior

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Source (`InteriorSource`) | Aquarium (Atlantis) | Off, 3D model, 2D image, Built-in shape, Aquarium (Atlantis), Christmas snow globe | The single object inside the cube. |
| Model source (`ModelExample`) | Fox (.glb, animated) | Custom file (None), Melatonin (.glb), Clownfish (.glb), Fox (.glb, animated) | A bundled example model, or your own file. |
| 3D model (`ModelFile`) | — | local file | Path to your own `.glb` / `.gltf` / `.obj` model. |
| Animation clip (`ModelClip`) | 0 | 0 – 99 | Clip to play from the model's animation (0 = first). |
| 2D image (`InteriorImage`) | — | local file | Path to a 2D image (PNG, JPG or WEBP). |
| Built-in shape (`InteriorObject`) | Off | Off, Torus | The built-in shape (Torus), or none. |
| Shape color (`InteriorColor`) | #7FD4FF | — | Colour of the built-in shape. |
| Enable fish (`AtlantisFishOn`) | on | on / off | Show the fish school. |
| Number of fish (`AtlantisFishCount`) | 6 | 1 – 40 | How many fish swim in the aquarium. |
| Swim speed (`AtlantisFishSpeed`) | 1.0 | 0.0 – 5.0 | How fast the fish swim. |
| Fish size (`AtlantisFishSize`) | 9 | 4 – 60 | Fish size as a percentage of the interior height. |
| Placement seed (`AtlantisSeed`) | 0 | 0 – 999999 | Shuffles the school, wandering and bubbles; change it to re-roll. |
| Random breaching jumps (`AtlantisBreachOn`) | on | on / off | Let fish randomly jump out of the water. |
| Breach rate (`AtlantisBreachRate`) | 70 | 0 – 100 | How often fish breach: 0 = never, 100 = often. |
| Enable water (`AtlantisWaterOn`) | on | on / off | Show the water surface. |
| Water level (`AtlantisWaterLevel`) | 80 | 0 – 100 | How high the water sits, as a percentage. |
| Water opacity (`AtlantisWaterOpacity`) | 45 | 0 – 100 | How see-through the water is, as a percentage. |
| Wave height (`AtlantisWaveAmplitude`) | 0 | 0 – 30 | Height of the water waves, as a percentage. |
| Wave speed (`AtlantisWaveSpeed`) | 0.65 | 0.0 – 2.0 | How fast the waves move (0 freezes them). |
| Water mesh quality (`AtlantisWaterQuality`) | 1 | 0 – 2 | Water surface detail: 0 coarse, 1 automatic, 2 fine. |
| Seabed (`AtlantisSeabedOn`) | on | on / off | Show the sandy seabed with plants and corals. |
| Bubbles (`AtlantisBubblesOn`) | on | on / off | Show the rising bubbles. |
| Object scale (`ModelScale`) | 0.8 | 0.05 – 50 | Size multiplier of the object (model, image or shape); 1 = auto-fit. |
| Self rotation (`InteriorSpin`) | off | on / off | Slowly spin the object on its own (one turn every 12 s). |
| Frame (`InteriorFrame`) | Solid (rotates with the cube) | Solid (rotates with the cube), View (fixed to the viewer), Fixed (completely still) | How the object moves relative to the cube. |
| Horizontal anchor (`InteriorAnchorX`) | Center | Center, Left, Right | Horizontal anchor of the object. |
| Vertical anchor (`InteriorAnchorY`) | Center | Center, Floor (bottom face), Ceiling (top face) | Vertical anchor of the object. |
| Offset X (`InteriorOffsetX`) | 0 | -500 – 500 | Horizontal offset from the anchor. |
| Offset X units (`InteriorOffsetXUnits`) | Percent | Percent, Pixels | Unit of the horizontal offset. |
| Offset Y (`InteriorOffsetY`) | 0 | -500 – 500 | Vertical offset from the anchor. |
| Offset Y units (`InteriorOffsetYUnits`) | Percent | Percent, Pixels | Unit of the vertical offset. |
| Object side (`InteriorSide`) | Auto | Auto, Behind, Front | Which side of the object faces you. |
| Orient 2D image (`InteriorImageFacing`) | Billboard (always facing front) | Billboard (always facing front), Rigid (fixed plane) | Whether the 2D image always faces you or stays fixed. |
| Azimuth (`InteriorLightYaw`) | 20 | -180 – 180 | Horizontal direction of the light that shines on shapes and models. |
| Christmas trees (`ChristmasTrees`) | 4 | 0 – 12 | Trees in the Christmas snow globe: the decorated central tree with its star plus this many snowy pines (0 = no tree at all). |
| Christmas gifts (`ChristmasGifts`) | 5 | 0 – 12 | Gifts scattered around the base of the central tree. |
| Christmas snow (`ChristmasSnow`) | 60 | 0 – 100 | Snow density, as a percentage. |
| Christmas snowman (`ChristmasSnowman`) | on | on / off | Show a snowman on the rim of the snow globe. |
| Christmas Santa (`ChristmasSanta`) | off | on / off | Show Santa Claus on the rim of the snow globe. |
| Christmas lights (`ChristmasLights`) | on | on / off | String of lights around the central tree. |
| Christmas ground (`ChristmasGround`) | on | on / off | Snow ground under the whole scene. |
| Christmas seed (`ChristmasSeed`) | 0 | 0 – 999999 | Shuffles the globe layout; change it to re-roll the arrangement. |
| Elevation (`InteriorLightPitch`) | -35 | -90 – 90 | Vertical direction of the interior light. |

### Reflection

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Floor under the cube with reflection (`Floor`) | on | on / off | Draw the floor with the cube's reflection under it. |
| Distance to the floor (`FloorDistance`) | 120 | 0 – 500 | Distance from the cube to the floor, in pixels. |
| Floor size (`FloorSize`) | 150 | 100 – 600 | Size of the floor, as a percentage of the cube. |
| Floor opacity (`FloorOpacity`) | 0 | 0 – 100 | Opacity of the floor mat (0 = pure mirror). |
| Floor color (`FloorColor`) | #101418 | — | Colour of the floor mat. |
| Reflection strength (`FloorIOR`) | 1.5 | 1 – 3 | Strength of the reflection: 1 = none, 3 = full mirror. |
| Reflect the layered windows (`FloorReflectWindows`) | on | on / off | Reflect the window layers too. |
| Reflect the interior object (`FloorReflectInterior`) | on | on / off | Reflect the interior object too. |

### Input

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Edges, pointer (`BorderActivate`) | — | numbers 1 – 8, comma-separated | Screen edges that open the cube with the pointer (1 = top, 5 = bottom, and so on). |
| Edges, touch (`TouchBorderActivate`) | — | numbers 1 – 8, comma-separated | Screen edges that open the cube by touch. |
| Invert mouse X axis (`MouseInvertedX`) | off | on / off | Invert the mouse X axis while dragging. |
| Invert mouse Y axis (`MouseInvertedY`) | off | on / off | Invert the mouse Y axis while dragging. |

Edge numbers run clockwise from the top: 1 top, 2 top-right, 3 right,
4 bottom-right, 5 bottom, 6 bottom-left, 7 left, 8 top-left. The shortcut is
configured separately in *System Settings → Keyboard Shortcuts → KWin →
Toggle Kube Effect* (Meta+C by default).

### Advanced

| Setting | Default | Range / choices | What it does |
|---|---|---|---|
| Dim the background while rotating (`DimWhileRotating`) | off | on / off | Darken the background while the cube spins so the windows stand out. |
| Dimming intensity (`DimWhileRotatingAmount`) | 40 | 0 – 100 | How dark the dimming gets, as a percentage. |
| Show the cube only on the screen with the pointer (`CursorScreenOnly`) | on | on / off | Open the cube only on the output under the pointer; the other screens keep their desktop. |
| Show the internal state on screen (`DebugOverlay`) | off | on / off | Show diagnostic information on screen for troubleshooting. |

## Credits & licence

- Author: Cesar Gerardo Guzman Lopez.
- Licence: GPL-2.0-or-later.
- Bundled assets: the Vinish.dev clownfish and seahorse (CC BY 4.0), the Vuena
  and tevy fish packs (CC0), the Khronos fox sample (CC BY 4.0) and the Poly
  Haven textures (CC0).

If you like it, leave a star on the repository. Development: see `AGENTS.md`.
