/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Semi-transparent mat under the solid: footprint in the XZ plane,
// FloorDistance px below -wallHalfHeight; FloorMirror reflects under it.
// floorGeometry.js owns both (star: its 2N polygon, else the closing disc).

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/floorGeometry.js" as FloorGeo

Model {
  id: floor

  // The solid this floor sits under (geometry source).
  required property Node solid

  // RAW config values as var, so an unsaved null reaches the resolvers instead
  // of coercing.
  property bool floorOn: false
  property var distanceRaw: null
  property var sizeRaw: null
  property var colorRaw: null
  property var iorRaw: null
  property var opacityRaw: null
  // Expo/Unfold/Fold/Burn hide the floor plate (and its mirror) while the
  // flat grid / moving faces show.
  property bool expoHidden: false
  // Glide transition opacity for the whole solid (1 at rest, 0..1 fading).
  property real opacityFactor: 1
  // ReflectHull: fake exterior environment reflection (no RTT) through the
  // SceneEnvironment light probe; off keeps the current material untouched.
  property bool reflectHull: false

  readonly property real distance: Constants.floorDistance(distanceRaw)
  readonly property real sizePercent: Constants.floorSizePercent(sizeRaw)
  // Plane and footprint: one gap below the bottom cap (never coplanar, no
  // z-fight) and the closing-surface radius the mirrored caps measure.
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
  // Mat alpha (FloorOpacity): 0 = window onto the mirror, 100 = solid mat.
  readonly property real floorAlpha: Constants.floorOpacity(opacityRaw)
  // Mirror strength (FloorIOR, linear), blended by FloorMirror into the shared
  // grab alpha.
  readonly property real strength: Constants.floorStrength(ior)

  // Camera gate: below the plane the mat would cover the whole cube, so both
  // hide.
  readonly property real planeY: floor.profile.planeY
  // CapMesh draws the footprint (disc, or the star polygon) through its own
  // Loader (Helpers isolation).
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
  visible: floor.floorOn && !floor.expoHidden && floor.opacityFactor > 0.001 && floor.radius > 0 && floor.floorMesh !== null && solid.floorCameraY > planeY + 40 // qmllint disable missing-property
  source: ""
  geometry: floor.floorMesh
  // qmllint enable missing-property
  position: Qt.vector3d(0, planeY, 0)
  pickable: false
  materials: floorMaterial

  // Tinted glass over the mirror: the image shows through (1 - floorAlpha) and
  // the mat colour rides on top. NoLighting: the reflection is geometry.
  PrincipledMaterial {
    id: floorMaterial
    baseColor: Qt.rgba(floor.floorColor.r, floor.floorColor.g, floor.floorColor.b, floor.floorAlpha * floor.opacityFactor)
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
  }

  // ReflectHull fake environment sheen: a second shell over the same plate
  // sampling the HDRI light probe. No render-to-texture: metalness and
  // roughness come from FloorIOR (clamped in constants/floor.js). It exists
  // only while the flag and its probe are on; off creates no extra draw.
  Model {
    id: hullReflection
    visible: floor.reflectHull && floor.visible && floor.floorMesh !== null // qmllint disable missing-property
    source: ""
    geometry: floor.floorMesh // qmllint disable missing-property
    position: Qt.vector3d(0, 0.5, 0)
    pickable: false
    castsShadows: false
    receivesShadows: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.FragmentLighting
      cullMode: Material.NoCulling
      alphaMode: PrincipledMaterial.Blend
      baseColor: Qt.rgba(0.55, 0.6, 0.7, 1)
      metalness: Constants.reflectHullMetalness(floor.ior)
      roughness: Constants.reflectHullRoughness(floor.ior)
      opacity: 0.35 * floor.opacityFactor
    }
  }

  // QColor from the KCM or a hand-edited string; resolve through a color-typed
  // property either way.
  readonly property color floorColor: typeof colorRaw === "string" ? Constants.floorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? "#101418" : colorRaw
}
