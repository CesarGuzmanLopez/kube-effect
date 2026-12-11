/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis seabed decoration: STATIC grass, rocks and corals from the seeded
// plan in atlantisFlora.js, with playback OFF (no clock, no sway, no XHR).

// A Repeater3D model change recreates every delegate, so the plan stays
// stable per (solid, seed) and a per-delegate Timer flips modelFile to
// spread the .glb reads. The mirror rebuilds the same plan; no follower.

// Corals ship three paths (brain, staghorn, table); an empty CORAL_PATHS
// keeps that repeater at zero nodes. bush1 stays unused: it reads as a
// terrestrial tree.

// qmllint: solid is Cube at runtime; the declared Node base hides its
// geometry members (the flora pattern).
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisFlora.js" as Flora
import "../../scene/model"

Node {
  id: atlantisFlora

  // The solid this flora decorates (read-only geometry source).
  required property Node solid

  // Decoration switch (AtlantisSeabedOn gates it: the flora dresses the sand).
  property bool floraOn: false
  // Seed for the deterministic rim layout.
  property int seed: 0
  // Mirror copy inputs: the reflection fades with the floor strength.
  property bool mirrorCopy: false
  property real mirrorStrength: 1

  readonly property real seabedY: -solid.faceSize.height / 2 + 2
  readonly property real inradius: solid.cylinderActive === true ? solid.cylinderRadius : solid.faceDistance
  readonly property real halfY: solid.faceSize.height / 2
  // Empty coral list -> the coral repeater paints nothing.
  readonly property bool coralsOn: Flora.CORAL_PATHS.length > 0

  // Seeded plan: grass + rocks (+ corals when their list is filled).
  property var plan: ({
      pieces: [],
      corals: []
    })

  function rebuild() {
    if (!atlantisFlora.floraOn || !(atlantisFlora.inradius > 0) || !(atlantisFlora.halfY > 0)) {
      atlantisFlora.plan = {
        pieces: [],
        corals: []
      };
      return;
    }
    atlantisFlora.plan = Flora.floraPlan(atlantisFlora.seed, atlantisFlora.inradius, atlantisFlora.halfY);
  }
  onFloraOnChanged: rebuild()
  onSeedChanged: rebuild()
  onInradiusChanged: rebuild()
  onHalfYChanged: rebuild()
  Component.onCompleted: rebuild()

  // One static piece: the holder centres bounds, so the node sits half its
  // height above the seabed and the base rests exactly on the floor.
  Component {
    id: pieceDelegate
    Node {
      id: pieceRoot
      required property int index
      required property var modelData
      readonly property var piece: modelData !== undefined ? modelData : null
      readonly property bool hasPiece: pieceRoot.piece !== null && pieceRoot.piece !== undefined
      // Progressive appearance without touching the model: the delay grows
      // with the index so the .glb reads do not all land in one frame.
      property bool shown: false
      Timer {
        interval: pieceRoot.index * 80
        running: atlantisFlora.floraOn
        onTriggered: pieceRoot.shown = true
      }
      eulerRotation: Qt.vector3d(0, pieceRoot.hasPiece ? pieceRoot.piece.az : 0, 0)
      position: Qt.vector3d(pieceRoot.hasPiece ? pieceRoot.piece.x : 0, atlantisFlora.seabedY + (pieceRoot.hasPiece ? pieceRoot.piece.y : 0) + 0.5 + (floraModel.boundsValid ? floraModel.yExtent / 2 : 0), pieceRoot.hasPiece ? pieceRoot.piece.z : 0)
      InteriorModel {
        id: floraModel
        sceneParent: pieceRoot
        modelFile: pieceRoot.shown && pieceRoot.hasPiece ? Qt.resolvedUrl("../../../" + pieceRoot.piece.path) : ""
        // Static pose: no clip, no byte read, no animation timer.
        playback: false
        spinActive: false
        mirrorCopy: atlantisFlora.mirrorCopy
        mirrorStrength: atlantisFlora.mirrorStrength
        fitHeight: pieceRoot.hasPiece ? pieceRoot.piece.height : 0
        fitWidth: pieceRoot.hasPiece ? pieceRoot.piece.width : 0
        fitDepth: pieceRoot.hasPiece ? pieceRoot.piece.width : 0
        tintColor: pieceRoot.hasPiece ? pieceRoot.piece.tint : "#ffffff"
      }
    }
  }

  // Grass + rocks: the plan array is replaced only by rebuild(), so the model
  // and its delegates are stable for the whole activation.
  Repeater3D {
    model: atlantisFlora.floraOn ? atlantisFlora.plan.pieces : []
    delegate: pieceDelegate
  }

  Repeater3D {
    model: atlantisFlora.floraOn && atlantisFlora.coralsOn ? atlantisFlora.plan.corals : []
    delegate: pieceDelegate
  }
}
