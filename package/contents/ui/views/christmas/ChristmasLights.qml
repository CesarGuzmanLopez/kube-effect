/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Christmas lights: garlands hung ALONG THE RIM of the solid (between adjacent
// polygon corners, never across the middle where the tree stands) plus the
// string wound around the central tree. Bulbs blink with the pattern of
// lights.js, driven by the aquarium clock; only two shared materials exist PER
// COLOUR (lit and dim), so 64 bulbs cost twelve materials.
//
// The bulbs are procedural on purpose: no third-party string-light model can
// switch its emission on its own (emission is a material, not mesh
// animation), and every free string-light GLB found packs 1-3 MB of cable
// geometry that a few cylinders draw for free.

// qmllint: solid is Cube at runtime (declared Node).
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/christmas/lights.js" as Lights
import "../../domain/christmas/garlandPlan.js" as Garland
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: garland

  required property Node solid
  property bool active: false
  property int mode: Lights.MODE_DEFAULT
  // Mirror copy fade: the reflected string glows faintly instead of lighting
  // the whole reflection like the real one.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, garland.mirrorStrength))

  readonly property int helixBulbs: 40
  readonly property int garlandBulbs: 24
  readonly property int cableSegments: 12
  readonly property int bulbCount: garland.helixBulbs + garland.garlandBulbs
  // Globe: the string hangs in the equatorial band (globeGeometry.js owns its
  // floor and radius); every other shape uses the interior wall.
  readonly property bool sphere: garland.solid.globeActive === true
  readonly property real inradius: garland.solid.wallRadius
  readonly property real halfY: garland.solid.wallHalfHeight
  readonly property real floorY: garland.sphere ? GlobeGeo.globeBandY(garland.solid.globeRadius) : -garland.halfY
  readonly property real floorRadius: garland.sphere ? GlobeGeo.globeBandRadius(garland.solid.globeRadius) : garland.solid.wallRadius
  // Tree height budget: matches christmasPlan.js (68 % of the interior).
  readonly property real treeHeight: 2 * garland.halfY * 0.68
  readonly property real poleHeight: garland.halfY * 0.62
  readonly property real sag: garland.halfY * 0.12
  // Corners of the solid rim: the tank floor footprint's 2N outline on BOTH
  // star layouts (the SAME polygon the sand/snow ground draws: the point
  // star's lid, the folded star's gear), a polygon's vertices, or a fine ring
  // around the drum and the ball (neither has corners, and a coarse chord
  // would cross the tree).
  readonly property var rimCorners: Garland.rimCorners(garland.solid.cylinderActive === true || garland.sphere, garland.floorRadius, garland.rimInset, garland.solid.geometryCount, garland.solid.wallRadius, garland.solid.faceAzimuth(0), garland.solid.tankShape.star)
  // Two garlands on a 3+ desktop polygon (opposite rims), one on a drum.
  readonly property int rowCount: garland.rimCorners.length >= 4 ? 2 : garland.rimCorners.length >= 2 ? 1 : 0
  // Pulled in from the wall so the poles stand inside the solid.
  readonly property real rimInset: 0.90
  readonly property int bulbsPerRow: Math.max(1, Math.round(garland.garlandBulbs / Math.max(1, garland.rowCount)))
  readonly property int cablesPerRow: Math.max(1, Math.round(garland.cableSegments / Math.max(1, garland.rowCount)))

  property real phase: 0
  // One entry per bulb, 0/1; the delegates read their own slot.
  property var lit: []
  // Reused scratch: rebuilt every tick. The array (and the 64 material
  // bindings that read it) changes only when a bulb actually flips.
  property var litScratch: []

  function refresh() {
    const out = garland.litScratch;
    let changed = out.length !== garland.bulbCount;
    if (changed) {
      out.length = garland.bulbCount;
    }
    for (let i = 0; i < garland.bulbCount; ++i) {
      const value = Lights.bulbLit(i, garland.bulbCount, garland.phase, garland.mode) ? 1 : 0;
      if (out[i] !== value) {
        out[i] = value;
        changed = true;
      }
    }
    if (changed) {
      garland.lit = out.slice();
    }
  }

  onActiveChanged: garland.refresh()
  onModeChanged: garland.refresh()
  Component.onCompleted: garland.refresh()

  // Clock tick: advance the pattern so switching modes in the KCM shows up.
  function tick(dt) {
    garland.phase += Math.max(0, Number.isFinite(dt) ? dt : 0);
    garland.refresh();
  }

  function bulbOn(index) {
    return garland.lit.length > index && garland.lit[index] === 1;
  }

  function bulbPalette(index) {
    return Lights.bulbPalette(index);
  }

  // Helix bulb around the central tree (scene coordinates). The radius
  // follows the CONE: widest at the base and narrowing to the tip, so the
  // string hugs the tree instead of floating in a cylinder of air.
  function helixPos(index) {
    const p = Garland.helixPos(index, garland.helixBulbs, garland.treeHeight, garland.floorY);
    return Qt.vector3d(p.x, p.y, p.z);
  }

  // One row spans two ADJACENT corners (the wall between them): a chord to
  // the opposite corner would cut straight through the tree.
  function rowCorner(row, which) {
    const p = Garland.rowCorner(row, which, garland.rimCorners, garland.rowCount, garland.rimInset);
    return Qt.vector3d(p.x, p.y, p.z);
  }

  // Row frame: centre at the chord midpoint, local +X along the chord.
  function rowCenterX(row) {
    return Garland.rowCenterX(row, garland.rimCorners, garland.rowCount, garland.rimInset);
  }
  function rowCenterZ(row) {
    return Garland.rowCenterZ(row, garland.rimCorners, garland.rowCount, garland.rimInset);
  }
  function rowHalfSpan(row) {
    return Garland.rowHalfSpan(row, garland.rimCorners, garland.rowCount, garland.rimInset);
  }
  function rowYaw(row) {
    return Garland.rowYaw(row, garland.rimCorners, garland.rowCount, garland.rimInset);
  }
  function rowTop(row) {
    return Garland.rowTop(garland.floorY, garland.poleHeight);
  }
  function cableY(tt) {
    return Garland.cableY(tt, garland.rowTop(0), garland.sag);
  }

  // The helix: bulbs wound around the tree.
  Repeater3D {
    model: garland.active ? garland.helixBulbs : 0
    delegate: Model {
      required property int index
      source: "#Sphere"
      pickable: false
      castsShadows: false
      receivesShadows: false
      position: garland.helixPos(index)
      scale: Qt.vector3d(0.20, 0.20, 0.20)
      readonly property int paletteSlot: garland.bulbPalette(index)
      materials: garland.bulbOn(index) ? garland.litMats[paletteSlot] : garland.dimMats[paletteSlot]
    }
  }

  // Garlands on the rim: one Node per row with its poles, cable and bulbs.
  Repeater3D {
    model: garland.active ? garland.rowCount : 0
    delegate: Node {
      id: rowRoot
      required property int index
      readonly property real half: garland.rowHalfSpan(rowRoot.index)
      position: Qt.vector3d(garland.rowCenterX(rowRoot.index), 0, garland.rowCenterZ(rowRoot.index))
      eulerRotation: Qt.vector3d(0, garland.rowYaw(rowRoot.index), 0)

      // Two poles, from the floor up to the cable.
      Repeater3D {
        model: 2
        delegate: Model {
          required property int index
          source: "#Cylinder"
          pickable: false
          castsShadows: false
          receivesShadows: false
          scale: Qt.vector3d(0.02, garland.poleHeight / 100, 0.02)
          position: Qt.vector3d(index === 0 ? -rowRoot.half : rowRoot.half, garland.floorY + garland.poleHeight / 2, 0)
          materials: poleMaterial
        }
      }

      // Cable: short cylinders following the sag of the bulbs.
      Repeater3D {
        model: garland.cablesPerRow
        delegate: Model {
          required property int index
          source: "#Cylinder"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real seg: 2 * rowRoot.half / garland.cablesPerRow
          readonly property real t0: index / garland.cablesPerRow
          readonly property real t1: (index + 1) / garland.cablesPerRow
          readonly property real y0: garland.cableY(t0)
          readonly property real y1: garland.cableY(t1)
          scale: Qt.vector3d(0.012, seg / 100, 0.012)
          position: Qt.vector3d(-rowRoot.half + seg * (index + 0.5), (y0 + y1) / 2, 0)
          // +Y cylinder to the segment direction: 90 deg about Z plus its slope.
          eulerRotation: Qt.vector3d(0, 0, 90 + Math.atan2(y1 - y0, seg) * 180 / Math.PI)
          materials: poleMaterial
        }
      }

      // Bulbs hanging from the cable.
      Repeater3D {
        model: garland.bulbsPerRow
        delegate: Model {
          required property int index
          source: "#Sphere"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real tt: garland.bulbsPerRow <= 1 ? 0.5 : index / (garland.bulbsPerRow - 1)
          readonly property int slot: garland.helixBulbs + rowRoot.index * garland.bulbsPerRow + index
          position: Qt.vector3d(-rowRoot.half + 2 * rowRoot.half * tt, garland.cableY(tt) - 0.6, 0)
          scale: Qt.vector3d(0.20, 0.20, 0.20)
          readonly property int paletteSlot: garland.bulbPalette(slot)
          materials: garland.bulbOn(slot) ? garland.litMats[paletteSlot] : garland.dimMats[paletteSlot]
        }
      }
    }
  }

  // Colour palette: warm white, red, green, blue, amber and violet. One lit
  // and one dim material per colour, shared by every bulb of that slot.
  readonly property var litMats: [lit0, lit1, lit2, lit3, lit4, lit5]
  readonly property var dimMats: [dim0, dim1, dim2, dim3, dim4, dim5]

  PrincipledMaterial {
    id: dim0
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a8f96"
    // A dim glow on purpose: an unlit bulb still reads as a light on the
    // string, and the lit ones pop against it.
    emissiveFactor: Qt.vector3d(0.5 * garland.fade, 0.5 * garland.fade, 0.45 * garland.fade)
  }
  PrincipledMaterial {
    id: dim1
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a5b5b"
    emissiveFactor: Qt.vector3d(0.45 * garland.fade, 0.12 * garland.fade, 0.12 * garland.fade)
  }
  PrincipledMaterial {
    id: dim2
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5b8a63"
    emissiveFactor: Qt.vector3d(0.12 * garland.fade, 0.45 * garland.fade, 0.18 * garland.fade)
  }
  PrincipledMaterial {
    id: dim3
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5b6d8a"
    emissiveFactor: Qt.vector3d(0.12 * garland.fade, 0.2 * garland.fade, 0.5 * garland.fade)
  }
  PrincipledMaterial {
    id: dim4
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a7a52"
    emissiveFactor: Qt.vector3d(0.45 * garland.fade, 0.32 * garland.fade, 0.1 * garland.fade)
  }
  PrincipledMaterial {
    id: dim5
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#7a5b8a"
    emissiveFactor: Qt.vector3d(0.3 * garland.fade, 0.12 * garland.fade, 0.45 * garland.fade)
  }
  PrincipledMaterial {
    id: lit0
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#fff4cf"
    emissiveFactor: Qt.vector3d(2 * garland.fade, 1.8 * garland.fade, 0.9 * garland.fade)
  }
  PrincipledMaterial {
    id: lit1
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#ff5a5a"
    emissiveFactor: Qt.vector3d(2 * garland.fade, 0.35 * garland.fade, 0.35 * garland.fade)
  }
  PrincipledMaterial {
    id: lit2
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5cff8a"
    emissiveFactor: Qt.vector3d(0.4 * garland.fade, 2 * garland.fade, 0.6 * garland.fade)
  }
  PrincipledMaterial {
    id: lit3
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#6aa8ff"
    emissiveFactor: Qt.vector3d(0.4 * garland.fade, 0.8 * garland.fade, 2 * garland.fade)
  }
  PrincipledMaterial {
    id: lit4
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#ffc861"
    emissiveFactor: Qt.vector3d(2 * garland.fade, 1.5 * garland.fade, 0.4 * garland.fade)
  }
  PrincipledMaterial {
    id: lit5
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#c98cff"
    emissiveFactor: Qt.vector3d(1.3 * garland.fade, 0.6 * garland.fade, 2 * garland.fade)
  }
  PrincipledMaterial {
    id: poleMaterial
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#2a3340"
  }
}
