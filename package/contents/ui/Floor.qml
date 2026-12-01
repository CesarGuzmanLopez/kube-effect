/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// Semi-transparent mat under the solid: a #Rectangle turned -90 deg about
// X (normal +Y), FloorDistance px below the bottom cap plane (-H/2), a mat
// ONLY under the cube (FloorSize % of the face width; bigger values reach
// under the camera and the reflection band overlaps the faces). The
// reflection is NOT here: FloorMirror.qml copies the faces' geometry
// flipped, riding UNDER this glass. FloorOpacity tints it (0 = pure window
// onto the mirror, 100 = solid mat); FloorIOR sets the mirror strength
// (Fresnel-style, linear 1..3). Off by default: no plane, no mirror nodes,
// virgin-cube pixel parity. The camera gate (floorCameraY vs planeY) hides
// mat and mirror below the plane. Blend + NoLighting; pickable false.
// band climbed over the faces at oblique angles). FloorOpacity tints the
// glass (0 = pure window onto the mirror, 100 = solid mat); FloorIOR is
// the mirror image strength (Fresnel-style linear 1..3). Off by default:
// no plane, no mirror nodes, virgin-cube pixel parity. The camera gate
// (floorCameraY vs planeY) hides the mat - and with it the mirror - when
// the orbit dips below the plane, which would otherwise cover the cube.
// Blend + NoLighting; NoCulling; pickable false keeps clicks with faces.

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
  readonly property real side: solid.faceSize.width * Constants.floorSizePercent(sizeRaw) / 100
  readonly property real ior: Constants.floorIor(iorRaw)
  readonly property string color: Constants.floorColor(colorRaw)
  // The mat's own alpha (FloorOpacity): 0 = pure window onto the mirror,
  // 100 = solid mat. The mirror image rides UNDER it, dimmed by strength.
  readonly property real floorAlpha: Constants.floorOpacity(opacityRaw)
  // Mirror image strength (FloorIOR, Fresnel-style linear): FloorMirror
  // blends it into the shared grab texture's alpha.
  readonly property real strength: Constants.floorStrength(ior)

  // Camera gate: while the orbit dips BELOW the plane, the opaque mat would
  // cover the whole cube - hide it then; the mirror only reads from above.
  // (the mirror only reads as "espejo bajo el cubo" from above).
  readonly property real planeY: -(solid.faceSize.height / 2 + distance)
  visible: floorOn && side > 0 && solid.floorCameraY > planeY + 40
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
    baseColor: Qt.rgba(floorColor.r, floorColor.g, floorColor.b, floor.floorAlpha)
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
  }

  // colorRaw arrives as QColor (the CapColor pattern) or a hand-edited
  // string; resolve through a color-typed property either way.
  readonly property color floorColor: typeof colorRaw === "string" ? Constants.floorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? "#101418" : colorRaw
}
