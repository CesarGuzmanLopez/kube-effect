/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis aquarium block of Interior.qml: the school, water sheet, seabed,
// static flora and bubbles wired from raw kcfg values. Resolvers map garbage
// to schema defaults; the clock lives in InteriorClock.qml.

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisConstants.js" as Atlantis
import "../../domain/aquarium/atlantisWater.js" as WaterDynamics
import "../../domain/common/lod.js" as Lod
import "../../scene/cube"
import "../aquarium"

// qmllint: volume is the solid port at runtime; the aquarium members resolve
// dynamically through the wrapper.
// qmllint disable missing-property

Node {
  id: atlantisBlock

  required property VolumePort volume
  property real disturbance: 0
  property bool warm: false
  property bool ready: false
  property bool sceneActive: false
  property bool lowQuality: false
  property real viewRatio: 1
  property var followAquarium: null
  // Leader block for water/seabed mesh sharing (mirror copy only; null on
  // the leader, which builds both meshes itself).
  property var followWaterMeshSource: null
  property var followSeabedMeshSource: null
  property bool mirrorCopy: false
  property real mirrorOpacity: 1

  // Raw kwinrc values (resolved below).
  property var atlantisFishOnRaw: null
  property var atlantisFishCountRaw: null
  property var atlantisFishSizeRaw: null
  property var atlantisWaterOpacityRaw: null
  property var atlantisFishSpeedRaw: null
  property var atlantisWaterLevelRaw: null
  property var atlantisSeedRaw: null
  property var atlantisWaterOnRaw: null
  property var atlantisSeabedOnRaw: null
  property var atlantisBubblesOnRaw: null
  property var atlantisWaveAmplitudeRaw: null
  property var atlantisWaveSpeedRaw: null
  property var atlantisWaterQualityRaw: null
  property var atlantisBreachOnRaw: null
  property var atlantisBreachRateRaw: null

  // --- Resolved: Atlantis tank (pure helpers; garbage -> schema default) ---
  readonly property bool fishEnabled: Atlantis.atlantisFishOn(atlantisBlock.atlantisFishOnRaw)
  readonly property int fishCount: Atlantis.atlantisFishCount(atlantisBlock.atlantisFishCountRaw)
  readonly property int fishSize: Atlantis.atlantisFishSize(atlantisBlock.atlantisFishSizeRaw)
  readonly property int waterOpacity: Atlantis.atlantisWaterOpacity(atlantisBlock.atlantisWaterOpacityRaw)
  readonly property real fishSpeed: Atlantis.atlantisFishSpeed(atlantisBlock.atlantisFishSpeedRaw)
  readonly property int waterLevel: Atlantis.atlantisWaterLevel(atlantisBlock.atlantisWaterLevelRaw)
  readonly property int seed: Atlantis.atlantisSeed(atlantisBlock.atlantisSeedRaw)
  readonly property bool waterEnabled: Atlantis.atlantisWaterOn(atlantisBlock.atlantisWaterOnRaw)
  readonly property bool seabedEnabled: Atlantis.atlantisSeabedOn(atlantisBlock.atlantisSeabedOnRaw)
  readonly property bool bubblesEnabled: Atlantis.atlantisBubblesOn(atlantisBlock.atlantisBubblesOnRaw)
  readonly property int waveAmplitude: Atlantis.atlantisWaveAmplitude(atlantisBlock.atlantisWaveAmplitudeRaw)
  readonly property real waveSpeed: Atlantis.atlantisWaveSpeed(atlantisBlock.atlantisWaveSpeedRaw)
  readonly property int waterQuality: Atlantis.atlantisWaterQuality(atlantisBlock.atlantisWaterQualityRaw)
  // Water LOD (lod.js): auto drops to low far away or on LowQuality; explicit
  // 0/2 pass through unchanged.
  readonly property int waterQualityLod: Lod.waterQualityFor(atlantisBlock.viewRatio, atlantisBlock.waterQuality, atlantisBlock.lowQuality)
  readonly property bool breachEnabled: Atlantis.atlantisBreachOn(atlantisBlock.atlantisBreachOnRaw)
  readonly property int breachRate: Atlantis.atlantisBreachRate(atlantisBlock.atlantisBreachRateRaw)
  // Swell bound the fish ceiling reserves, computed at full shake
  // (disturbance 1) with the same column/headroom budget AtlantisWater uses,
  // so crests stay below the ceiling and the lid.
  readonly property real waveColumn: atlantisBlock.volume.halfY * 2 * atlantisBlock.waterLevel / 100
  readonly property real waveHeadroom: Math.max(0, atlantisBlock.volume.halfY * 2 - atlantisBlock.waveColumn)
  readonly property real waveAmpBound: WaterDynamics.waveAmplitudeBound(WaterDynamics.swellAmp(WaterDynamics.waveAmplitudeTotal(atlantisBlock.waveColumn, atlantisBlock.waveAmplitude, atlantisBlock.waveHeadroom), atlantisBlock.waveColumn, 1, atlantisBlock.waveHeadroom))
  // Species pool: path + swim clip per species, relative to contents/.
  readonly property var fishPool: Atlantis.FISH_POOL

  // Atlantis aquarium: N fish swimming inside the solid volume.
  Aquarium {
    id: aquarium
    volume: atlantisBlock.volume
    fishCount: atlantisBlock.fishCount
    fishSize: atlantisBlock.fishSize
    fishSpeed: atlantisBlock.fishSpeed
    seed: atlantisBlock.seed
    waterLevel: atlantisBlock.waterLevel
    active: atlantisBlock.warm && atlantisBlock.ready && atlantisBlock.fishEnabled && atlantisBlock.sceneActive
    lowQuality: atlantisBlock.lowQuality
    fishPool: atlantisBlock.fishPool
    followAquarium: atlantisBlock.followAquarium
    mirrorStrength: atlantisBlock.mirrorOpacity
    waveAmpBound: atlantisBlock.waveAmpBound
    breachOn: atlantisBlock.breachEnabled
    breachRate: atlantisBlock.breachRate
    splashTarget: atlantisBubbles
    disturbance: atlantisBlock.disturbance
  }

  // Atlantis water layer: flat sheet at the water level inside the solid volume.
  AtlantisWater {
    id: atlantisWater
    volume: atlantisBlock.volume
    waterOn: atlantisBlock.warm && atlantisBlock.ready && atlantisBlock.waterEnabled
    waterLevel: atlantisBlock.waterLevel
    waterOpacity: atlantisBlock.waterOpacity
    mirrorStrength: atlantisBlock.mirrorOpacity
    waveAmplitudePct: atlantisBlock.waveAmplitude
    waveSpeed: atlantisBlock.waveSpeed
    waterQuality: atlantisBlock.waterQualityLod
    disturbance: atlantisBlock.disturbance
    followMeshSource: atlantisBlock.followWaterMeshSource
  }

  // Atlantis seabed: sand-textured disc just above the bottom cap plane.
  AtlantisSeabed {
    id: atlantisSeabed
    volume: atlantisBlock.volume
    seabedOn: atlantisBlock.warm && atlantisBlock.ready && atlantisBlock.seabedEnabled
    mirrorStrength: atlantisBlock.mirrorOpacity
    reliefSeed: atlantisBlock.seed
    followMeshSource: atlantisBlock.followSeabedMeshSource
  }

  // Static grass, rocks and corals on the sand (no clock); the mirror copy
  // rebuilds the same seeded plan.
  AtlantisFlora {
    id: atlantisFlora
    volume: atlantisBlock.volume
    floraOn: atlantisBlock.warm && atlantisBlock.ready && atlantisBlock.seabedEnabled && atlantisBlock.sceneActive
    seed: atlantisBlock.seed
    mirrorCopy: atlantisBlock.mirrorCopy
    mirrorStrength: atlantisBlock.mirrorOpacity
  }

  // Atlantis bubbles: small spheres rising from the seabed.
  AtlantisBubbles {
    id: atlantisBubbles
    volume: atlantisBlock.volume
    bubblesOn: atlantisBlock.warm && atlantisBlock.ready && atlantisBlock.bubblesEnabled
    waterLevel: atlantisBlock.waterLevel
    fishSize: atlantisBlock.fishSize
    seed: atlantisBlock.seed
    mirrorCopy: atlantisBlock.mirrorCopy
    mirrorStrength: atlantisBlock.mirrorOpacity
  }

  // Shake gate (0.4): on the rising edge, relaunch idle bubbles from the
  // sand. The mirror copy bursts its own pool too.
  readonly property bool disturbed: atlantisBlock.disturbance > 0.4
  onDisturbedChanged: {
    if (atlantisBlock.disturbed) {
      atlantisBubbles.burst(Math.round(4 + 8 * atlantisBlock.disturbance));
    }
  }

  // --- outputs consumed by Interior.qml and the clock ---
  readonly property var aquariumBlock: aquarium
  // Built sheets (own holder on the leader, the leader's on the copy):
  // the mirror reads these instead of building a second pair.
  readonly property var waterMesh: atlantisWater.mesh
  readonly property var seabedMesh: atlantisSeabed.mesh
  readonly property bool simulating: aquarium.simulating
  readonly property bool bubblesOn: atlantisBubbles.bubblesOn
  readonly property bool waterOn: atlantisWater.waterOn
  // Bubble pool size (one node per fixed slot), not a rising count.
  readonly property int bubblePoolSize: atlantisBubbles.nodes.length
  readonly property bool waterMeshReady: atlantisWater.mesh !== null
  readonly property bool seabedVisible: atlantisSeabed.seabedOn && atlantisSeabed.mesh !== null
  function tickBubbles(dt) {
    atlantisBubbles.tick(dt);
  }
  function tickWater(dt) {
    atlantisWater.tickWater(dt);
  }
}
