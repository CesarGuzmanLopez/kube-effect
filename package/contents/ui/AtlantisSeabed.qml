/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis seabed: flat disc on the cap silhouette, just above the bottom
// cap plane, painted with the sand texture. Same silhouette as the caps so
// it never pokes through the face walls.
// QtQuick3D.Helpers lives ONLY in AtlantisWaterMesh.qml behind this Loader
// (isolation): without the module the disc stays null, cube untouched.

import QtQuick
import QtQuick3D

import "constants.js" as Constants

// qmllint: solid is Cube at runtime but declared as Node; the Loader item is
// a concrete mesh holder. Silence the per-site unknown-property warnings.
// qmllint disable missing-property

Node {
  id: atlantisSeabed

  // The solid this seabed lines (read-only geometry source).
  required property Node solid

  // Seabed switch (AtlantisSeabedOn). Off = no disc, no mesh, zero cost.
  property bool seabedOn: false
  // Mirror fade: the copy rides the floor strength (original stays 1).
  property real mirrorStrength: 1
  // Screen gate: hidden outputs run no clocks.
  property bool screenVisible: true
  // Seeded dunes/ripples of the static relief.
  property int reliefSeed: 0

  // One warn per holder when the mesh module is missing (the mesh-holder guard).
  property bool meshWarned: false

  Loader {
    id: meshLoader
    active: atlantisSeabed.seabedOn
    source: "AtlantisWaterMesh.qml"
    onLoaded: {
      item.bindSolid(atlantisSeabed.solid);
      item.relief = true;
      item.reliefSeed = atlantisSeabed.reliefSeed;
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

  // The disc: just above the bottom cap plane (-H/2 + 2 px) so it never
  // z-fights with the cap.
  Model {
    id: seabedSheet
    visible: atlantisSeabed.seabedOn && atlantisSeabed.mesh !== null
    geometry: atlantisSeabed.mesh
    position: {
      const h = atlantisSeabed.solid.faceSize.height / 2;
      return Qt.vector3d(0, -h + 2, 0);
    }
    pickable: false
    materials: PrincipledMaterial {
      id: seabedMaterial
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      // Real tileable sand (CC0, Dimitrios Savva / Poly Haven); 3 repeats
      // per footprint so the ripples read without obvious tiling.
      baseColorMap: Texture {
        source: Qt.resolvedUrl("../backgrounds/sand-composite.jpg")
        scaleU: 2.5
        scaleV: 2.5
      }
      roughness: 0.9
      // Mirror fade: Blend only while fading (the original stays Opaque).
      // Mirror fade: the sand is the flat ground of the reflection. At the
      // mirror's own strength (0.25-0.5) a big flat surface stops reading
      // against the background and the reflection looks like floating plants,
      // so the ground keeps a floor and still breathes with the strength.
      alphaMode: atlantisSeabed.mirrorStrength < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
      opacity: atlantisSeabed.mirrorStrength < 1 ? Math.min(1, 0.45 + 0.55 * atlantisSeabed.mirrorStrength) : 1.0
    }
  }
}
