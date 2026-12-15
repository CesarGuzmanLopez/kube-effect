/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis aquarium: a glTF school inside the solid, simulated over
// fishState by atlantisSwim.js. The Repeater3D model is fixed per
// activation; per-delegate Timers stagger the .glb reads.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/constants/interior.js" as Quality
import "../../domain/aquarium/atlantisVolume.js" as Volume
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../scene/cube"

// qmllint: volume is the solid port at runtime; holders/nodes are concrete types.
// qmllint disable missing-property

Node {
  id: aquarium

  required property VolumePort volume

  // ---------------------------------------------------------- properties ---
  property int fishCount: 10
  property int fishSize: 14
  property real fishSpeed: 1.0
  // Fast-spin disturbance 0..1 (ScreenView -> Cube -> Interior): boosts
  // cruise, starts panic jumps, grows the water swell.
  property real disturbance: 0
  property int seed: 0
  property real waterLevel: 80
  property bool active: false
  property var fishPool: []
  // Registered by the delegates (Qt owns their lifetime).
  property var sceneNodes: []
  property var fishModels: []
  property var fishState: []
  // Per-fish live clip, bound by the delegates; replaced on clip changes
  // only, never per tick.
  property var clipNames: []
  // Per-fish animation gain: replaced on rest start/end (a fishState slice
  // would not re-emit, the fish objects keep identity).
  property var fishGains: []
  // Simulation clock (seconds): the seeded schedules run on it, not wall time.
  property real simClock: 0
  // Mirror follower input (FloorMirror binds the leader Aquarium).
  property var followAquarium: null
  readonly property bool following: followAquarium !== null && followAquarium !== undefined
  property real mirrorStrength: 1
  property real waveAmpBound: 0
  property bool breachOn: false
  property int breachRate: 30
  property var breachState: ({
      in: 4
    })
  property var splashTarget: null
  property real dtLast: 0.016
  property real dtMax: 0
  // Any pool species ships an attack clip (recomputed on pool changes);
  // gates the O(n^2) proximity pass.
  property bool poolAttacks: false
  // Warning gate: one journal line per activation, not per fish.
  property bool modelWarned: false
  // One-way failure gate (sticky until KWin rebuilds the view): a .glb that
  // cannot load switches the school to the sprites. noteModelFailure sets it
  // one turn later, because that call arrives from the holder's own handler
  // and deactivating its Loader right there would delete the caller mid-call;
  // a delegate whose Loader never produced an item sets it at once.
  property bool modelFailed: false
  // Requested quality (resolved kcfg).
  property bool lowQuality: false
  // Both schools paint the sprite fish: requested LowQuality (no .glb attempt
  // at all) OR a load that already failed (assimp missing, undecodable file).
  readonly property bool lowQualityEffective: Quality.lowQualityEffective(aquarium.lowQuality, aquarium.modelFailed)
  // Journal/gate owner: the reflection reports through its leader, so the
  // same missing library logs one line per activation, not one per school.
  readonly property var failureSink: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined ? aquarium.followAquarium.failureSink : aquarium
  readonly property bool simulating: active && !following && fishState.length > 0

  onActiveChanged: active ? fishPlan.initFish() : fishPlan.clearFish()
  onFollowAquariumChanged: if (active)
    fishPlan.initFish()
  onFishCountChanged: if (active && !following)
    fishPlan.initFish()
  onFishSizeChanged: if (active && !following)
    fishPlan.initFish()
  onSeedChanged: if (active && !following)
    fishPlan.initFish()
  onFishPoolChanged: {
    aquarium.noteAttacks();
    if (active && !following) {
      fishPlan.initFish();
    }
  }
  Component.onCompleted: {
    aquarium.noteAttacks();
    active ? fishPlan.initFish() : fishPlan.clearFish();
  }

  // ----------------------------------------------------------------- data ---
  function noteAttacks() {
    let any = false;
    for (const entry of aquarium.fishPool) {
      if (entry && typeof entry.attack === "string" && entry.attack.length > 0) {
        any = true;
        break;
      }
    }
    aquarium.poolAttacks = any;
  }

  // A fish Loader that never produced an item asks for the sprite school:
  // deferred, because the caller sits inside the Loader the gate would
  // deactivate. One line per activation for the whole school.
  function noteModelUnavailable() {
    if (aquarium.modelWarned) {
      return;
    }
    aquarium.modelWarned = true;
    failureGate.restart();
    console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils or assimp missing?); the school switches to sprite fish");
  }

  // One failure message per activation for every fish holder.
  function noteModelFailure(reason) {
    if (aquarium.modelWarned) {
      return;
    }
    aquarium.modelWarned = true;
    failureGate.restart();
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read (assimp missing?): the aquarium switches to sprite fish. Install assimp (optional dependency of qt6-quick3d): Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp6\". Log in again afterwards.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the aquarium switches to sprite fish");
    }
  }

  // Applies the failure gate on the next event-loop turn: noteModelFailure
  // arrives from the holder's own handler, and switching the quality there
  // would deactivate its Loader and delete the caller mid-call. A Timer dies
  // with the scene, so a pending turn never touches a torn-down object.
  Timer {
    id: failureGate
    interval: 0
    repeat: false
    onTriggered: aquarium.modelFailed = true
  }

  // Usable volume walls: face half-planes or drum radius, cut to the water
  // band.
  function volumeWalls() {
    return Volume.volumeWalls(aquarium.volume, aquarium.waterLevel, aquarium.waveAmpBound);
  }

  // Inradius of an already-built walls object (step builds the walls once
  // per tick).
  function inradiusFrom(walls) {
    return Volume.inradiusFrom(walls, aquarium.volume.wallRadius);
  }

  function inradius() {
    return aquarium.inradiusFrom(volumeWalls());
  }

  // Interior column: the band edge on the sphere (same height the volume and
  // the water sheet read), the cap plane everywhere else.
  readonly property bool sphere: aquarium.volume.globeActive === true
  readonly property real interiorHalfHeight: aquarium.sphere ? GlobeGeo.globeBandHalfHeight(aquarium.volume.globeRadius, aquarium.volume.globeCapShare) : aquarium.volume.wallHalfHeight

  function budget() {
    return Volume.budget(aquarium.interiorHalfHeight * 2, aquarium.fishSize);
  }

  function register(index, node, model) {
    const nodes = sceneNodes.slice();
    const models = fishModels.slice();
    nodes[index] = node;
    models[index] = model;
    sceneNodes = nodes;
    fishModels = models;
  }

  // Trim trailing holes: the mirror reads the arrays by index.
  function unregister(index, node) {
    if (sceneNodes[index] !== node) {
      return;
    }
    const nodes = sceneNodes.slice();
    const models = fishModels.slice();
    nodes[index] = null;
    models[index] = null;
    while (nodes.length > 0 && nodes[nodes.length - 1] === null) {
      nodes.pop();
    }
    while (models.length > 0 && models[models.length - 1] === null) {
      models.pop();
    }
    sceneNodes = nodes;
    fishModels = models;
  }

  // --------------------------------------------------------------- plans ---
  // Fish spawn/rest/breach rules and the per-tick Boids step live in their
  // own files; the root keeps the state and the public API.
  AquariumSchoolPlan {
    id: fishPlan
    school: aquarium
  }
  AquariumSchoolStep {
    id: stepRunner
    school: aquarium
    schoolPlan: fishPlan
    splashTarget: aquarium.splashTarget
  }
  function step(dtIn) {
    stepRunner.stepSim(dtIn);
  }

  // --------------------------------------------------------------- school ---
  // Model is the fish count for the activation: a model change recreates
  // every delegate. The delegate lives in its own file.
  Repeater3D {
    model: aquarium.active && !aquarium.following ? aquarium.fishState.length : 0
    delegate: AquariumSchoolFish {
      school: aquarium
    }
  }

  // Fallback fish: a camera-facing quad with the sprite; three colour
  // variants share three materials (one set for both schools).
  AquariumSpriteSet {
    id: sprites
    volume: aquarium.volume
    mirrorStrength: aquarium.mirrorStrength
  }
  readonly property var fishSpriteEuler: sprites.fishSpriteEuler
  readonly property var mirrorSpriteEuler: sprites.mirrorSpriteEuler
  readonly property var fishSpriteMaterials: sprites.fishSpriteMaterials
  function fishSpriteMaterial(index) {
    return sprites.materialAt(index);
  }

  // --------------------------------------------------------------- mirror ---
  // Reflected school copies the leader transforms (bindings only, no second
  // Boids, no second file read).
  AquariumMirror {
    school: aquarium
    leader: aquarium.followAquarium
  }
}
