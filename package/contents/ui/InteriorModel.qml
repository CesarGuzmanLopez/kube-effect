/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// User-file interior model (ADR-029): the ONLY import of
// QtQuick3D.AssetUtils in the package. Interior.qml reaches this holder
// through a Loader source URL (ADR-022 isolation): without the module just
// that Loader fails, the cube and every other interior source keep painting.
// The file loads AS-IS — no balsam, no compiling, no downloads; glb/gltf
// uncompressed and obj only (the runtime loader reads nothing else).
// Zero-size Item root (a Loader only loads Item-based components); the
// pivot Node hangs into the 3D scene through Object3D.parent, which is
// allowed to differ from the QObject parent (documented).

import QtQuick
import QtQuick3D
import QtQuick3D.AssetUtils

Item {
  id: holder

  visible: false
  width: 0
  height: 0

  // Scene node this model decorates (the Interior block).
  property Node sceneParent: null
  // Filtered local file (Constants.modelSource output).
  property url modelFile: ""
  // Target post-fit height in px: 60 % of the inner height times ModelScale.
  property real fitHeight: 0
  // View-frame pose (identity while the object belongs to the solid).
  property quaternion poseRotation: Qt.quaternion(1, 0, 0, 0)
  // Self-rotation (ADR-030 amended: spin rides every source, not just the
  // factory shapes): owns an inner node so it never fights poseRotation.
  property bool spinActive: false

  // RuntimeLoader bounds exist only after the first render: an invalid
  // size keeps the node invisible (no half-scaled model flashing).
  readonly property bool boundsValid: loader.status === RuntimeLoader.Success && loader.bounds.size.y > 0 && holder.fitHeight > 0
  readonly property real fitScale: boundsValid ? holder.fitHeight / Math.max(0.000001, loader.bounds.size.y) : 0
  // Post-fit extents (px): Interior subtracts them from the anchor inset.
  readonly property real xExtent: boundsValid ? fitScale * loader.bounds.size.x : 0
  readonly property real yExtent: boundsValid ? fitHeight : 0

  // Warn ONCE per load attempt: the user sees why a Draco-compressed .glb
  // never appears without digging through the journal.
  property bool warned: false
  onModelFileChanged: holder.warned = false
  Connections {
    target: loader
    function onStatusChanged() {
      if (loader.status === RuntimeLoader.Error && !holder.warned) {
        holder.warned = true;
        console.warn("kube-effect: interior model failed (" + loader.errorString + "); the interior stays empty");
      }
    }
  }

  Node {
    id: pivot
    // Object3D.parent: scene parent, independent of the QObject parent.
    parent: holder.sceneParent
    visible: holder.boundsValid
    scale: holder.fitScale
    rotation: holder.poseRotation
    SpinNode {
      id: spinNode
      spinning: holder.spinActive && holder.boundsValid
      // Centered on the pivot: bounds.position is the model's center in the
      // loader's own axes, so the negation runs through the same scale as
      // the geometry and the center lands exactly on the spin axis.
      RuntimeLoader {
        id: loader
        source: holder.modelFile
        position: Qt.vector3d(holder.boundsValid ? -loader.bounds.position.x : 0, holder.boundsValid ? -loader.bounds.position.y : 0, holder.boundsValid ? -loader.bounds.position.z : 0)
      }
    }
  }
}
