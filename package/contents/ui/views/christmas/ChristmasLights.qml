/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Christmas lights: the string wound around the central tree plus garlands
// hung along the rim of the solid (between adjacent corners, never across the
// middle where the tree stands). lights.js owns the pattern; the aquarium clock
// ticks it. Two shared materials per colour (lit and dim) serve 64 bulbs.

// qmllint: volume is the solid port.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/christmas/lights.js" as Lights
import "../../scene/cube"
import "../../domain/christmas/garlandPlan.js" as Garland

Node {
  id: garland

  required property VolumePort volume
  property bool active: false
  property int mode: Lights.MODE_DEFAULT
  // Mirror fade: the reflected string glows faintly.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, garland.mirrorStrength))

  readonly property int helixBulbs: 40
  readonly property int garlandBulbs: 24
  readonly property int cableSegments: 12
  readonly property int bulbCount: garland.helixBulbs + garland.garlandBulbs
  // Interior geometry, owned by ChristmasScene: the equatorial band on the
  // ball, the cap plane on every other solid (one computation for the globe).
  required property bool sphere
  required property real halfY
  required property real floorY
  // Rim radius: the tank disc on the ball (a hair inside the band radius),
  // the interior wall elsewhere.
  readonly property real floorRadius: garland.sphere ? garland.volume.tankShape.radius : garland.volume.wallRadius
  // Tree height budget: matches christmasPlan.js (68 % of the interior).
  readonly property real treeHeight: 2 * garland.halfY * 0.68
  // Widest tree half width: the central model is fitted to 90 % of its
  // height in width (ChristmasScene), so the string stays outside 45 %.
  readonly property real treeHalfWidth: garland.treeHeight * 0.45
  readonly property real poleHeight: garland.halfY * 0.62
  readonly property real sag: garland.halfY * 0.12
  // Bulb hang under the cable; the cable keeps this much above the floor.
  readonly property real bulbDrop: 0.6
  // Rim corners: the tank footprint's 2N outline on both star layouts (the
  // SAME polygon the snow ground draws), a polygon's vertices, or a fine ring
  // on the drum and the ball (no corners, and a coarse chord crosses the tree).
  readonly property var rimCorners: Garland.rimCorners(garland.volume.cylinderActive === true || garland.sphere, garland.floorRadius, garland.rimInset, garland.volume.geometryCount, garland.volume.wallRadius, garland.volume.faceAzimuth(0), garland.volume.tankShape.star)
  // Two garlands on a rim with 4+ corners (opposite rims), one with 2-3.
  readonly property int rowCount: garland.rimCorners.length >= 4 ? 2 : garland.rimCorners.length >= 2 ? 1 : 0
  // Pulled in from the wall so the poles stand inside the volume.
  readonly property real rimInset: 0.90
  readonly property int bulbsPerRow: Math.max(1, Math.round(garland.garlandBulbs / Math.max(1, garland.rowCount)))
  readonly property int cablesPerRow: Math.max(1, Math.round(garland.cableSegments / Math.max(1, garland.rowCount)))

  property real phase: 0
  // One entry per bulb, 0/1; the delegates read their own slot.
  property var lit: []
  // Reused scratch: `lit` is replaced only when a bulb actually flips.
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

  // Clock tick: advance the phase and refresh the slots.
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

  // Helix bulb in scene coordinates: the radius follows the cone but stays
  // outside the tree's fitted half width.
  function helixPos(index) {
    const p = Garland.helixPos(index, garland.helixBulbs, garland.treeHeight, garland.floorY, garland.treeHalfWidth);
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
  function rowTop() {
    return Garland.rowTop(garland.floorY, garland.poleHeight);
  }
  // The cable never dips below the floor, so the hanging bulbs stay above it.
  function cableY(tt) {
    return Math.max(garland.floorY + garland.bulbDrop, Garland.cableY(tt, garland.rowTop(), garland.sag));
  }

  // The helix around the tree.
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

      // Two poles up to the cable.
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
          position: Qt.vector3d(-rowRoot.half + 2 * rowRoot.half * tt, garland.cableY(tt) - garland.bulbDrop, 0)
          scale: Qt.vector3d(0.20, 0.20, 0.20)
          readonly property int paletteSlot: garland.bulbPalette(slot)
          materials: garland.bulbOn(slot) ? garland.litMats[paletteSlot] : garland.dimMats[paletteSlot]
        }
      }
    }
  }

  // Warm white, red, green, blue, amber, violet: one lit and one dim material
  // per slot, shared by every bulb of that colour.
  readonly property var litMats: [lit0, lit1, lit2, lit3, lit4, lit5]
  readonly property var dimMats: [dim0, dim1, dim2, dim3, dim4, dim5]

  PrincipledMaterial {
    id: dim0
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a8f96"
    // Dim glow: an unlit bulb still reads as a light.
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
