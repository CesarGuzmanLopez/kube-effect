/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Christmas snow ground: the solid's tank floor mesh (AtlantisWaterMesh.qml)
// with the CC0 snow texture. The bindings stay live because globeActive
// arrives after this Loader loads.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../scene/cube"

// qmllint: volume is the solid port and the Loader item is a concrete holder.
// qmllint disable missing-property

Node {
  id: ground

  required property VolumePort volume
  property bool active: false
  property bool groundOn: false
  property int seed: 0
  property real fade: 1
  property real groundY: 0
  property bool groundWarned: false

  // Snow ground mesh on the tank footprint.
  Loader {
    id: groundMeshLoader
    active: ground.active && ground.groundOn
    source: "../aquarium/AtlantisWaterMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !ground.groundWarned) {
        ground.groundWarned = true;
        console.warn("kube-effect: snow ground mesh unavailable (QtQuick3D.Helpers missing?); the snow ground stays hidden");
      }
    }
    onLoaded: {
      item.bindSolid(ground.volume);
      item.footprint = Qt.binding(() => ground.volume.tankShape);
      // Must stay bound: globeActive arrives AFTER this Loader loads, and a
      // one-shot check here leaves the snow ground clipped to the N-gon.
      item.useDisc = Qt.binding(() => ground.volume.globeActive === true || ground.volume.cylinderActive === true);
      // Same reason: the relief height rides the band radius on the ball and
      // wallHalfHeight everywhere else.
      item.halfHeight = Qt.binding(() => ground.volume.globeActive === true ? GlobeGeo.globeBandRadius(ground.volume.globeRadius) : ground.volume.wallHalfHeight);
      item.relief = true;
      item.reliefSeed = Qt.binding(() => ground.seed);
      item.segments = Qt.binding(() => Constants.CYLINDER_SEGMENTS);
    }
  }
  readonly property var groundMesh: groundMeshLoader.status === Loader.Ready && groundMeshLoader.item !== null ? groundMeshLoader.item.mesh : null

  Model {
    visible: ground.active && ground.groundOn && ground.groundMesh !== null
    geometry: ground.groundMesh
    position: Qt.vector3d(0, ground.groundY, 0)
    pickable: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      // Opaque snow in the globe; a faint sheet in the reflection.
      alphaMode: ground.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
      opacity: ground.fade < 1 ? 0.25 + 0.45 * ground.fade : 1
      baseColorMap: Texture {
        source: ground.active && ground.groundOn && ground.groundMesh !== null ? Qt.resolvedUrl("../../../" + Christmas.CHRISTMAS_PROPS.groundTexture) : ""
        scaleU: 2.5
        scaleV: 2.5
        minFilter: Texture.Linear
        magFilter: Texture.Linear
        mipFilter: Texture.Linear
        generateMipmaps: true
      }
      roughness: 0.95
    }
  }
}
