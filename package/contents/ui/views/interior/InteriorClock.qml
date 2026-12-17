/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior clock and debug dump: one clock drives swim, glTF clips, bubbles,
// water and snow; hidden screens and distant LOD freeze or stride it.

import QtQuick
import QtQuick3D

// qmllint: aquarium/atlantis/modelBranch/christmas are live scene blocks
// passed by Interior.qml.
// qmllint disable missing-property

Node {
  id: clock

  property var aquarium: null
  property var atlantis: null
  property var branch: null
  property var christmasScene: null
  property bool christmasActive: false
  property bool interiorActive: false
  property bool screenVisible: true
  property bool sceneActive: false
  property bool atlantisActive: false
  property int detailLevel: 0
  property real disturbance: 0
  property real wallRadius: 0
  property bool debugDump: false
  property int fishCount: 0

  // One clock: swim, glTF clips, bubbles (20 Hz) and water (30 Hz) share its
  // phases; hidden screens freeze it. The flora is static.
  property int clockPhase: 0
  // Test hook: vary or pause the clock against KWin's irregular pacing.
  property real clockInterval: 16
  property real lastTickMs: 0
  // Aquarium line of the DebugOverlay HUD (filled by the dump below).
  property string debugAquariumText: ""

  onFishCountChanged: clock.updateClock()
  // More than seven fish double the interval: every tick writes every joint
  // of every fish.
  function updateClock() {
    clock.clockInterval = clock.fishCount > 7 ? 33 : 16;
  }

  // Clock gate: it runs only while something moves (school, swell, bubbles, a
  // live clip).
  readonly property bool animatedWork: {
    if (!clock.interiorActive || !clock.screenVisible || !clock.sceneActive) {
      return false;
    }
    // The snow falls every frame.
    if (clock.christmasActive) {
      return true;
    }
    if (clock.aquarium !== null && clock.aquarium !== undefined && clock.aquarium.simulating) {
      return true;
    }
    if (clock.atlantis !== null && clock.atlantis !== undefined && (clock.atlantis.bubblesOn || clock.atlantis.waterOn)) {
      return true;
    }
    const branch = clock.branch;
    const model = branch !== null && branch !== undefined ? branch.loaderItem : null;
    return model !== null && model !== undefined && model.playback && model.pairCount > 0;
  }

  function tickAll() {
    clock.clockPhase++;
    const p = clock.clockPhase;
    const now = Date.now();
    const rdt = clock.lastTickMs === 0 ? 0.016 : Math.min(0.10, Math.max(0.001, (now - clock.lastTickMs) / 1000));
    clock.lastTickMs = now;
    // LOD: far states halve the cadence. A skipped pass still gets the real
    // elapsed time, so the school keeps its px/s.
    const level = clock.detailLevel;
    const stride = level >= 2 ? 2 : 1;
    const aquarium = clock.aquarium;
    const atlantis = clock.atlantis;
    // Same guard as animatedWork: a clock without its scene blocks idles.
    if (aquarium === null || aquarium === undefined || atlantis === null || atlantis === undefined) {
      return;
    }
    const swimEvery = (aquarium.fishCount > 12 ? 2 : 1) * stride;
    if (p % swimEvery === 0 && aquarium.simulating) {
      aquarium.step(rdt * swimEvery);
    }
    // A stride-skip pass skips the clip loop too: no joint write on a
    // skipped LOD pass.
    const skipClips = stride > 1 && p % stride !== 0;
    if (!skipClips) {
      const models = aquarium.fishModels;
      for (let i = 0; i < models.length; i++) {
        const m = models[i];
        if (m && m.playback && m.pairCount > 0) {
          m.tick(rdt * stride);
        }
      }
      // The model clip rides the same stride gate as the fish clips.
      const branch = clock.branch;
      if (branch !== null && branch !== undefined && branch.loaderItem !== null && branch.loaderItem.playback) {
        branch.loaderItem.tick(rdt * stride);
      }
    }
    const bubbleEvery = level >= 1 ? 4 : 3;
    const waterEvery = level >= 1 ? 4 : 2;
    if (atlantis.bubblesOn && p % (bubbleEvery * stride) === 0) {
      atlantis.tickBubbles(rdt * bubbleEvery * stride);
    }
    if (atlantis.waterOn && p % (waterEvery * stride) === 0) {
      atlantis.tickWater(rdt * waterEvery * stride);
    }
    if (clock.christmasActive) {
      const xmas = clock.christmasScene;
      if (xmas !== null && xmas !== undefined) {
        xmas.snowTick(rdt);
        xmas.tickLights(rdt);
      }
    }
  }

  // Periodic diagnostic dump (DebugOverlay).
  Timer {
    interval: 5000
    repeat: true
    running: clock.debugDump && clock.atlantisActive && clock.sceneActive && clock.screenVisible
    onTriggered: {
      const aq = clock.aquarium;
      const atlantis = clock.atlantis;
      let sx = 0, sz = 0, parked = 0;
      const n = Math.max(1, aq.fishState.length);
      for (const f of aq.fishState) {
        sx += f.position.x;
        sz += f.position.z;
      }
      let vx = 0, vz = 0;
      for (const f of aq.fishState) {
        vx += (f.position.x - sx / n) * (f.position.x - sx / n);
        vz += (f.position.z - sz / n) * (f.position.z - sz / n);
        const v = Math.sqrt(f.velocity.x * f.velocity.x + f.velocity.y * f.velocity.y + f.velocity.z * f.velocity.z);
        if (v < 0.4) {
          parked++;
        }
      }
      clock.debugAquariumText = "fish=" + aq.fishState.length + " parked=" + parked + " spread=" + (Math.sqrt((vx + vz) / (2 * n)) / Math.max(1, clock.wallRadius)).toFixed(2) + " dt=" + aq.dtLast.toFixed(3) + "/" + aq.dtMax.toFixed(3) + " water=" + (atlantis.waterOn ? 1 : 0) + " mesh=" + (atlantis.waterMeshReady ? 1 : 0) + " sand=" + (atlantis.seabedVisible ? 1 : 0) + " bub=" + atlantis.bubblePoolSize + "/" + aq.fishModels.length + " d=" + clock.disturbance.toFixed(2);
    }
  }
  Timer {
    id: aquariumClock
    interval: clock.clockInterval
    running: clock.animatedWork
    repeat: true
    onTriggered: clock.tickAll()
  }
}
