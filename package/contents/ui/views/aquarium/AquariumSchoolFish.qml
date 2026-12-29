/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Aquarium school fish: one simulated fish (mesh holder or sprite fallback).
// Simulation state arrives as the whole school object; the activation
// Repeater stays in Aquarium.qml.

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
  // Only the .glb read is staggered (index * 60 ms): the delegate exists
  // from the start and the loads never pile into one frame.
  property bool shown: false
  Timer {
    interval: fishRoot.index * 60
    running: fishRoot.school.active
    onTriggered: {
      fishRoot.shown = true;
      if (fishRoot.index === fishRoot.school.fishState.length - 1 && typeof effect !== "undefined" && effect !== null && typeof effect.logTiming === "function") // qmllint disable unqualified
        effect.logTiming("fish-all-shown"); // qmllint disable unqualified
    }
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
    // Low quality (requested or failed) never loads the mesh at all.
    active: !fishRoot.school.lowQualityEffective
    onStatusChanged: {
      // The sink defers the flip: the gate would deactivate this very Loader
      // from inside its own status handler.
      if (status === Loader.Error) {
        fishRoot.school.failureSink.noteModelUnavailable();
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
  // Zero-dependency fallback: camera-facing sprite quad; the inverse scale
  // cancels the variant scale, so numbers are plain pixels. A holder failing
  // inside asks for it through its own modelFailed flag.
  readonly property bool fallback: fishRoot.school.lowQualityEffective || fishModelLoader.status === Loader.Error || (fishModelLoader.item !== null && fishModelLoader.item.modelFailed === true)
  readonly property real fbLength: fishRoot.school.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height
  Node {
    visible: fishRoot.fallback && fishRoot.shown
    scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(fishRoot.scale.x)), 1 / Math.max(0.01, Math.abs(fishRoot.scale.y)), 1 / Math.max(0.01, Math.abs(fishRoot.scale.z)))
    // Always camera-facing: the quad cancels the fish rotation and keeps its
    // size, never turning edge-on; the reflection draws the same quad with
    // the mirrored normal.
    Model {
      source: "#Rectangle"
      pickable: false
      castsShadows: false
      receivesShadows: false
      eulerRotation: fishRoot.school.spriteEuler(fishRoot.rotation, false)
      scale: Qt.vector3d(fishRoot.fbLength / 100, fishRoot.fbLength / 100, 1)
      materials: fishRoot.school.fishSpriteMaterial(fishRoot.index)
    }
  }
  // Register the NODE regardless of the model: Boids writes positions
  // into it, and with LowQuality the loader callbacks never run.
  Component.onCompleted: fishRoot.school.register(fishRoot.index, fishRoot, fishModelLoader.item)
  Component.onDestruction: fishRoot.school.unregister(index, fishRoot)
}
