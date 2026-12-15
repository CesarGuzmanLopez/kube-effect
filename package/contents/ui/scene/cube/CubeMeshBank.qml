/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: Loader items are concrete mesh holders at runtime; the declared
// Node/Geometry base types hide their members.
// qmllint disable missing-property unqualified

// Procedural mesh Loaders for the solid shapes (arc, globe patch, folded star
// panel, point star panel). Helpers stays behind Loaders so a missing module
// degrades to flat faces and logs once per Loader. Extracted from Cube.
Node {
  id: meshBank

  property bool isCylinder: false
  property bool isGlobe: false
  property bool starFolded: false
  property bool starPointPanels: false
  property bool wallMode: false
  property size faceSize: Qt.size(0, 0)
  property real cylinderRadius: 0
  property real globeRadius: 0
  property int globeSegU: 0
  property int globeCapShareResolved: 0
  property real starTent: 0
  property real starPointAngle: 0

  // One ProceduralMesh shared by all arcs (they differ only by placement);
  // the Loader keeps the Helpers import out of compile-time deps and a
  // missing module degrades to the flat fallback. Rebuilds only on (W, H, R).
  property bool arcWarned: false
  Loader {
    id: arcMeshLoader
    active: meshBank.isCylinder && !meshBank.wallMode
    source: "CylinderArcMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !meshBank.arcWarned) {
        meshBank.arcWarned = true;
        console.warn("kube-effect: cylinder arc mesh unavailable (QtQuick3D.Helpers missing?); the drum falls back to faces");
      }
    }
    onLoaded: {
      // Bind, not assign: KCM/resize can change (W, H, R) while open.
      item.faceWidth = Qt.binding(() => meshBank.faceSize.width);
      item.faceHeight = Qt.binding(() => meshBank.faceSize.height);
      item.radius = Qt.binding(() => meshBank.cylinderRadius);
    }
  }
  // Loader.Ready can still hand a transient null item: only a ready
  // holder means a real mesh.
  readonly property Geometry cylinderMesh: arcMeshLoader.status === Loader.Ready && arcMeshLoader.item !== null && arcMeshLoader.item !== undefined ? arcMeshLoader.item.mesh : null

  // Sphere patch mesh: same equatorial ring as the drum, faces curved on
  // both axes.
  property bool globeWarned: false
  Loader {
    id: globeMeshLoader
    active: meshBank.isGlobe && !meshBank.wallMode
    source: "GlobePatchMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !meshBank.globeWarned) {
        meshBank.globeWarned = true;
        console.warn("kube-effect: globe patch mesh unavailable (QtQuick3D.Helpers missing?); the sphere falls back to faces");
      }
    }
    onLoaded: {
      // Bind, not assign: KCM/resize can change (W, H, R) while open.
      item.faceWidth = Qt.binding(() => meshBank.faceSize.width);
      item.radius = Qt.binding(() => meshBank.globeRadius);
      item.segmentsU = Qt.binding(() => meshBank.globeSegU);
      item.sharePercent = Qt.binding(() => meshBank.globeCapShareResolved);
    }
  }
  readonly property Geometry globeMesh: globeMeshLoader.status === Loader.Ready && globeMeshLoader.item !== null && globeMeshLoader.item !== undefined ? globeMeshLoader.item.mesh : null

  // Star mesh (folded inverted-V branch): one buffer shared by every panel.
  property bool starWarned: false
  Loader {
    id: starMeshLoader
    active: meshBank.starFolded && !meshBank.wallMode
    source: "StarPanelMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !meshBank.starWarned) {
        meshBank.starWarned = true;
        console.warn("kube-effect: star panel mesh unavailable (QtQuick3D.Helpers missing?); the star falls back to flat faces");
      }
    }
    onLoaded: {
      item.faceWidth = Qt.binding(() => meshBank.faceSize.width);
      item.faceHeight = Qt.binding(() => meshBank.faceSize.height);
      item.tentDegrees = Qt.binding(() => meshBank.starTent);
    }
  }
  readonly property Geometry starMesh: starMeshLoader.status === Loader.Ready && starMeshLoader.item !== null && starMeshLoader.item !== undefined ? starMeshLoader.item.mesh : null

  // Point-star mesh (even counts 6+): one desktop folded over each star point.
  property bool starPointWarned: false
  Loader {
    id: starPointMeshLoader
    active: meshBank.starPointPanels && !meshBank.wallMode
    source: "StarPointMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !meshBank.starPointWarned) {
        meshBank.starPointWarned = true;
        console.warn("kube-effect: star point mesh unavailable (QtQuick3D.Helpers missing?); the star falls back to flat faces");
      }
    }
    onLoaded: {
      item.faceWidth = Qt.binding(() => meshBank.faceSize.width);
      item.faceHeight = Qt.binding(() => meshBank.faceSize.height);
      item.pointDegrees = Qt.binding(() => meshBank.starPointAngle);
    }
  }
  readonly property Geometry starPointMesh: starPointMeshLoader.status === Loader.Ready && starPointMeshLoader.item !== null && starPointMeshLoader.item !== undefined ? starPointMeshLoader.item.mesh : null
}
