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

import "atlantisGeometry.js" as Geometry
import "lights.js" as Lights

Node {
  id: garland

  required property Node solid
  property bool active: false
  property int mode: Lights.MODE_DEFAULT
  property int seed: 0
  // Mirror copy fade: the reflected string glows faintly instead of lighting
  // the whole reflection like the real one.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, garland.mirrorStrength))

  readonly property int helixBulbs: 40
  readonly property int garlandBulbs: 24
  readonly property int cableSegments: 12
  readonly property int bulbCount: garland.helixBulbs + garland.garlandBulbs
  readonly property real inradius: garland.solid.cylinderActive === true ? garland.solid.cylinderRadius : garland.solid.faceDistance
  readonly property real halfY: garland.solid.faceSize.height / 2
  readonly property real floorY: -garland.halfY
  // Tree height budget: matches christmasPlan.js (68 % of the interior).
  readonly property real treeHeight: 2 * garland.halfY * 0.68
  readonly property real poleHeight: garland.halfY * 0.62
  readonly property real sag: garland.halfY * 0.12
  // Corners of the solid: a polygon's vertices, or a fine ring around the
  // drum (the drum has no corners, and a coarse chord would cross the tree).
  readonly property var rimCorners: {
    const solid = garland.solid;
    if (solid.cylinderActive === true) {
      const n = 8;
      const r = Math.max(20, solid.cylinderRadius * garland.rimInset);
      const out = [];
      for (let i = 0; i < n; ++i) {
        const a = 2 * Math.PI * i / n;
        out.push({
          x: Math.cos(a) * r,
          z: Math.sin(a) * r
        });
      }
      return out;
    }
    return Geometry.polygonCorners(solid.geometryCount, solid.faceDistance, solid.cylinderRadius, false, solid.faceAzimuth(0));
  }
  // Two garlands on a 3+ desktop polygon (opposite rims), one on a drum.
  readonly property int rowCount: garland.rimCorners.length >= 4 ? 2 : garland.rimCorners.length >= 2 ? 1 : 0
  // Pulled in from the wall so the poles stand inside the solid.
  readonly property real rimInset: 0.90
  readonly property int bulbsPerRow: Math.max(1, Math.round(garland.garlandBulbs / Math.max(1, garland.rowCount)))
  readonly property int cablesPerRow: Math.max(1, Math.round(garland.cableSegments / Math.max(1, garland.rowCount)))

  property real phase: 0
  // One entry per bulb, 0/1; the delegates read their own slot.
  property var lit: []
  // Reused scratch: the pattern is rebuilt every tick, but the array (and the
  // 64 material bindings that read it) only change when a bulb actually
  // flips. A steady garland used to allocate a new array and invalidate every
  // bulb 62 times a second.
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
    const t = index / Math.max(1, garland.helixBulbs);
    const az = Math.PI * 5 * t;
    const radius = garland.treeHeight * 0.30 * (1 - 0.82 * t);
    return Qt.vector3d(Math.cos(az) * radius, garland.floorY + garland.treeHeight * (0.10 + 0.80 * t), Math.sin(az) * radius);
  }

  // One row spans two ADJACENT corners (the wall between them): a chord to
  // the opposite corner would cut straight through the tree.
  function rowCorner(row, which) {
    const n = garland.rimCorners.length;
    if (n < 2) {
      return Qt.vector3d(0, 0, 0);
    }
    const start = Math.floor(n * Math.max(0, Math.min(garland.rowCount - 1, row)) / Math.max(1, garland.rowCount));
    const idx = (start + (which === 0 ? 0 : 1)) % n;
    const c = garland.rimCorners[idx];
    return Qt.vector3d(c.x * garland.rimInset, 0, c.z * garland.rimInset);
  }

  // Row frame: centre at the chord midpoint, local +X along the chord.
  function rowCenterX(row) {
    const a = garland.rowCorner(row, 0);
    const b = garland.rowCorner(row, 1);
    return (a.x + b.x) / 2;
  }
  function rowCenterZ(row) {
    const a = garland.rowCorner(row, 0);
    const b = garland.rowCorner(row, 1);
    return (a.z + b.z) / 2;
  }
  function rowHalfSpan(row) {
    const a = garland.rowCorner(row, 0);
    const b = garland.rowCorner(row, 1);
    return Math.max(20, Math.hypot(b.x - a.x, b.z - a.z) / 2);
  }
  function rowYaw(row) {
    const a = garland.rowCorner(row, 0);
    const b = garland.rowCorner(row, 1);
    // A Y rotation maps local +X to (cos, 0, -sin): yaw = -chord angle.
    return -Math.atan2(b.z - a.z, b.x - a.x) * 180 / Math.PI;
  }
  function rowTop(row) {
    return garland.floorY + garland.poleHeight;
  }
  // Local Y of the cable at fraction t (0..1 along the row).
  function cableY(tt) {
    return garland.rowTop(0) - garland.sag * Math.sin(Math.PI * tt);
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
