/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis seabed decoration: STATIC grass and rocks planted on the floor.
//
// Every piece is a plain declarative Repeater3D delegate over the seeded plan,
// with playback OFF (no animation clock, no sway, no XHR read): it rests on
// the seabed and never moves. The plan array is stable for a given
// solid/seed, so the model never changes and Qt creates each delegate once.
// The .glb read is the expensive part, so a per-delegate Timer flips modelFile
// from empty to the real URL after a short growing delay instead of growing
// the model (a Repeater3D model change destroys and recreates every
// delegate). That also means the floor-mirror copy can rebuild the SAME
// seeded plan from the SAME solid/seed, so no follower wiring is needed.
//
// Corals: CORAL_PATHS is empty today, so the second Repeater3D gets an empty
// model and paints nothing (no errors). Filling the list in atlantisFlora.js
// turns the corals on with no other change.
//
// bush1/flower/mushroom are deliberately absent: bush1 reads as a terrestrial
// tree and the remaining pieces belong to the removed sway round.

import QtQuick
import QtQuick3D

import "atlantisFlora.js" as Flora

// qmllint: solid is Cube at runtime; the declared Node base hides its
// geometry members (the flora pattern).
// qmllint disable missing-property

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

  // Seabed plane and inscribed radius, read fresh from the solid.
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
      // Progressive appearance WITHOUT touching the Repeater3D model: the
      // delegate is created once and only the .glb read is delayed, so Qt
      // never destroys/recreates the piece (a model change resets them all).
      // The delay grows with the index on purpose: a cap would land the
      // remaining loads in one frame, the block the stagger exists to avoid.
      property bool shown: false
      Timer {
        interval: index * 80
        running: atlantisFlora.floraOn
        onTriggered: pieceRoot.shown = true
      }
      eulerRotation: Qt.vector3d(0, pieceRoot.hasPiece ? pieceRoot.piece.az : 0, 0)
      position: Qt.vector3d(pieceRoot.hasPiece ? pieceRoot.piece.x : 0, atlantisFlora.seabedY + (pieceRoot.hasPiece ? pieceRoot.piece.y : 0) + 0.5 + (floraModel.boundsValid ? floraModel.yExtent / 2 : 0), pieceRoot.hasPiece ? pieceRoot.piece.z : 0)
      InteriorModel {
        id: floraModel
        sceneParent: pieceRoot
        modelFile: pieceRoot.shown && pieceRoot.hasPiece ? Qt.resolvedUrl("../" + pieceRoot.piece.path) : ""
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

  // Corals: an empty CORAL_PATHS list keeps this model empty (zero nodes).
  Repeater3D {
    model: atlantisFlora.floraOn && atlantisFlora.coralsOn ? atlantisFlora.plan.corals : []
    delegate: pieceDelegate
  }
}
