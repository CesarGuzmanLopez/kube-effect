/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis seabed: the tank floor footprint (floorGeometry.tankFootprint)
// just above the bottom cap plane (it never pokes through the face walls),
// painted with the sand texture. Both star layouts carry their 2N outline
// (point lid polygon / folded gear); drum/globe stay discs and the polygon
// keeps its N-gon. Helpers live only in AtlantisWaterMesh.qml, behind the
// Loader.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../scene/cube"
import "../../domain/interior/globeGeometry.js" as GlobeGeo

// qmllint: volume is the solid port; the Loader item is
// a concrete mesh holder. Silence the per-site unknown-property warnings.
// qmllint disable missing-property

Node {
  id: atlantisSeabed

  // The solid this seabed lines.
  required property VolumePort volume

  // Seabed switch (AtlantisSeabedOn). Off = no disc, no mesh, zero cost.
  property bool seabedOn: false
  // Mirror fade: the copy rides the floor strength (original stays 1).
  property real mirrorStrength: 1
  // Seeded dunes/ripples of the static relief.
  property int reliefSeed: 0

  // One warn per holder when the mesh module is missing.
  property bool meshWarned: false

  // Globe: the floor is the equatorial band disc (globeGeometry.js owns the
  // height, tankShape the band radius); every other shape lines the interior
  // wall just above its bottom plane.
  readonly property bool sphere: volume.globeActive === true
  readonly property real planeY: sphere ? GlobeGeo.globeBandY(volume.globeRadius) : -volume.wallHalfHeight + 2
  // The one footprint source (Cube.tankShape): either star's 2N outline, a
  // disc on the drum/globe, the N-gon radius elsewhere.
  readonly property var footprint: volume.tankShape
  Loader {
    id: meshLoader
    active: atlantisSeabed.seabedOn
    source: "AtlantisWaterMesh.qml"
    onLoaded: {
      item.bindSolid(atlantisSeabed.volume);
      item.footprint = Qt.binding(() => atlantisSeabed.footprint);
      // Must stay bound: globeActive arrives AFTER this Loader loads (the lune
      // mesh is behind its own Loader), so the band disc would keep the N-gon.
      item.useDisc = Qt.binding(() => atlantisSeabed.volume.globeActive === true || atlantisSeabed.volume.cylinderActive === true);
      // Same reason: the relief height rides the band radius once the ball
      // exists, and wallHalfHeight is the drum/polygon/star fallback.
      item.halfHeight = Qt.binding(() => atlantisSeabed.volume.globeActive === true ? GlobeGeo.globeBandRadius(atlantisSeabed.volume.globeRadius) : atlantisSeabed.volume.wallHalfHeight);
      item.relief = true;
      item.reliefSeed = Qt.binding(() => atlantisSeabed.reliefSeed);
      item.segments = Qt.binding(() => Constants.CYLINDER_SEGMENTS);
    }
    onStatusChanged: {
      if (status === Loader.Error && !atlantisSeabed.meshWarned) {
        atlantisSeabed.meshWarned = true;
        console.warn("kube-effect: Atlantis seabed mesh unavailable (QtQuick3D.Helpers missing?); the seabed stays hidden");
      }
    }
  }
  readonly property var mesh: meshLoader.status === Loader.Ready && meshLoader.item !== null ? meshLoader.item.mesh : null

  // The footprint sheet: just above the bottom plane (band floor on the
  // globe) so it never z-fights with the cap.
  Model {
    id: seabedSheet
    visible: atlantisSeabed.seabedOn && atlantisSeabed.mesh !== null
    geometry: atlantisSeabed.mesh
    position: Qt.vector3d(0, atlantisSeabed.planeY, 0)
    pickable: false
    materials: PrincipledMaterial {
      id: seabedMaterial
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      // Tileable sand (CC0, Poly Haven); scaled 2.5x per footprint so the
      // ripples read without obvious tiling.
      baseColorMap: Texture {
        source: atlantisSeabed.seabedOn ? Qt.resolvedUrl("../../../backgrounds/sand-composite.jpg") : ""
        scaleU: 2.5
        scaleV: 2.5
        minFilter: Texture.Linear
        magFilter: Texture.Linear
        mipFilter: Texture.Linear
        generateMipmaps: true
      }
      roughness: 0.9
      // Blend only while fading (the leader stays Opaque): the mirrored ground
      // keeps a floor at the mirror's own strength instead of reading as
      // floating plants.
      alphaMode: atlantisSeabed.mirrorStrength < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
      opacity: atlantisSeabed.mirrorStrength < 1 ? Math.min(1, 0.45 + 0.55 * atlantisSeabed.mirrorStrength) : 1.0
    }
  }
}
