/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Low-quality Christmas scene: the seeded plan positions filled with Qt's own
// #Cylinder/#Cone/#Cube/#Sphere meshes and the shared fade palette. Active
// when the snow globe is on and the simple variant is selected.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

// qmllint: the plan is a plain JS object from christmasPlan.js.
// qmllint disable missing-property

Node {
  id: simple

  property bool active: false
  property var plan: null
  property real fade: 1

  visible: simple.active && simple.plan !== null

  Node {
    // Trunk under the cones.
    position: Qt.vector3d(simple.plan !== null ? simple.plan.central.x : 0, 0, simple.plan !== null ? simple.plan.central.z : 0)
    Model {
      source: "#Cylinder"
      pickable: false
      castsShadows: false
      receivesShadows: false
      readonly property real h: simple.plan !== null ? simple.plan.central.height : 0
      readonly property real trunk: h * 0.30
      position: Qt.vector3d(0, simple.plan !== null ? simple.plan.floorY + trunk * 0.5 : 0, 0)
      scale: Qt.vector3d(h * 0.075 / 100, trunk / 100, h * 0.075 / 100)
      materials: simpleMats.trunk
    }
    Repeater3D {
      model: 3
      delegate: Model {
        required property int index
        source: "#Cone"
        pickable: false
        castsShadows: false
        receivesShadows: false
        readonly property real h: simple.plan !== null ? simple.plan.central.height : 0
        readonly property real k: 1 - 0.24 * index
        position: Qt.vector3d(0, simple.plan !== null ? simple.plan.central.y - h * 0.36 + h * 0.24 * index : 0, 0)
        scale: Qt.vector3d(h * 0.46 * k / 100, h * 0.55 / 100, h * 0.46 * k / 100)
        materials: simpleMats.tree
      }
    }
    Model {
      source: "#Cone"
      pickable: false
      castsShadows: false
      receivesShadows: false
      readonly property real h: simple.plan !== null ? simple.plan.central.height : 0
      position: Qt.vector3d(0, simple.plan !== null ? simple.plan.central.y + h * 0.52 : 0, 0)
      scale: Qt.vector3d(h * 0.10 / 100, h * 0.12 / 100, h * 0.10 / 100)
      materials: simpleMats.star
    }
  }

  Repeater3D {
    model: simple.plan !== null ? simple.plan.pines : []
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
        materials: simpleMats.trunk
      }
      Model {
        source: "#Cone"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(0, pineRoot.modelData.y, 0)
        scale: Qt.vector3d(pineRoot.modelData.height * 0.42 / 100, pineRoot.modelData.height / 100, pineRoot.modelData.height * 0.42 / 100)
        materials: simpleMats.tree
      }
    }
  }

  Repeater3D {
    model: simple.plan !== null ? simple.plan.gifts : []
    delegate: Model {
      required property var modelData
      source: "#Cube"
      pickable: false
      castsShadows: false
      receivesShadows: false
      position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
      eulerRotation: Qt.vector3d(0, modelData.az, 0)
      scale: Qt.vector3d(modelData.height * 0.7 / 100, modelData.height / 100, modelData.height * 0.7 / 100)
      materials: simpleMats.gift
    }
  }

  Repeater3D {
    model: simple.plan !== null && simple.plan.snowman !== null ? [simple.plan.snowman] : []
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
        materials: simpleMats.snow
      }
      Model {
        source: "#Sphere"
        pickable: false
        castsShadows: false
        receivesShadows: false
        readonly property real h: snowmanRoot.modelData.height
        position: Qt.vector3d(0, h * 0.20, 0)
        scale: Qt.vector3d(h * 0.28 / 100, h * 0.28 / 100, h * 0.28 / 100)
        materials: simpleMats.snow
      }
    }
  }

  // Santa: cone body, belt, head, hat and pompom; plan.santa is null while
  // off. The node sits on the plan CENTRE, so the figure spans -h/2..+0.35h.
  Repeater3D {
    model: simple.plan !== null && simple.plan.santa !== null ? [simple.plan.santa] : []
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
        materials: simpleMats.santa
      }
      Model {
        source: "#Cylinder"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(0, -santaRoot.h * 0.10, 0)
        scale: Qt.vector3d(santaRoot.h * 0.11 / 100, santaRoot.h * 0.05 / 100, santaRoot.h * 0.11 / 100)
        materials: simpleMats.belt
      }
      Model {
        source: "#Sphere"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(0, santaRoot.h * 0.13, 0)
        scale: Qt.vector3d(santaRoot.h * 0.17 / 100, santaRoot.h * 0.17 / 100, santaRoot.h * 0.17 / 100)
        materials: simpleMats.snow
      }
      Model {
        source: "#Cone"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(0, santaRoot.h * 0.23, 0)
        scale: Qt.vector3d(santaRoot.h * 0.19 / 100, santaRoot.h * 0.16 / 100, santaRoot.h * 0.19 / 100)
        materials: simpleMats.santa
      }
      Model {
        source: "#Sphere"
        pickable: false
        castsShadows: false
        receivesShadows: false
        position: Qt.vector3d(0, santaRoot.h * 0.32, 0)
        scale: Qt.vector3d(santaRoot.h * 0.06 / 100, santaRoot.h * 0.06 / 100, santaRoot.h * 0.06 / 100)
        materials: simpleMats.snow
      }
    }
  }

  // One fade drives every low-quality alpha.
  ChristmasMaterials {
    id: simpleMats
    fade: simple.fade
  }
}
