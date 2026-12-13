/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Christmas prop delegate: one planned piece plus its static model holder.
// The globe arrives as one object; index and piece come from the Repeater.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

// qmllint: Loader.item is QObject at lint time; the holders expose these
// members at runtime.
// qmllint disable missing-property

Node {
  id: prop

  // --- inputs (bound by the Repeater) ---
  required property int index
  required property var modelData
  property var globe: null

  readonly property var piece: modelData
  // Staggered .glb reads: the delay grows with the index.
  property bool shown: false
  Timer {
    interval: prop.index * 80
    running: prop.globe.active
    onTriggered: prop.shown = true
  }
  // The plan stores the CENTRE (floor + height/2); the pivot lifts the model by
  // half its fitted yExtent so it stands on the floor.
  position: Qt.vector3d(prop.piece !== null ? prop.piece.x : 0, prop.piece !== null ? prop.piece.y - prop.piece.height / 2 : 0, prop.piece !== null ? prop.piece.z : 0)
  eulerRotation: Qt.vector3d(0, prop.piece !== null ? prop.piece.az : 0, 0)
  // InteriorModel is a zero-size Item, so the offset lives on this pivot.
  Node {
    id: propPivot
    position: Qt.vector3d(0, propModelLoader.item !== null && propModelLoader.item.yExtent > 0 ? propModelLoader.item.yExtent / 2 : (prop.piece !== null ? prop.piece.height / 2 : 0), 0)
    // Behind a Loader, a missing AssetUtils module ends only the props.
    Loader {
      id: propModelLoader
      source: "../../scene/model/InteriorModel.qml"
      onStatusChanged: {
        if (status === Loader.Error && !prop.globe.modelWarned) {
          // The scene defers the flip: doing it here would empty the
          // Repeater3D models and delete this delegate mid-handler.
          prop.globe.noteModelUnavailable();
          console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow globe switches to simple prop meshes");
        }
      }
      onLoaded: {
        item.sceneParent = Qt.binding(() => propPivot);
        // A failed load (assimp missing, undecodable file) reaches the globe:
        // it flips to the simple meshes instead of an empty snow globe.
        item.warningSink = Qt.binding(() => prop.globe);
        item.modelFile = Qt.binding(() => prop.shown && prop.piece !== null ? Qt.resolvedUrl("../../../" + prop.piece.path) : "");
        item.playback = Qt.binding(() => false);
        item.spinActive = Qt.binding(() => false);
        item.fitHeight = Qt.binding(() => prop.piece !== null ? prop.piece.height : 0);
        item.fitWidth = Qt.binding(() => prop.piece !== null ? prop.piece.height * 1.6 : 0);
        item.fitDepth = Qt.binding(() => prop.piece !== null ? prop.piece.height * 1.6 : 0);
        item.mirrorCopy = Qt.binding(() => prop.globe.mirrorCopy);
        item.mirrorStrength = Qt.binding(() => prop.globe.fade);
      }
    }
  }
}
