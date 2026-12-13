/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Interior model branch: user .glb holder plus the preset torus. Single
// responsibility: the Model source nodes. Every value arrives resolved
// (the controller stays in Interior.qml); the loader item and the preset
// spin angle expose outward for placement, spin readout and the tick.

import QtQuick
import QtQuick3D

import "../../scene/debug"

// qmllint: Loader.item is QObject at lint time; the loaded holders
// expose the bound members at runtime (same pattern as Interior.qml).
// qmllint disable missing-property

Node {
  id: modelBranch

  // --- inputs (resolved; bound by Interior.qml) -------------------------
  property bool modelActive: false
  property bool screenVisible: true
  property Node sceneParent: null
  property string modelSource: ""
  property int modelClip: 0
  property real fitHeight: 1
  property real fitWidth: 1
  property real fitDepth: 1
  property quaternion cameraRotation: Qt.quaternion(1, 0, 0, 0)
  property bool viewFrame: true
  property bool spin: false
  property real spinCopyAngle: -1
  property bool playback: true
  property bool mirrorCopy: false
  property real mirrorOpacity: 1
  property bool presetActive: false
  property real unitScale: 1
  property Material presetMaterial: null

  // --- outputs -----------------------------------------------------------
  readonly property var loaderItem: modelLoader.status === Loader.Ready ? modelLoader.item : null
  readonly property real spinY: shapeSpin.eulerRotation.y

  // --- user model ----------------------------------------------------------
  property bool modelWarned: false
  function noteModelFailure(reason) {
    if (modelBranch.modelWarned) {
      return;
    }
    modelBranch.modelWarned = true;
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read: install assimp (optional dependency of qt6-quick3d): Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp5\"; otherwise use LowQuality or a sprite source.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the interior stays empty");
    }
  }

  // User file model: the holder hangs its Node subtree into the scene
  // through Object3D.parent. Loader.Ready can hand a transient null item
  // (guard); zero extents keep the anchors centered until bounds are valid.
  Loader {
    id: modelLoader
    // Hidden outputs load no model (screenVisible follows ScreenView's gate).
    active: modelBranch.modelActive && modelBranch.screenVisible
    source: "../../scene/model/InteriorModel.qml"
    onLoaded: {
      item.sceneParent = Qt.binding(() => modelBranch.sceneParent);
      item.warningSink = Qt.binding(() => modelBranch);
      item.modelFile = Qt.binding(() => modelBranch.modelSource);
      item.clip = Qt.binding(() => modelBranch.modelClip);
      item.fitHeight = Qt.binding(() => modelBranch.fitHeight);
      // Contain-fit limits: width/depth are the inner wall span (the
      // imageFitSize maxW convention); the mirror copy reads the SAME solid,
      // so it gets the SAME limits and the SAME fit.
      item.fitWidth = Qt.binding(() => modelBranch.fitWidth);
      item.fitDepth = Qt.binding(() => modelBranch.fitDepth);
      item.poseRotation = Qt.binding(() => modelBranch.viewFrame ? modelBranch.cameraRotation : Qt.quaternion(1, 0, 0, 0));
      item.spinActive = Qt.binding(() => modelBranch.spin);
      item.spinCopyAngle = Qt.binding(() => modelBranch.spinCopyAngle);
      item.playback = Qt.binding(() => modelBranch.playback);
      item.mirrorCopy = Qt.binding(() => modelBranch.mirrorCopy);
      item.mirrorStrength = Qt.binding(() => modelBranch.mirrorOpacity);
    }
  }

  // Preset: the ONE built-in shape, the torus (Helpers geometry behind a
  // Loader, #Cube fallback with a single warn).
  Node {
    id: shapePivot
    // View frame pose: the shape keeps the camera's orientation, so it
    // stands visually still while the cube turns behind it.
    rotation: modelBranch.viewFrame ? modelBranch.cameraRotation : Qt.quaternion(1, 0, 0, 0)
    visible: modelBranch.presetActive
    // The spin lives in a SpinNode: a rotation binding on the same node
    // wins over the animation, so the spin needs an unbound node. Torus
    // bookkeeping sits here; Loader.Ready can hand a transient null item.
    readonly property var torusGeometry: torusLoader.status === Loader.Ready && torusLoader.item !== null ? torusLoader.item.mesh : null
    property bool torusWarned: false
    // The mesh holder is an Item (Loaders only load Items) so it lives
    // OUTSIDE the SpinNode's Node list. Helpers is isolated behind this
    // Loader: without it the torus falls back to #Cube with a single warn.
    Loader {
      id: torusLoader
      // Hidden outputs load no Helpers geometry either.
      active: modelBranch.presetActive && modelBranch.screenVisible
      source: "InteriorTorus.qml"
      // radius/tubeRadius keep the authored 40/10 defaults (100-unit span).
      onStatusChanged: {
        // Distinguish a broken holder from missing Helpers (one warn guard).
        if (status === Loader.Error && !shapePivot.torusWarned) {
          shapePivot.torusWarned = true;
          console.warn("kube-effect: torus mesh unavailable (QtQuick3D.Helpers missing or InteriorTorus.qml broken?); the torus preset falls back to a cube (status=" + status + ")");
        }
      }
    }
    SpinNode {
      id: shapeSpin
      spinning: modelBranch.presetActive && modelBranch.spin
      copyAngle: modelBranch.spinCopyAngle
      // The authored ring lies on XZ, so it stands up with a 90 deg X
      // rotation. pickable false: clicks stay with the faces, never the
      // decoration.
      Model {
        source: shapePivot.torusGeometry === null ? "#Cube" : ""
        geometry: shapePivot.torusGeometry
        eulerRotation: Qt.vector3d(90, 0, 0)
        scale: Qt.vector3d(modelBranch.unitScale, modelBranch.unitScale, modelBranch.unitScale)
        pickable: false
        materials: modelBranch.presetMaterial
      }
    }
  }
}
