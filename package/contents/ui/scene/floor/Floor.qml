/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Semi-transparent mat under the solid: a footprint in the XZ plane,
// FloorDistance px below the bottom plane (-wallHalfHeight). FloorMirror
// reflects under it; the camera gate hides both below the plane.
// floorGeometry.js owns the plane and the footprint: the point-per-panel star
// draws the SAME 2N star polygon as its lid, every other shape a disc of its
// closing-surface radius, so the real cap mesh the mirror reflects can
// never overhang the plate.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/floorGeometry.js" as FloorGeo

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
  readonly property real sizePercent: Constants.floorSizePercent(sizeRaw)
  // Plane and footprint come from floorGeometry.js: one gap below the bottom
  // cap (never coplanar, so no z-fight) and the closing-surface radius the
  // mirrored caps measure.
  // qmllint disable missing-property
  readonly property var profile: FloorGeo.floorProfile({
    wallRadius: solid.floorFootprint,
    sizePercent: floor.sizePercent,
    distance: floor.distance,
    wallHalfHeight: solid.wallHalfHeight,
    starPoints: solid.floorStar !== null ? solid.floorStar.points : 0,
    starOuter: solid.floorStar !== null ? solid.floorStar.outer : 0,
    starInner: solid.floorStar !== null ? solid.floorStar.inner : 0
  })
  // qmllint enable missing-property
  readonly property real radius: floor.profile.radius
  readonly property real ior: Constants.floorIor(iorRaw)
  // The mat's own alpha (FloorOpacity): 0 = pure window onto the mirror,
  // 100 = solid mat. The mirror image rides UNDER it, dimmed by strength.
  readonly property real floorAlpha: Constants.floorOpacity(opacityRaw)
  // Mirror image strength (FloorIOR, Fresnel-style linear): FloorMirror
  // blends it into the shared grab texture's alpha.
  readonly property real strength: Constants.floorStrength(ior)

  // Camera gate: below the plane the mat would cover the whole cube, so
  // hide both; the mirror only reads from above.
  readonly property real planeY: floor.profile.planeY
  // The floor is a DISC of the footprint radius, so the cap mesh holder
  // (capDiscGeometry) is reused through its own Loader (Helpers isolation).
  // qmllint disable missing-property
  Loader {
    id: floorMeshLoader
    active: floor.floorOn
    source: "../cube/CapMesh.qml"
    onLoaded: {
      item.radius = Qt.binding(() => floor.radius);
      item.halfHeight = Qt.binding(() => floor.solid.wallHalfHeight);
      item.useDisc = Qt.binding(() => floor.profile.star === null);
      item.useStar = Qt.binding(() => floor.profile.star !== null);
      item.starPoints = Qt.binding(() => floor.profile.star !== null ? floor.profile.star.points : 0);
      item.starOuter = Qt.binding(() => floor.profile.star !== null ? floor.profile.star.outer : 0);
      item.starInner = Qt.binding(() => floor.profile.star !== null ? floor.profile.star.inner : 0);
    }
  }
  readonly property var floorMesh: floorMeshLoader.status === Loader.Ready && floorMeshLoader.item !== null && floorMeshLoader.item !== undefined ? floorMeshLoader.item.mesh : null // qmllint disable missing-property
  visible: floor.floorOn && floor.radius > 0 && floor.floorMesh !== null && solid.floorCameraY > planeY + 40 // qmllint disable missing-property
  source: ""
  geometry: floor.floorMesh
  // qmllint enable missing-property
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
