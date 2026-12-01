/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// User-file interior model: the ONLY import of
// QtQuick3D.AssetUtils in the package. Interior.qml reaches this holder
// through a Loader source URL (isolation): without the module just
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
  // Self-rotation (spin rides every source, not just the factory
  // shapes): owns an inner node so it never fights poseRotation.
  property bool spinActive: false
  // Mirror phase: the copy reads the original's live angle (SpinNode.copyAngle).
  property real spinCopyAngle: -1
  // Live spin angle (Interior.spinAngle reads the active source's angle).
  readonly property real spinAngle: spinNode.eulerRotation.y

  // RuntimeLoader bounds exist only after the first render: an invalid
  // size keeps the node invisible (no half-scaled model flashing).
  // QQuick3DBounds3 exposes minimum/maximum; size and center derive from them.
  readonly property vector3d boundsSize: Qt.vector3d(loader.bounds.maximum.x - loader.bounds.minimum.x, loader.bounds.maximum.y - loader.bounds.minimum.y, loader.bounds.maximum.z - loader.bounds.minimum.z)
  readonly property vector3d boundsCenter: Qt.vector3d((loader.bounds.maximum.x + loader.bounds.minimum.x) * 0.5, (loader.bounds.maximum.y + loader.bounds.minimum.y) * 0.5, (loader.bounds.maximum.z + loader.bounds.minimum.z) * 0.5)
  readonly property bool boundsValid: loader.status === RuntimeLoader.Success && boundsSize.y > 0 && holder.fitHeight > 0
  readonly property real fitScale: boundsValid ? holder.fitHeight / Math.max(0.000001, boundsSize.y) : 0
  // Post-fit extents (px): Interior subtracts them from the anchor inset.
  readonly property real xExtent: boundsValid ? fitScale * boundsSize.x : 0
  readonly property real yExtent: boundsValid ? fitHeight : 0

  // Warn ONCE per load attempt: a broken or Draco-compressed .glb is
  // visible in the journal without extra digging.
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
    scale: holder.fitScale // qmllint disable incompatible-type
    rotation: holder.poseRotation
    SpinNode {
      id: spinNode
      spinning: holder.spinActive && holder.boundsValid
      copyAngle: holder.spinCopyAngle
      // Centered on the pivot: boundsCenter is the model's center in the
      // loader's own axes, so the negation runs through the same scale as
      // the geometry and the center lands exactly on the spin axis.
      RuntimeLoader {
        id: loader
        source: holder.modelFile
        position: Qt.vector3d(holder.boundsValid ? -holder.boundsCenter.x : 0, holder.boundsValid ? -holder.boundsCenter.y : 0, holder.boundsValid ? -holder.boundsCenter.z : 0)
      }
    }
  }
}
