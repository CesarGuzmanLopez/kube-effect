/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Christmas snow globe: tree, star, pines, gifts, optional snowman and Santa,
// lights and snow ground. Every prop is a static InteriorModel (playback off)
// placed by the seeded christmasPlan.js.

// qmllint: volume is the solid port and the loader items are
// concrete holders, so these reads sit behind base types.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../scene/cube"
import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../domain/christmas/christmasPlan.js" as Plan
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: scene

  required property VolumePort volume
  property bool active: false
  property int seed: 0
  property int trees: Christmas.DEFAULT_CHRISTMAS_TREES
  property int gifts: Christmas.DEFAULT_CHRISTMAS_GIFTS
  property bool snowmanOn: Christmas.DEFAULT_CHRISTMAS_SNOWMAN
  property bool santaOn: Christmas.DEFAULT_CHRISTMAS_SANTA
  property bool lightsOn: Christmas.DEFAULT_CHRISTMAS_LIGHTS
  property bool groundOn: Christmas.DEFAULT_CHRISTMAS_GROUND
  // Snow density 0..100; fast-spin disturbance (0..1) shakes the globe.
  property int snowDensity: Christmas.DEFAULT_CHRISTMAS_SNOW
  property real disturbance: 0
  // ChristmasLightMode resolved (0 steady, 1 blink, 2 chase, 3 twinkle).
  property int lightMode: Christmas.DEFAULT_CHRISTMAS_LIGHT_MODE
  // LowQuality swaps the .glb props for Qt's own meshes.
  property bool lowQuality: false
  // Journal gate: one message per failure kind, not per prop.
  property bool modelWarned: false
  // One-way failure gate (sticky per activation): a .glb that cannot load
  // paints the simple meshes. noteModelFailure sets it one turn later, since
  // it runs inside the holder's own handler; a Loader that never produced an
  // item flips it at once.
  property bool modelFailed: false
  // Mirror copy: the reflection is a faded copy; the leader stays opaque.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  readonly property real fade: Constants.clamp01(scene.mirrorStrength)
  // Prop variant: the requested LowQuality (no .glb attempt) OR a failed load
  // (assimp missing, undecodable file) paints the simple meshes.
  readonly property bool lowQualityEffective: Constants.lowQualityEffective(scene.lowQuality, scene.modelFailed)
  // Holder failure sink: one journal message per activation.
  function noteModelFailure(reason) {
    if (scene.modelWarned) {
      return;
    }
    scene.modelWarned = true;
    failureGate.restart();
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read (assimp missing?): the snow globe switches to simple prop meshes. Install assimp (optional dependency of qt6-quick3d), then log in again");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the snow globe switches to simple prop meshes");
    }
  }
  // A prop (or the central Loader) that never produced an item asks for the
  // simple meshes. It must NOT flip the gate itself: the gate empties the
  // Repeater3D models, and shrinking a repeater deletes its delegates, i.e.
  // the Loader whose statusChanged is on the stack. One journal line per
  // activation (modelWarned) and the flip lands on the next turn.
  function noteModelUnavailable() {
    if (scene.modelWarned) {
      return;
    }
    scene.modelWarned = true;
    failureGate.restart();
  }

  // Applies the failure gate on the next event-loop turn: noteModelFailure
  // arrives from a prop's own handler, and switching the quality there would
  // delete that prop mid-call. The Timer dies with the scene.
  Timer {
    id: failureGate
    interval: 0
    repeat: false
    onTriggered: scene.modelFailed = true
  }
  function snowTick(dt) {
    snowFall.tick(dt);
  }
  function tickLights(dt) {
    // Refresh only while lit; onActiveChanged re-runs it on enable.
    if (!lights.active) {
      return;
    }
    lights.tick(dt);
  }

  // Interior wall of the solid, so every prop stays inside. On the globe the
  // props stand on the aquarium's equatorial band and only reach its height
  // (globeGeometry.js owns the floor, the radius and the band height).
  readonly property bool sphere: scene.volume.globeActive === true
  // Interior half height: the band edge on the sphere (never the ball radius,
  // or the tree leaves the glass), the cap plane everywhere else.
  readonly property real halfY: scene.sphere ? GlobeGeo.globeBandHalfHeight(scene.volume.globeRadius, scene.volume.globeCapShare) : scene.volume.wallHalfHeight
  readonly property real floorY: scene.sphere ? GlobeGeo.globeBandY(scene.volume.globeRadius) : -scene.halfY
  readonly property real inradius: scene.sphere ? GlobeGeo.globeBandRadius(scene.volume.globeRadius) : scene.volume.wallRadius
  // Snow ground: just above the floor plane (never z-fighting a cap).
  readonly property real groundY: scene.floorY + 2
  // Snow ground footprint: the SAME tank floor the seabed uses (Cube.tankShape).
  readonly property var groundShape: scene.volume.tankShape
  // One seeded plan per (seed, knobs, geometry) change; delegates only read it.
  readonly property var plan: scene.active ? Plan.christmasPlan(scene.seed, scene.inradius, scene.floorY, scene.halfY * 2, scene.trees, scene.gifts, scene.snowmanOn, scene.santaOn) : null

  // Snow ground mesh on that footprint, with the CC0 snow texture.
  ChristmasGround {
    id: ground
    volume: scene.volume
    active: scene.active
    groundOn: scene.groundOn
    seed: scene.seed
    fade: scene.fade
    groundY: scene.groundY
  }
  property alias groundWarned: ground.groundWarned
  readonly property var groundMesh: ground.groundMesh

  // The decorated tree and its star.
  Node {
    id: centralNode
    visible: scene.active && scene.plan !== null && !scene.lowQualityEffective
    // BASE anchor like the props, so a capped fit still stands on the floor.
    position: Qt.vector3d(scene.plan !== null ? scene.plan.central.x : 0, scene.plan !== null ? scene.plan.central.y - scene.plan.central.height / 2 : 0, scene.plan !== null ? scene.plan.central.z : 0)
    eulerRotation: Qt.vector3d(0, scene.plan !== null ? scene.plan.central.az : 0, 0)
    Node {
      id: centralPivot
      position: Qt.vector3d(0, centralModelLoader.item !== null && centralModelLoader.item.yExtent > 0 ? centralModelLoader.item.yExtent / 2 : (scene.plan !== null ? scene.plan.central.height / 2 : 0), 0)
      Loader {
        id: centralModelLoader
        active: scene.active && scene.plan !== null && !scene.lowQualityEffective
        source: "../../scene/model/InteriorModel.qml"
        onStatusChanged: {
          if (status === Loader.Error && !scene.modelWarned) {
            // Deferred flip: this Loader is inside the gate it feeds.
            scene.noteModelUnavailable();
            console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow globe switches to simple prop meshes");
          }
        }
        onLoaded: {
          item.sceneParent = Qt.binding(() => centralPivot);
          item.warningSink = Qt.binding(() => scene);
          item.modelFile = Qt.binding(() => scene.plan !== null ? Qt.resolvedUrl("../../../" + scene.plan.central.path) : "");
          item.playback = Qt.binding(() => false);
          item.spinActive = Qt.binding(() => false);
          item.fitHeight = Qt.binding(() => scene.plan !== null ? scene.plan.central.height : 0);
          item.fitWidth = Qt.binding(() => scene.plan !== null ? scene.plan.central.height * 0.9 : 0);
          item.fitDepth = Qt.binding(() => scene.plan !== null ? scene.plan.central.height * 0.9 : 0);
          item.mirrorCopy = Qt.binding(() => scene.mirrorCopy);
          item.mirrorStrength = Qt.binding(() => scene.fade);
        }
      }
    }
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQualityEffective ? scene.plan.pines : []
    delegate: ChristmasProp {
      globe: scene
    }
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQualityEffective ? scene.plan.gifts : []
    delegate: ChristmasProp {
      globe: scene
    }
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQualityEffective && scene.plan.snowman !== null ? [scene.plan.snowman] : []
    delegate: ChristmasProp {
      globe: scene
    }
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQualityEffective && scene.plan.santa !== null ? [scene.plan.santa] : []
    delegate: ChristmasProp {
      globe: scene
    }
  }

  // Low quality: the same plan positions filled with Qt's own meshes.
  ChristmasSimpleProps {
    active: scene.active && scene.lowQualityEffective
    plan: scene.plan
    fade: scene.fade
  }

  // Falling snow: fixed pool, driven by the aquarium clock.
  Snowfall {
    id: snowFall
    volume: scene.volume
    active: scene.active
    density: scene.snowDensity
    disturbance: scene.disturbance
    seed: scene.seed
    mirrorStrength: scene.fade
    lowQuality: scene.lowQualityEffective
  }

  // Tree string plus rim garland, blinking with the chosen pattern.
  ChristmasLights {
    id: lights
    volume: scene.volume
    active: scene.active && scene.lightsOn
    mode: scene.lightMode
    mirrorStrength: scene.fade
  }
}
