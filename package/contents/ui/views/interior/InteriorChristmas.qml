/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Christmas branch of Interior.qml: resolves the raw kcfg knobs through the
// pure Christmas helpers and wires one ChristmasScene. The snow globe shares
// the interior clock (no own timers).

import QtQuick
import QtQuick3D

import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../scene/cube"
import "../christmas"

// qmllint: volume is the solid port and kcfg raw values are untyped.
// qmllint disable missing-property

Node {
  id: christmasBlock

  required property VolumePort volume
  property bool active: false
  property bool screenVisible: true
  property bool sceneActive: false
  property real disturbance: 0
  property bool lowQuality: false
  property bool mirrorCopy: false
  property real mirrorOpacity: 1

  // Raw kwinrc values (resolved below).
  property var christmasTreesRaw: null
  property var christmasGiftsRaw: null
  property var christmasSnowRaw: null
  property var christmasSnowmanRaw: null
  property var christmasSantaRaw: null
  property var christmasLightsRaw: null
  property var christmasGroundRaw: null
  property var christmasSeedRaw: null
  property var christmasLightModeRaw: null

  // --- Resolved: Christmas (pure helpers; garbage -> schema default) ---
  readonly property int trees: Christmas.christmasTrees(christmasBlock.christmasTreesRaw)
  readonly property int gifts: Christmas.christmasGifts(christmasBlock.christmasGiftsRaw)
  readonly property int snow: Christmas.christmasSnow(christmasBlock.christmasSnowRaw)
  readonly property bool snowman: Christmas.christmasSnowman(christmasBlock.christmasSnowmanRaw)
  readonly property bool santa: Christmas.christmasSanta(christmasBlock.christmasSantaRaw)
  readonly property bool lights: Christmas.christmasLights(christmasBlock.christmasLightsRaw)
  readonly property bool ground: Christmas.christmasGround(christmasBlock.christmasGroundRaw)
  readonly property int seed: Christmas.christmasSeed(christmasBlock.christmasSeedRaw)
  readonly property int lightMode: Christmas.christmasLightMode(christmasBlock.christmasLightModeRaw)

  // Christmas snow globe: static props, snow and lights on the interior clock
  // (no own timers); same volume gate as the aquarium.
  ChristmasScene {
    id: christmasScene
    volume: christmasBlock.volume
    active: christmasBlock.active && christmasBlock.screenVisible && christmasBlock.sceneActive
    seed: christmasBlock.seed
    trees: christmasBlock.trees
    gifts: christmasBlock.gifts
    snowmanOn: christmasBlock.snowman
    santaOn: christmasBlock.santa
    lightsOn: christmasBlock.lights
    groundOn: christmasBlock.ground
    snowDensity: christmasBlock.snow
    lowQuality: christmasBlock.lowQuality
    lightMode: christmasBlock.lightMode
    disturbance: christmasBlock.disturbance
    mirrorCopy: christmasBlock.mirrorCopy
    mirrorStrength: christmasBlock.mirrorOpacity
  }

  function snowTick(dt) {
    christmasScene.snowTick(dt);
  }
  function tickLights(dt) {
    christmasScene.tickLights(dt);
  }
}
