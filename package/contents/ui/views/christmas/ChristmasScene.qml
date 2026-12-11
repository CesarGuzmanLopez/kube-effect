/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Christmas snow globe: a decorated tree with a star, snowy pines, gifts, an
// optional snowman and Santa, lights and a snow ground. Every prop is a
// static InteriorModel (playback false) laid out by the seeded christmasPlan.js.

// qmllint: solid is Cube at runtime (declared Node); loader items are concrete
// holders. The members read below hide behind those base types.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../domain/christmas/christmasPlan.js" as Plan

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
  // Snow density 0..100; fast-spin disturbance (0..1) shakes the globe.
  property int snowDensity: Christmas.DEFAULT_CHRISTMAS_SNOW
  property real disturbance: 0
  // ChristmasLightMode resolved (0 steady, 1 blink, 2 chase, 3 twinkle).
  property int lightMode: Christmas.DEFAULT_CHRISTMAS_LIGHT_MODE
  // Mirror copy: the reflection is a faded picture, never a second solid
  // globe; the leader (mirrorCopy false) stays opaque. LowQuality swaps the
  // .glb props for Qt's own meshes.
  property bool lowQuality: false
  // One-shot journal warning when the model Loader cannot reach AssetUtils.
  property bool modelWarned: false
  property bool groundWarned: false
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  readonly property real fade: scene.mirrorCopy ? Constants.clamp01(scene.mirrorStrength) : 1
  // Shared holder failure sink: one message per activation, not per prop.
  function noteModelFailure(reason) {
    if (scene.modelWarned) {
      return;
    }
    scene.modelWarned = true;
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read: install assimp (optional dependency of qt6-quick3d); the snow-globe props stay hidden");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the snow-globe props stay hidden");
    }
  }
  function snowTick(dt) {
    snowFall.tick(dt);
  }
  function tickLights(dt) {
    lights.tick(dt);
  }

  readonly property real inradius: scene.solid.cylinderActive === true ? scene.solid.cylinderRadius : scene.solid.faceDistance
  readonly property real halfY: scene.solid.faceSize.height / 2
  // One seeded plan per (seed, knobs, geometry) change; delegates only read it.
  readonly property var plan: scene.active ? Plan.christmasPlan(scene.seed, scene.inradius, scene.halfY, scene.trees, scene.gifts, scene.snowmanOn, scene.santaOn) : null

  // One prop: a Node at the plan position plus the static model holder.
  Component {
    id: propDelegate
    Node {
      id: propRoot
      required property int index
      required property var modelData
      readonly property var piece: modelData
      // Progressive appearance: the delay grows with the index so the .glb
      // reads do not all land in one frame (the flora pattern).
      property bool shown: false
      Timer {
        interval: propRoot.index * 80
        running: scene.active
        onTriggered: propRoot.shown = true
      }
      // The plan stores the CENTRE (floor + height/2), but contain-fit may be
      // capped by width or depth, so the model rises by half its fitted
      // yExtent and stands on the floor.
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
          source: "../../scene/model/InteriorModel.qml"
          onStatusChanged: {
            if (status === Loader.Error && !scene.modelWarned) {
              scene.modelWarned = true;
              console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow-globe props stay hidden");
            }
          }
          onLoaded: {
            item.sceneParent = Qt.binding(() => propPivot);
            item.modelFile = Qt.binding(() => propRoot.shown && propRoot.piece !== null ? Qt.resolvedUrl("../../../" + propRoot.piece.path) : "");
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
    source: "../aquarium/AtlantisWaterMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !scene.groundWarned) {
        scene.groundWarned = true;
        console.warn("kube-effect: snow ground mesh unavailable (QtQuick3D.Helpers missing?); the snow ground stays hidden");
      }
    }
    onLoaded: {
      item.bindSolid(scene.solid);
      item.relief = true;
      item.reliefSeed = Qt.binding(() => scene.seed);
      item.segments = Qt.binding(() => Constants.CYLINDER_SEGMENTS);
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
        source: Qt.resolvedUrl("../../../" + Christmas.CHRISTMAS_PROPS.groundTexture)
        scaleU: 2.5
        scaleV: 2.5
      }
      roughness: 0.95
    }
  }

  // The decorated tree and its star. Explicit id: a bare `parent` is not a
  // property of a 3D Node, so the holder would never attach.
  Node {
    id: centralNode
    visible: scene.active && scene.plan !== null && !scene.lowQuality
    // Same BASE anchor as the props: the tree stands on the floor even when
    // the width or depth limit caps its fitted height.
    position: Qt.vector3d(scene.plan !== null ? scene.plan.central.x : 0, scene.plan !== null ? scene.plan.central.y - scene.plan.central.height / 2 : 0, scene.plan !== null ? scene.plan.central.z : 0)
    eulerRotation: Qt.vector3d(0, scene.plan !== null ? scene.plan.central.az : 0, 0)
    Node {
      id: centralPivot
      position: Qt.vector3d(0, centralModelLoader.item !== null && centralModelLoader.item.yExtent > 0 ? centralModelLoader.item.yExtent / 2 : (scene.plan !== null ? scene.plan.central.height / 2 : 0), 0)
      Loader {
        id: centralModelLoader
        active: scene.active && scene.plan !== null && !scene.lowQuality
        source: "../../scene/model/InteriorModel.qml"
        onStatusChanged: {
          if (status === Loader.Error && !scene.modelWarned) {
            scene.modelWarned = true;
            console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the snow-globe props stay hidden");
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
    model: scene.active && scene.plan !== null && !scene.lowQuality ? scene.plan.pines : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQuality ? scene.plan.gifts : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQuality && scene.plan.snowman !== null ? [scene.plan.snowman] : []
    delegate: propDelegate
  }
  Repeater3D {
    model: scene.active && scene.plan !== null && !scene.lowQuality && scene.plan.santa !== null ? [scene.plan.santa] : []
    delegate: propDelegate
  }

  // Low quality: the seeded plan positions filled with Qt's own meshes. The
  // snow globe then needs no .glb and no assetimporter.
  Node {
    visible: scene.active && scene.lowQuality && scene.plan !== null

    Node {
      position: Qt.vector3d(scene.plan !== null ? scene.plan.central.x : 0, 0, scene.plan !== null ? scene.plan.central.z : 0)
      // Trunk under the cones: without it the tree floats on the first cone.
      Model {
        source: "#Cylinder"
        pickable: false
        castsShadows: false
        receivesShadows: false
        readonly property real h: scene.plan !== null ? scene.plan.central.height : 0
        readonly property real trunk: h * 0.30
        position: Qt.vector3d(0, scene.plan !== null ? scene.plan.floorY + trunk * 0.5 : 0, 0)
        scale: Qt.vector3d(h * 0.075 / 100, trunk / 100, h * 0.075 / 100)
        materials: simpleTrunkMaterial
      }
      Repeater3D {
        model: 3
        delegate: Model {
          required property int index
          source: "#Cone"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real h: scene.plan !== null ? scene.plan.central.height : 0
          readonly property real k: 1 - 0.24 * index
          position: Qt.vector3d(0, scene.plan !== null ? scene.plan.central.y - h * 0.36 + h * 0.24 * index : 0, 0)
          scale: Qt.vector3d(h * 0.46 * k / 100, h * 0.55 / 100, h * 0.46 * k / 100)
          materials: simpleTreeMaterial
        }
      }
      Model {
        source: "#Cone"
        pickable: false
        castsShadows: false
        receivesShadows: false
        readonly property real h: scene.plan !== null ? scene.plan.central.height : 0
        position: Qt.vector3d(0, scene.plan !== null ? scene.plan.central.y + h * 0.52 : 0, 0)
        scale: Qt.vector3d(h * 0.10 / 100, h * 0.12 / 100, h * 0.10 / 100)
        materials: simpleStarMaterial
      }
    }

    Repeater3D {
      model: scene.plan !== null ? scene.plan.pines : []
      delegate: Node {
        id: pineRoot
        required property var modelData
        position: Qt.vector3d(modelData.x, 0, modelData.z)
        Model {
          source: "#Cylinder"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real trunk: pineRoot.modelData.height * 0.40
          position: Qt.vector3d(0, pineRoot.modelData.y - pineRoot.modelData.height * 0.5 + trunk * 0.5, 0)
          scale: Qt.vector3d(pineRoot.modelData.height * 0.06 / 100, trunk / 100, pineRoot.modelData.height * 0.06 / 100)
          materials: simpleTrunkMaterial
        }
        Model {
          source: "#Cone"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, pineRoot.modelData.y, 0)
          scale: Qt.vector3d(pineRoot.modelData.height * 0.42 / 100, pineRoot.modelData.height / 100, pineRoot.modelData.height * 0.42 / 100)
          materials: simpleTreeMaterial
        }
      }
    }

    Repeater3D {
      model: scene.plan !== null ? scene.plan.gifts : []
      delegate: Model {
        required property var modelData
        source: "#Cube"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
        eulerRotation: Qt.vector3d(0, modelData.az, 0)
        scale: Qt.vector3d(modelData.height * 0.7 / 100, modelData.height / 100, modelData.height * 0.7 / 100)
        materials: simpleGiftMaterial
      }
    }

    Repeater3D {
      model: scene.plan !== null && scene.plan.snowman !== null ? [scene.plan.snowman] : []
      delegate: Node {
        id: snowmanRoot
        required property var modelData
        position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
        Model {
          source: "#Sphere"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real h: snowmanRoot.modelData.height
          position: Qt.vector3d(0, -h * 0.22, 0)
          scale: Qt.vector3d(h * 0.42 / 100, h * 0.42 / 100, h * 0.42 / 100)
          materials: simpleSnowMaterial
        }
        Model {
          source: "#Sphere"
          pickable: false
          castsShadows: false
          receivesShadows: false
          readonly property real h: snowmanRoot.modelData.height
          position: Qt.vector3d(0, h * 0.20, 0)
          scale: Qt.vector3d(h * 0.28 / 100, h * 0.28 / 100, h * 0.28 / 100)
          materials: simpleSnowMaterial
        }
      }
    }

    // Santa from Qt's own meshes: body cone, belt, head, hat and pompom.
    // plan.santa is null while the toggle is off. The node sits on the plan
    // CENTRE, so the figure spans -h/2..+0.35h around it.
    Repeater3D {
      model: scene.plan !== null && scene.plan.santa !== null ? [scene.plan.santa] : []
      delegate: Node {
        id: santaRoot
        required property var modelData
        readonly property real h: modelData.height
        position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
        eulerRotation: Qt.vector3d(0, modelData.az, 0)
        Model {
          source: "#Cone"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, -santaRoot.h * 0.225, 0)
          scale: Qt.vector3d(santaRoot.h * 0.36 / 100, santaRoot.h * 0.55 / 100, santaRoot.h * 0.36 / 100)
          materials: simpleSantaMaterial
        }
        Model {
          source: "#Cylinder"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, -santaRoot.h * 0.10, 0)
          scale: Qt.vector3d(santaRoot.h * 0.11 / 100, santaRoot.h * 0.05 / 100, santaRoot.h * 0.11 / 100)
          materials: simpleBeltMaterial
        }
        Model {
          source: "#Sphere"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, santaRoot.h * 0.13, 0)
          scale: Qt.vector3d(santaRoot.h * 0.17 / 100, santaRoot.h * 0.17 / 100, santaRoot.h * 0.17 / 100)
          materials: simpleSnowMaterial
        }
        Model {
          source: "#Cone"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, santaRoot.h * 0.23, 0)
          scale: Qt.vector3d(santaRoot.h * 0.19 / 100, santaRoot.h * 0.16 / 100, santaRoot.h * 0.19 / 100)
          materials: simpleSantaMaterial
        }
        Model {
          source: "#Sphere"
          pickable: false
          castsShadows: false
          receivesShadows: false
          position: Qt.vector3d(0, santaRoot.h * 0.32, 0)
          scale: Qt.vector3d(santaRoot.h * 0.06 / 100, santaRoot.h * 0.06 / 100, santaRoot.h * 0.06 / 100)
          materials: simpleSnowMaterial
        }
      }
    }
  }

  // Low-quality shapes: the leader (fade 1) stays opaque, the mirror blends
  // by the same fade as the floor instead of showing a solid duplicate.
  PrincipledMaterial {
    id: simpleTreeMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#2f7d3a"
    roughness: 0.8
  }
  PrincipledMaterial {
    id: simpleTrunkMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#6b4a2f"
    roughness: 0.9
  }
  PrincipledMaterial {
    id: simpleGiftMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#b8323a"
    roughness: 0.6
  }
  PrincipledMaterial {
    id: simpleSnowMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#f2f5f8"
    roughness: 0.9
  }
  PrincipledMaterial {
    id: simpleStarMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#ffd447"
    roughness: 0.4
  }
  PrincipledMaterial {
    id: simpleSantaMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#c62828"
    roughness: 0.7
  }
  PrincipledMaterial {
    id: simpleBeltMaterial
    alphaMode: scene.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: scene.fade
    baseColor: "#2b2f33"
    roughness: 0.6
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
    mirrorStrength: scene.fade
  }
}
