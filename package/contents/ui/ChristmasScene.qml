/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Christmas snow globe (Fuente = Christmas): a decorated tree with a star, a
// ring of snowy pines, gifts at its base, an optional snowman and Santa, a
// string of lights and a snow ground. Every prop is a STATIC `InteriorModel`
// (playback false: no clip, no byte read, no clock) and the layout comes from
// the seeded plan in christmasPlan.js, so nothing here runs per frame.
// Children of this Node share the solid's frame, so the floor mirror reflects
// the whole scene without a second copy.

import QtQuick
import QtQuick3D

import "atlantisConstants.js" as Atlantis
import "christmasConstants.js" as Christmas
import "christmasPlan.js" as Plan

// qmllint: solid is Cube at runtime (declared Node); loader items are concrete
// holders. The members read below hide behind those base types.
// qmllint disable missing-property

Node {
  id: scene

  required property Node solid
  property bool active: false
  property int seed: 0
  property int trees: Christmas.DEFAULT_CHRISTMAS_TREES
  property int gifts: Christmas.DEFAULT_CHRISTMAS_GIFTS
  property bool snowmanOn: Christmas.DEFAULT_CHRISTMAS_SNOWMAN
  property bool santaOn: Christmas.DEFAULT_CHRISTMAS_SANTA
  property bool lightsOn: Christmas.DEFAULT_CHRISTMAS_LIGHTS
  property bool groundOn: Christmas.DEFAULT_CHRISTMAS_GROUND
  // Falling-snow density 0..100 and the fast-spin disturbance that shakes the
  // globe (more and faster snow).
  property int snowDensity: Christmas.DEFAULT_CHRISTMAS_SNOW
  property real disturbance: 0
  // ChristmasLightMode resolved (0 steady, 1 blink, 2 chase, 3 twinkle).
  property int lightMode: 2
  // Mirror copy: the reflection is a faded picture, never a second solid
  // globe. floor/props take the fade; the leader (mirrorCopy false) is opaque.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  readonly property real fade: scene.mirrorCopy ? Math.max(0, Math.min(1, scene.mirrorStrength)) : 1
  function snowTick(dt) {
    snowFall.tick(dt);
  }
  function tickLights(dt) {
    lights.tick(dt);
  }

  readonly property real inradius: scene.solid.cylinderActive === true ? scene.solid.cylinderRadius : scene.solid.faceDistance
  readonly property real halfY: scene.solid.faceSize.height / 2
  // One plan per (seed, knobs, geometry) change; the delegates below read it
  // instead of computing anything.
  readonly property var plan: scene.active ? Plan.christmasPlan(scene.seed, scene.inradius, scene.halfY, scene.trees, scene.gifts, scene.snowmanOn, scene.santaOn) : null

  // One prop: a Node at the plan position plus the static holder. The holder
  // centres the fitted model on its origin, so a piece y is its CENTRE and the
  // base lands on the floor within the fit tolerance.
  Component {
    id: propDelegate
    Node {
      id: propRoot
      required property int index
      required property var modelData
      readonly property var piece: modelData
      // BASE anchor: the plan stores the CENTRE (floor + height/2), but the
      // contain-fit may be capped by width or depth, so the real height is
      // yExtent (InteriorModel). The holder stays on the floor and the model
      // rises by HALF ITS FITTED height; using the budget left the wide
      // pines floating.
      position: Qt.vector3d(propRoot.piece !== null ? propRoot.piece.x : 0, propRoot.piece !== null ? propRoot.piece.y - propRoot.piece.height / 2 : 0, propRoot.piece !== null ? propRoot.piece.z : 0)
      eulerRotation: Qt.vector3d(0, propRoot.piece !== null ? propRoot.piece.az : 0, 0)
      // InteriorModel is a zero-size Item (a Loader only loads Item-based
      // components), so the vertical offset lives on this pivot Node.
      Node {
        id: propPivot
        position: Qt.vector3d(0, propModelLoader.item !== null && propModelLoader.item.yExtent > 0 ? propModelLoader.item.yExtent / 2 : (propRoot.piece !== null ? propRoot.piece.height / 2 : 0), 0)
        // ISOLATION: InteriorModel.qml imports QtQuick3D.AssetUtils. Behind a
        // Loader a missing module ends ONLY the props; the snow ground, the
        // lights, the snowfall and the cube keep painting.
        Loader {
          id: propModelLoader
          source: "InteriorModel.qml"
          onStatusChanged: {
            if (status === Loader.Error && !scene.modelWarned) {
              scene.modelWarned = true;
              console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow-globe props stay hidden");
            }
          }
          onLoaded: {
            item.sceneParent = Qt.binding(() => propPivot);
            item.modelFile = Qt.binding(() => propRoot.piece !== null ? Qt.resolvedUrl("../" + propRoot.piece.path) : "");
            item.playback = Qt.binding(() => false);
            item.spinActive = Qt.binding(() => false);
            item.fitHeight = Qt.binding(() => propRoot.piece !== null ? propRoot.piece.height : 0);
            item.fitWidth = Qt.binding(() => propRoot.piece !== null ? propRoot.piece.height * 1.6 : 0);
            item.fitDepth = Qt.binding(() => propRoot.piece !== null ? propRoot.piece.height * 1.6 : 0);
            item.mirrorCopy = Qt.binding(() => scene.mirrorCopy);
            item.mirrorStrength = Qt.binding(() => scene.fade);
          }
        }
      }
    }
  }

  // Snow ground: the same silhouette mesh the seabed uses (disc on a cylinder,
  // N-gon on a polygon) with the CC0 snow texture.
  Loader {
    id: groundMeshLoader
    active: scene.active && scene.groundOn
    source: "AtlantisWaterMesh.qml"
    onLoaded: {
      item.bindSolid(scene.solid);
      item.relief = true;
      item.reliefSeed = scene.seed;
      item.segments = Qt.binding(() => Atlantis.CYLINDER_SEGMENTS);
    }
  }
  readonly property var groundMesh: groundMeshLoader.status === Loader.Ready && groundMeshLoader.item !== null ? groundMeshLoader.item.mesh : null

  Model {
    visible: scene.active && scene.groundOn && scene.groundMesh !== null
    geometry: scene.groundMesh
    position: Qt.vector3d(0, -scene.halfY + 2, 0)
    pickable: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      // Opaque snow in the globe; a translucent sheet in the reflection, so
      // the mirrored floor reads as a sheen instead of a solid slab.
      alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
      opacity: scene.fade < 1 ? 0.25 + 0.45 * scene.fade : 1
      baseColorMap: Texture {
        source: Qt.resolvedUrl("../" + Christmas.CHRISTMAS_PROPS.groundTexture)
        scaleU: 2.5
        scaleV: 2.5
      }
      roughness: 0.95
    }
  }

  // The decorated tree, its star and the snowy pines. An explicit id: a
  // bare `parent` is not a QML property of a 3D Node, and the holder would
  // never be attached (the tree stayed invisible).
  Node {
    id: centralNode
    visible: scene.active && scene.plan !== null
    // Same BASE anchor as the props: the tree stands on the floor even when
    // the width or depth limit caps its fitted height.
    position: Qt.vector3d(scene.plan !== null ? scene.plan.central.x : 0, scene.plan !== null ? scene.plan.central.y - scene.plan.central.height / 2 : 0, scene.plan !== null ? scene.plan.central.z : 0)
    eulerRotation: Qt.vector3d(0, scene.plan !== null ? scene.plan.central.az : 0, 0)
    Node {
      id: centralPivot
      position: Qt.vector3d(0, centralModelLoader.item !== null && centralModelLoader.item.yExtent > 0 ? centralModelLoader.item.yExtent / 2 : (scene.plan !== null ? scene.plan.central.height / 2 : 0), 0)
      Loader {
        id: centralModelLoader
        source: "InteriorModel.qml"
        onLoaded: {
          item.sceneParent = Qt.binding(() => centralPivot);
          item.modelFile = Qt.binding(() => scene.plan !== null ? Qt.resolvedUrl("../" + scene.plan.central.path) : "");
          item.playback = Qt.binding(() => false);
          item.spinActive = Qt.binding(() => false);
          item.fitHeight = Qt.binding(() => scene.plan !== null ? scene.plan.central.height : 0);
          item.fitWidth = Qt.binding(() => scene.plan !== null ? scene.plan.central.height * 0.9 : 0);
          item.fitDepth = Qt.binding(() => scene.plan !== null ? scene.plan.central.height * 0.9 : 0);
        }
      }
    }
  }
  Repeater3D {
    model: scene.active && scene.plan !== null ? scene.plan.pines : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null ? scene.plan.gifts : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && scene.plan.snowman !== null ? [scene.plan.snowman] : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && scene.plan.santa !== null ? [scene.plan.santa] : []
    delegate: propDelegate
  }

  // Falling snow: fixed pool, driven by the aquarium clock.
  Snowfall {
    id: snowFall
    solid: scene.solid
    active: scene.active
    density: scene.snowDensity
    disturbance: scene.disturbance
    seed: scene.seed
    mirrorStrength: scene.fade
  }

  // Lights: the string wound around the tree plus the garland across the
  // globe, blinking with the chosen pattern (lights.js).
  ChristmasLights {
    id: lights
    solid: scene.solid
    active: scene.active && scene.lightsOn
    mode: scene.lightMode
    seed: scene.seed
    mirrorStrength: scene.fade
  }
}
