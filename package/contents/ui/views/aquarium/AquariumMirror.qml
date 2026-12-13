/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Aquarium mirror: bindings only, the reflected school copies the leader
// transforms (no second Boids, no second file read). The school (knobs,
// registry, materials) and the leader (transforms, models) arrive as whole
// objects; Qt owns the delegates.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisConstants.js" as Atlantis

// qmllint: Loader.item is QObject at lint time; the loaded holders
// expose the bound members at runtime.
// qmllint disable missing-property

Node {
  id: mirror

  // --- inputs (bound by Aquarium.qml) ----------------------------------
  property var school: null
  property var leader: null

  Repeater3D {
    model: mirror.school.active && mirror.school.following && mirror.leader !== null && mirror.leader !== undefined ? mirror.leader.fishState.length : 0
    delegate: Node {
      id: mirrorRoot
      required property int index
      readonly property var leaderNode: mirror.leader !== null && mirror.leader !== undefined && mirror.leader.sceneNodes[index] !== undefined ? mirror.leader.sceneNodes[index] : null
      readonly property var leaderModel: mirror.leader !== null && mirror.leader !== undefined && mirror.leader.fishModels[index] !== undefined ? mirror.leader.fishModels[index] : null
      position: leaderNode !== null ? leaderNode.position : Qt.vector3d(0, 0, 0)
      rotation: leaderNode !== null ? leaderNode.rotation : Qt.quaternion(1, 0, 0, 0)
      // FloorMirror's node (scale 1,-1,1 at 2*planeY) is the reflection
      // itself: copy the leader's scale verbatim, a second Y flip here would
      // cancel it and the reflected school would swim upright.
      scale: leaderNode !== null ? leaderNode.scale : Qt.vector3d(1, 1, 1)
      // One Loader per reflected fish, parsed only while the leader draws
      // a real model: a copy never loads behind a leader fallback.
      Loader {
        id: mirrorModelLoader
        source: "../../scene/model/InteriorModel.qml"
        active: !mirror.school.lowQualityEffective && !mirrorRoot.fallback && mirrorRoot.leaderModelNow !== null
        onLoaded: {
          item.sceneParent = Qt.binding(() => mirrorRoot);
          // One journal line per activation: the reflection reports through
          // the leader's gate, never a second time for the same library.
          item.warningSink = Qt.binding(() => mirror.leader !== null && mirror.leader !== undefined ? mirror.leader : mirror.school);
          item.modelFile = Qt.binding(() => mirrorRoot.leaderModel !== null && mirrorRoot.leaderModel !== undefined ? mirrorRoot.leaderModel.modelFile : "");
          item.playback = Qt.binding(() => false);
          item.mirrorCopy = Qt.binding(() => true);
          item.mirrorStrength = Qt.binding(() => mirror.school !== null ? mirror.school.mirrorStrength : 1);
          item.fitHeight = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitHeight : 0);
          item.fitWidth = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitWidth : 0);
          item.fitDepth = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitDepth : 0);
          item.spinActive = Qt.binding(() => false);
          mirror.school.register(mirrorRoot.index, mirrorRoot, mirrorModelLoader.item);
        }
        onItemChanged: mirror.school.register(mirrorRoot.index, mirrorRoot, mirrorModelLoader.item)
      }
      // The reflection draws the same fallback, or the mirror shows an
      // empty tank while the leader swims.
      readonly property var leaderFish: mirror.leader !== null && mirror.leader !== undefined && mirror.leader.fishState[index] !== undefined ? mirror.leader.fishState[index] : null
      readonly property var variant: leaderFish !== null ? leaderFish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // Copies the leader delegate's own state, never the quality knobs: the
      // sprite shows only where the leader shows AND falls back.
      readonly property var leaderModelNow: mirror.leader !== null && mirror.leader !== undefined && mirror.leader.fishModels[index] !== undefined ? mirror.leader.fishModels[index] : null
      readonly property bool fallback: leaderNode !== null && leaderNode.fallback === true && leaderNode.shown === true
      // Same size as the leader quad (the contain-fit box is the body).
      readonly property real fbLength: mirror.school.budget() * Atlantis.FISH_BODY_ASPECT * variant.height
      Node {
        visible: mirrorRoot.fallback
        scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(mirrorRoot.scale.x)), 1, 1 / Math.max(0.01, Math.abs(mirrorRoot.scale.z)))
        // Billboarded for the flipped frame (mirrorSpriteEuler), faded
        // through the shared sprite materials (mirrorStrength).
        Model {
          source: "#Rectangle"
          pickable: false
          castsShadows: false
          receivesShadows: false
          eulerRotation: mirror.school.mirrorSpriteEuler
          scale: Qt.vector3d(mirrorRoot.fbLength / 100, mirrorRoot.fbLength / 100, 1)
          materials: mirror.school.fishSpriteMaterial(mirrorRoot.index)
        }
      }
      Component.onCompleted: mirror.school.register(index, mirrorRoot, mirrorModelLoader.item)
      Component.onDestruction: mirror.school.unregister(index, mirrorRoot)
    }
  }
}
