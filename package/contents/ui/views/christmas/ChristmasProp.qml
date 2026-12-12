/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Christmas prop: one planned piece (position) plus its static model holder.
// Single responsibility: the prop view delegate. The snow globe (knobs, plan,
// fade) arrives as a whole object; model index and piece come from the
// Repeater.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

// qmllint: Loader.item is QObject at lint time; the loaded holders
// expose the bound members at runtime.
// qmllint disable missing-property

Node {
  id: prop

  // --- inputs (bound by the Repeater sites) --------------------------------
  required property int index
  required property var modelData
  property var globe: null

  readonly property var piece: modelData
  // Progressive appearance: the delay grows with the index so the .glb
  // reads do not all land in one frame (the flora pattern).
  property bool shown: false
  Timer {
    interval: prop.index * 80
    running: prop.globe.active
    onTriggered: prop.shown = true
  }
  // The plan stores the CENTRE (floor + height/2), but contain-fit may be
  // capped by width or depth, so the model rises by half its fitted
  // yExtent and stands on the floor.
  position: Qt.vector3d(prop.piece !== null ? prop.piece.x : 0, prop.piece !== null ? prop.piece.y - prop.piece.height / 2 : 0, prop.piece !== null ? prop.piece.z : 0)
  eulerRotation: Qt.vector3d(0, prop.piece !== null ? prop.piece.az : 0, 0)
  // InteriorModel is a zero-size Item (a Loader only loads Item-based
  // components), so the vertical offset lives on this pivot Node.
  Node {
    id: propPivot
    position: Qt.vector3d(0, propModelLoader.item !== null && propModelLoader.item.yExtent > 0 ? propModelLoader.item.yExtent / 2 : (prop.piece !== null ? prop.piece.height / 2 : 0), 0)
    // ISOLATION: InteriorModel.qml imports QtQuick3D.AssetUtils. Behind a
    // Loader a missing module ends ONLY the props; the snow ground, the
    // lights, the snowfall and the cube keep painting.
    Loader {
      id: propModelLoader
      source: "../../scene/model/InteriorModel.qml"
      onStatusChanged: {
        if (status === Loader.Error && !prop.globe.modelWarned) {
          prop.globe.modelWarned = true;
          console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow-globe props stay hidden");
        }
      }
      onLoaded: {
        item.sceneParent = Qt.binding(() => propPivot);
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
