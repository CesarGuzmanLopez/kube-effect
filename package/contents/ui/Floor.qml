/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// Semi-transparent mat under the solid: a #Rectangle turned -90 deg about X
// (normal +Y), FloorDistance px below the bottom cap plane (-H/2). FloorMirror
// reflects the solid under this mat (hull always; window layers and interior
// optional). The camera gate (floorCameraY > planeY) hides both below the
// plane. Blend + NoLighting; pickable false; off means no plane or mirror
// nodes (virgin-cube parity).

import QtQuick
import QtQuick3D

import "constants.js" as Constants

Model {
  id: floor

  // The solid this floor sits under (read-only geometry source).
  required property Node solid

  // RAW config values (var: an unsaved null must not coerce past the
  // resolvers, the windowLayer/interior contract).
  property bool floorOn: false
  property var distanceRaw: null
  property var sizeRaw: null
  property var colorRaw: null
  property var iorRaw: null
  property var opacityRaw: null

  readonly property real distance: Constants.floorDistance(distanceRaw)
  readonly property real side: solid.faceSize.width * Constants.floorSizePercent(sizeRaw) / 100 // qmllint disable missing-property
  readonly property real ior: Constants.floorIor(iorRaw)
  // The mat's own alpha (FloorOpacity): 0 = pure window onto the mirror,
  // 100 = solid mat. The mirror image rides UNDER it, dimmed by strength.
  readonly property real floorAlpha: Constants.floorOpacity(opacityRaw)
  // Mirror image strength (FloorIOR, Fresnel-style linear): FloorMirror
  // blends it into the shared grab texture's alpha.
  readonly property real strength: Constants.floorStrength(ior)

  // Camera gate: while the orbit dips BELOW the plane, the opaque mat would
  // cover the whole cube - hide it then; the mirror only reads from above.
  // (the mirror only reads as "espejo bajo el cubo" from above).
  readonly property real planeY: -(solid.faceSize.height / 2 + distance) // qmllint disable missing-property
  visible: floorOn && side > 0 && solid.floorCameraY > planeY + 40 // qmllint disable missing-property
  source: "#Rectangle"
  eulerRotation: Qt.vector3d(-90, 0, 0)
  scale: Qt.vector3d(side / 100, side / 100, 1)
  position: Qt.vector3d(0, planeY, 0)
  pickable: false
  materials: floorMaterial

  // Semi-transparent tinted glass over the mirror copy: the image below
  // shows through (1 - floorAlpha) and the mat's own colour rides on top.
  // NoLighting/Blend: the reflection is geometry, not a lighting pass.
  PrincipledMaterial {
    id: floorMaterial
    baseColor: Qt.rgba(floor.floorColor.r, floor.floorColor.g, floor.floorColor.b, floor.floorAlpha)
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
  }

  // colorRaw arrives as QColor (the CapColor pattern) or a hand-edited
  // string; resolve through a color-typed property either way.
  readonly property color floorColor: typeof colorRaw === "string" ? Constants.floorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? "#101418" : colorRaw
}
