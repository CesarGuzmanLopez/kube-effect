/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Aquarium school fish: one simulated fish (mesh holder or sprite
// fallback). Single responsibility: the school view delegate. Simulation
// state arrives as the whole school object, the pattern Aquarium uses for
// its solid; the activation model (Repeater) stays in Aquarium.qml.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisConstants.js" as Atlantis

// qmllint: Loader.item is QObject at lint time; the loaded holders
// expose the bound members at runtime.
// qmllint disable missing-property

Node {
  id: fishRoot

  // --- inputs (bound by the Repeater site) -------------------------------
  required property int index
  property var school: null
  // Only the .glb read is staggered (delay grows with the index): the
  // delegate exists from the start, and piling loads into one frame
  // would block the compositor.
  property bool shown: false
  Timer {
    interval: fishRoot.index * 120
    running: fishRoot.school.active
    onTriggered: fishRoot.shown = true
  }
  readonly property var fish: fishRoot.school.fishState[index] !== undefined ? fishRoot.school.fishState[index] : null
  readonly property var entry: fishRoot.school.fishPool.length > 0 ? fishRoot.school.fishPool[index % fishRoot.school.fishPool.length] : null
  readonly property var variant: fish !== null ? fish.variant : ({
      height: 1,
      width: 1,
      length: 1
    })
  // Skinned meshes must never scale non-uniformly: the bones inherit
  // the scale and shear the skin, so they get one uniform factor.
  readonly property bool skinned: entry !== null && entry.skinned === true
  scale: skinned ? Qt.vector3d(variant.height, variant.height, variant.height) : Qt.vector3d(variant.length, 1, variant.width)
  // Isolation: behind a Loader, a missing QtQuick3D.AssetUtils ends
  // only this loader; the rest of the scene keeps painting.
  Loader {
    id: fishModelLoader
    source: "../../scene/model/InteriorModel.qml"
    // Low quality never loads the mesh at all.
    active: !fishRoot.school.lowQuality
    onStatusChanged: {
      if (status === Loader.Error && !fishRoot.school.modelWarned) {
        fishRoot.school.modelWarned = true;
        console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the school paints the sprite fish");
      }
    }
    onLoaded: {
      // Bindings, not assignments: the KCM and the schedule change the
      // clip and the gain while the fish swims.
      item.sceneParent = Qt.binding(() => fishRoot);
      item.warningSink = Qt.binding(() => fishRoot.school);
      item.modelFile = Qt.binding(() => fishRoot.shown && fishRoot.entry !== null ? Qt.resolvedUrl("../../../" + fishRoot.entry.path) : "");
      item.clipName = Qt.binding(() => fishRoot.school.clipNames[fishRoot.index] !== undefined ? fishRoot.school.clipNames[fishRoot.index] : (fishRoot.entry !== null && fishRoot.entry.clips !== undefined && fishRoot.entry.clips.length > 0 ? fishRoot.entry.clips[0] : ""));
      item.motionGain = Qt.binding(() => fishRoot.school.fishGains[fishRoot.index] !== undefined ? fishRoot.school.fishGains[fishRoot.index] : 1);
      item.playback = Qt.binding(() => fishRoot.entry !== null ? fishRoot.entry.static !== true : false);
      item.fitHeight = Qt.binding(() => fishRoot.school.budget() * fishRoot.variant.height);
      item.fitWidth = Qt.binding(() => fishRoot.school.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height);
      item.fitDepth = Qt.binding(() => fishRoot.school.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height);
      item.spinActive = Qt.binding(() => false);
      item.mirrorCopy = Qt.binding(() => false);
      item.phaseOffset = Qt.binding(() => fishRoot.school.fishState.length > 0 ? fishRoot.index / fishRoot.school.fishState.length : 0);
      fishRoot.school.register(fishRoot.index, fishRoot, fishModelLoader.item);
    }
    onItemChanged: fishRoot.school.register(fishRoot.index, fishRoot, fishModelLoader.item)
  }
  // Zero-dependency fallback: camera-facing sprite quad; the inverse
  // scale cancels the variant scale, so numbers are plain pixels. A
  // holder failing INSIDE asks for it through its own modelFailed flag.
  readonly property bool fallback: fishRoot.school.lowQuality || fishModelLoader.status === Loader.Error || (fishModelLoader.item !== null && fishModelLoader.item.modelFailed === true)
  readonly property real fbLength: fishRoot.school.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height
  Node {
    id: fallbackFish
    visible: fishRoot.fallback && fishRoot.shown
    scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(fishRoot.scale.x)), 1, 1 / Math.max(0.01, Math.abs(fishRoot.scale.z)))
    // 2D sprite: the quad always faces the camera, so the fish keeps its
    // size and never turns edge-on. The reflection draws the same quad
    // with mirrorSpriteEuler, so both schools show one picture.
    Model {
      source: "#Rectangle"
      pickable: false
      castsShadows: false
      receivesShadows: false
      eulerRotation: fishRoot.school.fishSpriteEuler
      scale: Qt.vector3d(fishRoot.fbLength / 100, fishRoot.fbLength / 100, 1)
      materials: fishRoot.school.fishSpriteMaterial(fishRoot.index)
    }
  }
  // Register the NODE regardless of the model: Boids writes positions
  // into it, and with LowQuality the loader callbacks never run.
  Component.onCompleted: fishRoot.school.register(fishRoot.index, fishRoot, fishModelLoader.item)
  Component.onDestruction: fishRoot.school.unregister(index, fishRoot)

  // Quaternion helper (pure maths; the pose composes yaw/pitch/roll).
  function axisAngle(x, y, z, deg) {
    const half = deg * Math.PI / 360;
    const s = Math.sin(half);
    return Qt.quaternion(Math.cos(half), x * s, y * s, z * s);
  }
}
