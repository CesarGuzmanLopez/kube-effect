/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis seabed decoration: STATIC grass, rocks and corals from the seeded
// plan in atlantisFlora.js, with playback OFF (no clock, no sway, no XHR).

// A Repeater3D model change recreates every delegate, so the plan stays
// stable per (solid, seed); a per-delegate Timer spreads the .glb reads. The
// mirror rebuilds the same plan from the seed.

// qmllint: volume is the solid port; the declared base hides its
// geometry members (the flora pattern).
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisFlora.js" as Flora
import "../../scene/cube"
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: atlantisFlora

  // The solid this flora decorates.
  required property VolumePort volume

  // Decoration switch (AtlantisSeabedOn gates it: the flora dresses the sand).
  property bool floraOn: false
  // Seed for the deterministic rim layout.
  property int seed: 0
  // Mirror copy inputs: the reflection fades with the floor strength.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // One warning per view lifetime when the model module is missing.
  property bool modelWarned: false

  // Shared failure sink of every flora holder: one message per view lifetime.
  function noteModelFailure(reason) {
    if (atlantisFlora.modelWarned) {
      return;
    }
    atlantisFlora.modelWarned = true;
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: flora models unavailable: install assimp (optional dependency of qt6-quick3d). Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp6\". Log in again afterwards; the flora stays hidden until then.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the flora stays hidden");
    }
  }

  // Globe: the flora stands on the equatorial band disc (globeGeometry.js
  // owns the height and radius); every other shape uses the interior wall.
  readonly property bool sphere: volume.globeActive === true
  readonly property real seabedY: sphere ? GlobeGeo.globeBandY(volume.globeRadius) : -volume.wallHalfHeight + 2
  readonly property real inradius: sphere ? GlobeGeo.globeBandRadius(volume.globeRadius) * 0.92 : volume.wallRadius
  // Interior half height: the band edge on the sphere (the plants size from
  // it), the cap plane everywhere else.
  readonly property real halfY: sphere ? GlobeGeo.globeBandHalfHeight(volume.globeRadius, volume.globeCapShare) : volume.wallHalfHeight
  // Empty CORAL_PATHS keeps the coral repeater at zero nodes.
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

  // One static piece: the holder centres its bounds, so the node sits half
  // its height above the seabed and the base rests on the floor.
  Component {
    id: pieceDelegate
    Node {
      id: pieceRoot
      required property int index
      required property var modelData
      readonly property var piece: modelData !== undefined ? modelData : null
      readonly property bool hasPiece: pieceRoot.piece !== null && pieceRoot.piece !== undefined
      // Loaded holder (null until ready): position reads its bounds, so the
      // guards below stay null-safe.
      readonly property var floraModel: floraModelLoader.item !== null && floraModelLoader.item !== undefined ? floraModelLoader.item : null
      // Progressive appearance without touching the model: the delay grows
      // with the index so the .glb reads never land in one frame. The mirror
      // copy starts 400 ms later, so leader and copy never parse in the
      // same slot.
      property bool shown: false
      Timer {
        interval: pieceRoot.index * 40 + (atlantisFlora.mirrorCopy ? 400 : 0)
        running: atlantisFlora.floraOn
        onTriggered: {
          pieceRoot.shown = true;
          const plan = atlantisFlora.plan;
          const isCoral = pieceRoot.piece !== null && pieceRoot.piece.kind === "coral";
          const lastIndex = isCoral ? plan.corals.length - 1 : plan.pieces.length - 1;
          if (!atlantisFlora.mirrorCopy && pieceRoot.index === lastIndex && typeof effect !== "undefined" && effect !== null && typeof effect.logTiming === "function") // qmllint disable unqualified
            effect.logTiming(isCoral ? "flora-corals-shown" : "flora-pieces-shown"); // qmllint disable unqualified
        }
      }
      eulerRotation: Qt.vector3d(0, pieceRoot.hasPiece ? pieceRoot.piece.az : 0, 0)
      position: Qt.vector3d(pieceRoot.hasPiece ? pieceRoot.piece.x : 0, atlantisFlora.seabedY + (pieceRoot.hasPiece ? pieceRoot.piece.y : 0) + 0.5 + (pieceRoot.floraModel !== null && pieceRoot.floraModel.boundsValid ? pieceRoot.floraModel.yExtent / 2 : 0), pieceRoot.hasPiece ? pieceRoot.piece.z : 0)
      // Isolation: behind a Loader, a missing AssetUtils ends only this piece;
      // the rest of the scene keeps painting.
      Loader {
        id: floraModelLoader
        source: "../../scene/model/InteriorModel.qml"
        onStatusChanged: {
          if (status === Loader.Error && !atlantisFlora.modelWarned) {
            atlantisFlora.modelWarned = true;
            console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the flora stays hidden");
          }
        }
        onLoaded: {
          item.sceneParent = Qt.binding(() => pieceRoot);
          item.warningSink = Qt.binding(() => atlantisFlora);
          item.modelFile = Qt.binding(() => pieceRoot.shown && pieceRoot.hasPiece ? Qt.resolvedUrl("../../../" + pieceRoot.piece.path) : "");
          // Static pose: no clip, no byte read, no animation timer.
          item.playback = Qt.binding(() => false);
          item.spinActive = Qt.binding(() => false);
          item.mirrorCopy = Qt.binding(() => atlantisFlora.mirrorCopy);
          item.mirrorStrength = Qt.binding(() => atlantisFlora.mirrorStrength);
          item.fitHeight = Qt.binding(() => pieceRoot.hasPiece ? pieceRoot.piece.height : 0);
          item.fitWidth = Qt.binding(() => pieceRoot.hasPiece ? pieceRoot.piece.width : 0);
          item.fitDepth = Qt.binding(() => pieceRoot.hasPiece ? pieceRoot.piece.width : 0);
          item.tintColor = Qt.binding(() => pieceRoot.hasPiece ? pieceRoot.piece.tint : "#ffffff");
        }
      }
    }
  }

  // Grass + rocks: only rebuild() replaces the plan array, so the model and
  // its delegates are stable for the whole activation.
  Repeater3D {
    model: atlantisFlora.floraOn ? atlantisFlora.plan.pieces : []
    delegate: pieceDelegate
  }

  Repeater3D {
    model: atlantisFlora.floraOn && atlantisFlora.coralsOn ? atlantisFlora.plan.corals : []
    delegate: pieceDelegate
  }
}
