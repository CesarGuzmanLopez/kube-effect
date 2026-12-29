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

// qmllint: school/leader are runtime QML owners; their members resolve
// dynamically through the wrapper.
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
      position: leaderNode !== null ? leaderNode.position : Qt.vector3d(0, 0, 0)
      rotation: leaderNode !== null ? leaderNode.rotation : Qt.quaternion(1, 0, 0, 0)
      // FloorMirror's node (scale 1,-1,1 at 2*planeY) is the reflection
      // itself: copy the leader's scale verbatim, never a second Y flip.
      scale: leaderNode !== null ? leaderNode.scale : Qt.vector3d(1, 1, 1)
      // No Loader here on purpose: the reflection draws billboard sprites
      // (below) instead of re-parsing each leader .glb into a second
      // RuntimeLoader subtree. The copy fades with the floor strength, so a
      // quad reads the same and saves one mesh parse + material set per
      // fish per opening.
      readonly property var leaderFish: mirror.leader !== null && mirror.leader !== undefined && mirror.leader.fishState[index] !== undefined ? mirror.leader.fishState[index] : null
      readonly property var variant: leaderFish !== null ? leaderFish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // Same size as the leader quad (the contain-fit box is the body).
      readonly property real fbLength: mirror.school.budget() * Atlantis.FISH_BODY_ASPECT * variant.height
      Node {
        // Shows exactly when the leader fish shows (mesh or sprite), never
        // ahead of it.
        visible: mirrorRoot.leaderNode !== null && mirrorRoot.leaderNode.shown === true
        scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(mirrorRoot.scale.x)), 1 / Math.max(0.01, Math.abs(mirrorRoot.scale.y)), 1 / Math.max(0.01, Math.abs(mirrorRoot.scale.z)))
        // Billboarded for the flipped frame (mirrored normal), faded
        // through the shared sprite materials (mirrorStrength).
        Model {
          source: "#Rectangle"
          pickable: false
          castsShadows: false
          receivesShadows: false
          eulerRotation: mirror.school.spriteEuler(mirrorRoot.rotation, true)
          scale: Qt.vector3d(mirrorRoot.fbLength / 100, mirrorRoot.fbLength / 100, 1)
          materials: mirror.school.fishSpriteMaterial(mirrorRoot.index)
        }
      }
      Component.onCompleted: mirror.school.register(index, mirrorRoot, null)
      Component.onDestruction: mirror.school.unregister(index, mirrorRoot)
    }
  }
}
