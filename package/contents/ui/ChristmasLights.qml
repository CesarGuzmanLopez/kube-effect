/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Christmas lights: a garland (two poles, a sagging cable and its bulbs) plus
// the string wound around the central tree. Bulbs blink with the pattern of
// lights.js, driven by the aquarium clock; only TWO shared materials exist
// (lit and dim), so a bulb just swaps the material and 40 bulbs cost nothing
// per frame. The bulbs are procedural: no third-party model can switch its
// emission on its own, and every free string-light GLB found is 1-3 MB of
// cable geometry we can draw with two cylinders.

import QtQuick
import QtQuick3D

import "lights.js" as Lights

// qmllint: solid is Cube at runtime (declared Node).
// qmllint disable missing-property

Node {
  id: garland

  required property Node solid
  property bool active: false
  property int mode: Lights.MODE_DEFAULT
  property int seed: 0
  // Bulbs: the helix around the tree plus the garland across the globe.
  readonly property int helixBulbs: 40
  readonly property int garlandBulbs: 24
  readonly property int bulbCount: garland.helixBulbs + garland.garlandBulbs
  readonly property real inradius: garland.solid.cylinderActive === true ? garland.solid.cylinderRadius : garland.solid.faceDistance
  readonly property real halfY: garland.solid.faceSize.height / 2
  readonly property real floorY: -garland.halfY
  // Garland geometry: two poles at +/- span along X, a cable sagging between.
  readonly property real span: garland.inradius * 0.66
  readonly property real poleHeight: garland.halfY * 0.62
  readonly property real sag: garland.halfY * 0.10

  property real phase: 0
  // One entry per bulb, 0/1; the delegates read their own slot.
  property var lit: []

  function refresh() {
    const out = [];
    for (let i = 0; i < garland.bulbCount; ++i) {
      out.push(Lights.bulbLit(i, garland.bulbCount, garland.phase, garland.mode) ? 1 : 0);
    }
    garland.lit = out;
  }

  onActiveChanged: garland.refresh()
  onModeChanged: garland.refresh()
  Component.onCompleted: garland.refresh()

  // Clock tick: advance the pattern. The mode is read from the resolved key,
  // so switching it in the KCM takes effect on the next tick.
  function tick(dt) {
    garland.phase += Math.max(0, Number.isFinite(dt) ? dt : 0);
    garland.refresh();
  }

  // Bulb position along the helix around the central tree.
  function helixPos(index) {
    const t = index / Math.max(1, garland.helixBulbs);
    const radius = garland.inradius * 0.16;
    const az = Math.PI * 4 * t;
    return Qt.vector3d(Math.cos(az) * radius, garland.floorY + garland.halfY * 1.1 * (0.16 + 0.72 * t), Math.sin(az) * radius);
  }

  // Bulb position along the garland cable (a catenary-ish sag in Z? the cable
  // runs along X, so the sag is in Y).
  function garlandPos(index) {
    const t = index / Math.max(1, garland.garlandBulbs - 1);
    const x = -garland.span + 2 * garland.span * t;
    const y = garland.floorY + garland.poleHeight - garland.sag * Math.sin(Math.PI * t);
    return Qt.vector3d(x, y, garland.inradius * 0.28);
  }

  // Poles + cable: three thin unlit cylinders, always present while active.
  Repeater3D {
    model: garland.active ? 3 : 0
    delegate: Model {
      required property int index
      source: "#Cylinder"
      pickable: false
      castsShadows: false
      receivesShadows: false
      materials: poleMaterial
      // 0/1: the two poles (height poleHeight), 2: the cable across.
      readonly property real h: index === 2 ? garland.span * 2 : garland.poleHeight
      scale: index === 2 ? Qt.vector3d(0.012, garland.span * 2 / 100, 0.012) : Qt.vector3d(0.012, garland.poleHeight / 100, 0.012)
      eulerRotation: index === 2 ? Qt.vector3d(0, 0, 90) : Qt.vector3d(0, 0, 0)
      position: index === 2 ? Qt.vector3d(0, garland.floorY + garland.poleHeight - garland.sag * 0.6, garland.inradius * 0.28) : Qt.vector3d(index === 0 ? -garland.span : garland.span, garland.floorY + garland.poleHeight / 2, garland.inradius * 0.28)
    }
  }

  // Bulbs: one shared lit material and one shared dim material, swapped per
  // bulb. Nothing per-bulb is allocated besides the delegate itself.
  Repeater3D {
    model: garland.active ? garland.bulbCount : 0
    delegate: Model {
      required property int index
      source: "#Sphere"
      pickable: false
      castsShadows: false
      receivesShadows: false
      readonly property bool on: garland.lit.length > index && garland.lit[index] === 1
      readonly property vector3d spot: index < garland.helixBulbs ? garland.helixPos(index) : garland.garlandPos(index - garland.helixBulbs)
      position: spot
      scale: Qt.vector3d(0.16, 0.16, 0.16)
      // Seeded colour slot: six shared lit/dim pairs, no per-bulb material.
      readonly property int palette: Lights.bulbPalette(index)
      materials: on ? litMats[palette] : dimMats[palette]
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
  }
  PrincipledMaterial {
    id: dim1
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a5b5b"
  }
  PrincipledMaterial {
    id: dim2
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5b8a63"
  }
  PrincipledMaterial {
    id: dim3
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5b6d8a"
  }
  PrincipledMaterial {
    id: dim4
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#8a7a52"
  }
  PrincipledMaterial {
    id: dim5
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#7a5b8a"
  }
  PrincipledMaterial {
    id: lit0
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#fff4cf"
    emissiveFactor: Qt.vector3d(2.0, 1.8, 0.9)
  }
  PrincipledMaterial {
    id: lit1
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#ff5a5a"
    emissiveFactor: Qt.vector3d(2.0, 0.35, 0.35)
  }
  PrincipledMaterial {
    id: lit2
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#5cff8a"
    emissiveFactor: Qt.vector3d(0.4, 2.0, 0.6)
  }
  PrincipledMaterial {
    id: lit3
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#6aa8ff"
    emissiveFactor: Qt.vector3d(0.4, 0.8, 2.0)
  }
  PrincipledMaterial {
    id: lit4
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#ffc861"
    emissiveFactor: Qt.vector3d(2.0, 1.5, 0.4)
  }
  PrincipledMaterial {
    id: lit5
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#c98cff"
    emissiveFactor: Qt.vector3d(1.3, 0.6, 2.0)
  }

  PrincipledMaterial {
    id: poleMaterial
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#2a3340"
  }
}
