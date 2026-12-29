# Asset attributions

The Kube Effect code, configuration, documentation, screenshots and the
procedural textures below are released under **GPL-3.0-or-later** by Cesar
Gerardo Guzman Lopez: free software, so anyone may use, study, share and
modify them and derivative works stay free. Third-party assets keep their own
licence and are credited here; every one of them allows redistribution inside
this package.

The KCM selector models ship in `package/contents/models/`; the aquarium and
the snow globe read theirs from `package/contents/assets/aquarium/` and
`package/contents/assets/christmas/`. Those that support it carry
the author and licence in their glTF `asset.copyright` field; the tables below
are the authoritative record. Some files are re-exported for Qt's
`RuntimeLoader` (meshopt decoded, KTX2 converted to PNG, quantised rotations
rewritten as float32), so their bytes differ from the upstream download; the
model and its licence do not change.

## Atlantis aquarium: fish

| File | Author | Licence | Source |
|---|---|---|---|
| `clownfish.glb` | Vinish.dev | CC BY 4.0 | https://vinish.dev/free-3d-models/ |
| `seahorse.glb` | Vinish.dev | CC BY 4.0 | https://vinish.dev/free-3d-models/ |
| `reef-fish-vinish.glb` | Vinish.dev | CC BY 4.0 | https://vinish.dev/free-3d-models/ |
| `clownfish-vuena.glb` | Vuena, "Cute Pets & Wildlife: Ocean & Sea Life" | CC0 1.0 | Vuena asset pack (LICENSE waiver) |
| `sea-turtle-vuena.glb` | Vuena, "Cute Pets & Wildlife: Ocean & Sea Life" | CC0 1.0 | Vuena asset pack (LICENSE waiver) |
| `reef-fish.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |
| `reef-shark.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |
| `manta-ray.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |
| `sea-turtle.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |

## Atlantis aquarium: flora, rocks and corals

| File | Author | Licence | Source |
|---|---|---|---|
| `grass1.glb`, `grass2.glb`, `grass3.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |
| `rock1.glb`, `rock2.glb`, `rock3.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models |
| `brain-coral.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models/brain-coral |
| `staghorn-coral.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models/staghorn-coral |
| `table-coral.glb` | tevy / Iñaki Ruiz Salinas | CC0 1.0 | https://tevy.dev/models/table-coral |

The corals ship untextured and are tinted per species in `atlantisFlora.js`.

## Backgrounds and sprites

| File | Author | Licence | Source |
|---|---|---|---|
| `default-360.exr` | Poly Haven, "Photo Studio Loft Hall" HDRI | CC0 1.0 | https://polyhaven.com/a/photo_studio_loft_hall |
| `default-360.jpg` | same HDRI, tone-mapped by the project owner | CC0 1.0 | https://polyhaven.com/a/photo_studio_loft_hall |
| `default-360.ktx` | same HDRI, pre-baked IBL cubemap (Balsam) | CC0 1.0 | https://polyhaven.com/a/photo_studio_loft_hall |
| `snow-01.jpg` | Poly Haven, "Snow 01" | CC0 1.0 | https://polyhaven.com/a/snow_01 |
| `sand-composite.jpg` | Poly Haven, recombined by the project owner | CC0 1.0 | https://polyhaven.com |
| `fish-1.png`, `fish-2.png`, `fish-3.png` | Cesar Gerardo Guzman Lopez (sprite fallback for the low-quality fish) | GPL-3.0-or-later | n/a |
| `snow-flake.png` | Cesar Gerardo Guzman Lopez (original) | GPL-3.0-or-later | n/a |
| `water-surface.png` | Cesar Gerardo Guzman Lopez (procedural caustics) | GPL-3.0-or-later | n/a |
| `water-sparkle.png` | Cesar Gerardo Guzman Lopez (procedural caustics) | GPL-3.0-or-later | n/a |
| `bubble-1.png` | Cesar Gerardo Guzman Lopez (original) | GPL-3.0-or-later | n/a |

## Bundled models

| File | Author | Licence | Source |
|---|---|---|---|
| `fox.glb` | Khronos Group (PixelMannen, tomkranis, AsoboStudio/scurest) | CC BY 4.0 | https://github.com/KhronosGroup/glTF-Sample-Models |
| `melatonin.glb` | Cesar Gerardo Guzman Lopez, from PubChem CID 896 (public-domain structure data) | GPL-3.0-or-later | https://pubchem.ncbi.nlm.nih.gov/compound/896 |

## Christmas snow globe (`assets/christmas/`)

| File | Model | Author | Licence | Source |
|---|---|---|---|---|
| `tree-christmas-alex-safayan.glb` | Christmas Tree (decorated, central) | Alex Safayan | CC BY 4.0 | https://poly.pizza/m/fO1vTvI0QIc |
| `tree-central-quaternius.glb` | Pine Tree with Snow | Quaternius | CC0 1.0 | https://poly.pizza/m/17vQv2X5rh |
| `pines-quaternius.glb` | Pine Trees | Quaternius | CC0 1.0 | https://poly.pizza/m/oYtDty0fR6 |
| `snowman-jeremy.glb` | Snowman | jeremy | CC BY 4.0 | https://poly.pizza/m/aVl3UrWiDg1 |
| `snowman-chris-lee.glb` | Snowman | Chris Lee | CC BY 4.0 | https://poly.pizza/m/6xZOePaMSb0 |
| `santa-jtoastie.glb` | Santa Claus | J-Toastie | CC BY 4.0 | https://poly.pizza/m/WQP3xjYjPy |
| `santa-surprised.glb` | Surprised Santa | Matt Connors | CC BY 4.0 | https://poly.pizza/m/3Q7goR4wcNE |
| `gift-creativetrio-c0.glb` | Present | CreativeTrio | CC0 1.0 | https://poly.pizza/m/LVg3ynJDxa |
| `gift-parfait-uwu.glb` | Present | ParfaitUwU | CC BY 4.0 | https://poly.pizza/m/eHwOj9QQa3 |
| `gift-j-toastie.glb` | Present | J-Toastie | CC BY 4.0 | https://poly.pizza/m/uio7lWWJo3 |
| `gift-jarlan-perez.glb` | Squared Christmas Gifts | Jarlan Perez | CC BY 4.0 | https://poly.pizza/m/8eJfmMDsvso |
| `gift-minipoly.glb` | Gifts | MiniPoly | CC BY 4.0 | https://poly.pizza/m/Zp4n013BN0 |
| `gift-jeff-larson.glb` | Xmas Gift | Jeff Larson | CC BY 4.0 | https://poly.pizza/m/8b5ywSuzte0 |
| `gift-alex-safayan.glb` | Christmas Presents | Alex Safayan | CC BY 4.0 | https://poly.pizza/m/cpgfk22tPRp |

Every file is binary glTF 2.0 with no `extensionsRequired` (no
Draco/meshopt/KTX2), so the plain `RuntimeLoader` reads them.

## KDE-derived QML

Eight files (`main.qml`, `ScreenView.qml`, `DesktopView.qml`, `Cube.qml`,
`CubeFace.qml`, `CubeCameraController.qml`, `HullBackground.qml`,
`domain/common/constants/core.js`) start from the KWin QML effect example by
Vlad Zahorodnii, published under CC0-1.0 (2023-02) and later MIT. Twelve more
files split out of them keep his copyright line too: `ScreenCube.qml`, the hull
layers `HullGradient.qml`, `HullRadial.qml` and `HullVideo.qml`, and the
constants modules `helpers.js`, `background.js`, `camera.js`,
`cylinder.js`, `caps.js`, `interior.js`, `floor.js` and `sources.js`.
The CC0 grant is irrevocable and allows relicensing, so all twenty ship
under GPL-3.0-or-later with both copyright lines preserved.
