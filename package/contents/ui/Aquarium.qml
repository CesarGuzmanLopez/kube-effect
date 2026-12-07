/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis aquarium. One school of glTF fish inside the solid.
//
// Ownership is DECLARATIVE: each school (leader, mirror copy) is a Repeater3D
// over a model that stays constant for the whole activation, so Qt creates
// one delegate per fish and never recreates them. Nothing here calls
// createObject/destroy.
//
// The .glb read is the expensive part: one RuntimeLoader per fish in the same
// frame blocks the compositor for seconds. Every delegate therefore starts
// with an empty modelFile and a per-delegate Timer flips it to the real URL
// after a short, growing delay. The Repeater3D model is NEVER changed to grow
// the scene: a model change destroys and recreates every delegate, which
// re-parses every file and restarts every clip.
//
// The data model (positions, velocities, breach) lives in fishState and is
// simulated by atlantisSwim.js; the delegates only display it.
// Sections: properties | data | school | step | mirror | breach.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "atlantisSwim.js" as Swim
import "atlantisBehavior.js" as Behavior
import "atlantisConstants.js" as Atlantis

// qmllint: solid is Cube at runtime; holders/nodes are concrete types.
// qmllint disable missing-property

Node {
  id: aquarium

  required property Node solid

  // ---------------------------------------------------------- properties ---
  property int fishCount: 10
  property int fishSize: 14
  property real fishSpeed: 1.0
  // Fast-spin disturbance 0..1 (ScreenView -> Cube -> Interior): boosts the
  // cruise, starts panic jumps and, at the water layer, grows the swell.
  property real disturbance: 0
  property int seed: 0
  property real waterLevel: 80
  property bool active: false
  property var fishPool: []
  // Registered by the delegates (Qt owns their lifetime).
  property var sceneNodes: []
  property var fishModels: []
  property var fishState: []
  // Per-fish live clip (the delegates bind this array): replaced ONLY on a
  // clip change, so a holder rebuild happens at the event, never per tick.
  property var clipNames: []
  // Per-fish animation gain (the delegates bind this array): the fish objects
  // are the SAME references, so a fishState slice would not re-evaluate their
  // motionGain binding. Replaced only when a rest starts or ends.
  property var fishGains: []
  // Step scratch, allocated once per Aquarium and reused every tick: the
  // Boids pass and the node write fill them in place instead of allocating a
  // handful of arrays (plus one pose object per fish) at 15-30 Hz. Only the
  // entries below the live fish count are read; the pose objects are consumed
  // within the same tick (the node write runs before step returns).
  property var scratchBodies: []
  property var scratchLengths: []
  property var scratchRadii: []
  property var scratchHalfHeights: []
  property var scratchLiveLengths: []
  property var scratchEligible: []
  property var scratchPoses: []
  // Simulation clock (seconds): seeded clip/attack schedules run over this
  // clock, independent of wall time.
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
  property var breachLog: []
  property var splashTarget: null
  property real dtLast: 0.016
  property real dtMax: 0
  // Does any species carry a non-empty attack clip? Recomputed only when the
  // pool changes: the shipped pool sets attack "" everywhere, so the O(n^2)
  // proximity pass would scan every pair each frame for nothing.
  property bool poolAttacks: false
  // One warning per activation when the model module is missing.
  property bool modelWarned: false
  // Simple shapes, no .glb: the factory default (see LowQuality). Both
  // schools paint the sprite fish, so leader and reflection always agree.
  property bool lowQuality: false
  readonly property bool simulating: active && !following && fishState.length > 0

  onActiveChanged: active ? initFish() : clearFish()
  onFollowAquariumChanged: if (active)
    initFish()
  onFishCountChanged: if (active && !following)
    initFish()
  onFishSizeChanged: if (active && !following)
    initFish()
  onSeedChanged: if (active && !following)
    initFish()
  onFishPoolChanged: {
    aquarium.noteAttacks();
    if (active && !following) {
      initFish();
    }
  }
  Component.onCompleted: {
    aquarium.noteAttacks();
    active ? initFish() : clearFish();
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

  // One model-failure message per activation: the fish holders all report the
  // same missing library, and a warning per holder per open filled the journal
  // (1771 lines in the field report). The library hint is named once.
  function noteModelFailure(reason) {
    if (aquarium.modelWarned) {
      return;
    }
    aquarium.modelWarned = true;
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read: install assimp (optional dependency of qt6-quick3d). Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp5\". Log in again afterwards; the school paints sprites until then.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the school paints sprites");
    }
  }

  // Usable volume walls: face half-planes / drum radius + water band.
  function volumeWalls() {
    const s = aquarium.solid;
    const halfY = s.faceSize.height / 2;
    const surfaceY = -halfY + (aquarium.waterLevel / 100) * 2 * halfY;
    const yMin = -halfY + Math.max(10, halfY * 0.08);
    const yMax = Math.max(yMin + 10, Math.min(surfaceY - Math.max(8, halfY * 0.05), surfaceY - Math.max(4, (surfaceY + halfY) * 0.06) - aquarium.waveAmpBound));
    const cyl = s.cylinderActive === true;
    const walls = cyl ? {
      cylinder: true,
      radius: s.cylinderRadius,
      azimuth0: s.faceAzimuth(0)
    } : {
      sides: s.geometryCount,
      apothem: s.faceDistance,
      azimuth0: s.faceAzimuth(0)
    };
    walls.yMin = yMin;
    walls.yMax = yMax;
    walls.surfaceY = surfaceY;
    walls.topY = halfY - 6;
    walls.perception = (cyl ? walls.radius : walls.apothem) * 0.5;
    return walls;
  }

  // Inradius of an ALREADY-BUILT walls object: step() builds the walls once
  // per tick, so it must not pay a second volumeWalls() through inradius().
  function inradiusFrom(walls) {
    let r = walls.cylinder === true ? walls.radius : walls.apothem;
    if (!Number.isFinite(r) || r <= 0) {
      r = aquarium.solid.faceSize.width / 2;
    }
    return r;
  }

  function inradius() {
    return aquarium.inradiusFrom(volumeWalls());
  }

  // Reused pose slot: one object per fish index, filled by Swim.step (or the
  // rest branch) and read by the node write in the SAME tick. It is never
  // handed to a later tick.
  function poseFor(index) {
    let pose = aquarium.scratchPoses[index];
    if (pose === undefined) {
      pose = {
        position: null,
        velocity: null,
        yaw: 0,
        pitch: 0,
        speed: 0
      };
      aquarium.scratchPoses[index] = pose;
    }
    return pose;
  }

  function budget() {
    return aquarium.solid.faceSize.height * (aquarium.fishSize / 100);
  }

  // The species' own rest clip, when the pack ships one.
  function restClip(entry) {
    const clips = entry !== null && entry !== undefined && entry.clips !== undefined ? entry.clips : [];
    for (const name of clips) {
      if (name === "Idle" || name === "idle" || name === "Rest") {
        return name;
      }
    }
    return "";
  }

  // Drop a fish to the sand: a seeded spot near the rim at the seabed height,
  // the species rest clip and a reduced animation gain (the holder slerps its
  // joints toward the rest pose, so a resting fish barely moves). A spot
  // inside 1.2 body lengths of another resting fish is redrawn (4 tries), and
  // a skipped event still re-arms the schedule. Answers whether the clip
  // changed, so the caller refreshes the bindings.
  function startRest(index, fish, walls, halfHeight, now) {
    const rng = fish.behavior.rng;
    const half = Number.isFinite(halfHeight) ? halfHeight : aquarium.budget() * 0.5;
    const minSep = 2.4 * half * Atlantis.FISH_BODY_ASPECT;
    const radius = aquarium.inradiusFrom(walls);
    let spot = null;
    for (let attempt = 0; attempt < 4 && spot === null; attempt++) {
      const az = 2 * Math.PI * rng.next();
      const rad = radius * (0.78 + 0.10 * rng.next());
      const x = Math.cos(az) * rad;
      const z = Math.sin(az) * rad;
      if (Swim.restSpotFree(x, z, fishState, minSep, index)) {
        spot = {
          x: x,
          z: z
        };
      }
    }
    const hold = Number.isFinite(fish.behavior.rest.hold) ? fish.behavior.rest.hold : 4;
    Behavior.restArmed(fish.behavior, now, rng);
    if (spot === null) {
      return false;
    }
    fish.rest = {
      x: spot.x,
      z: spot.z,
      y: walls.yMin + half + 1,
      phase: "descend",
      start: now,
      hold: hold,
      holdLeft: hold
    };
    // Refresh the delegate gain without touching the Repeater3D model: the
    // gains array is replaced, the model and the fish objects stay.
    const gains = fishGains.slice();
    gains[index] = 0.35;
    aquarium.fishGains = gains;
    const clip = restClip(fishPool[index % fishPool.length]);
    if (clip === "" || fish.clipName === clip) {
      return false;
    }
    fish.clipName = clip;
    return true;
  }

  // Leave the sand: back to the scheduled clip, full animation gain and the
  // keep-your-line window, so the fish rejoins the school on its own heading.
  // A wake keeps a tighter line (1.0) than a finished hold (1.5).
  function endRest(fish, regain) {
    fish.rest = null;
    fish.regain = regain === undefined ? 1.5 : regain;
    fish.clipName = fish.behavior.current;
    const gains = fishGains.slice();
    gains[fish.index] = 1;
    aquarium.fishGains = gains;
  }

  // Species that may leap (jump !== false), outside the surface band and not
  // already jumping or resting.
  function breachEligible(index, walls) {
    const f = fishState[index];
    if (!f) {
      return false;
    }
    const entry = fishPool[index % fishPool.length];
    return (entry === undefined || entry.jump !== false) && !f.breach && !f.rest && f.position.y < walls.surfaceY - 10;
  }

  // Start one jump and record its diagnostic entry: shared by the scheduled
  // event and the fast-spin panic.
  function startJump(index, walls, nowMs) {
    const f = fishState[index];
    if (!f) {
      return false;
    }
    // A jump may only use the air under the lid: the arc is 10-20 % of that
    // headroom, so the visible body never pokes through the top cap.
    const md = fishModels[index];
    const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
    const vh = f.variant !== null && f.variant !== undefined && Number.isFinite(f.variant.height) && f.variant.height > 0 ? f.variant.height : 1;
    const half = ey > 0 ? 0.5 * ey : budget() * vh * 0.5;
    const headroom = Math.max(10, walls.topY - walls.surfaceY - half);
    const usable = Math.max(10, Math.min(walls.surfaceY - walls.yMin, headroom));
    const b = Swim.startBreach(f, walls.surfaceY, usable, Swim.frandom);
    b.t0 = nowMs / 1000;
    // Keep the ENTRY, not an index: trimming the log would shift it.
    b.logEntry = {
      fish: index,
      t: b.t0,
      apex: 0,
      dur: 0
    };
    breachLog.push(b.logEntry);
    // Diagnostics only: keep the most recent 64 jumps.
    if (breachLog.length > 64) {
      breachLog.splice(0, breachLog.length - 64);
    }
    f.bankReset = true;
    return true;
  }

  // Data-only rebuild: spawn points and per-fish state, no QML objects.
  function initFish() {
    // A rebuild starts a fresh clock: a stale dtLast from the previous
    // activation would be reported as the current frame.
    aquarium.simClock = 0;
    aquarium.dtLast = 0.016;
    aquarium.dtMax = 0;
    if (following) {
      fishState = [];
      clipNames = [];
      fishGains = [];
      return;
    }
    if (fishPool.length === 0 || !active) {
      fishState = [];
      clipNames = [];
      fishGains = [];
      return;
    }
    const walls = volumeWalls();
    const n = Math.max(1, Math.min(fishCount, Swim.MAX_FISH));
    Swim.setSeed(seed);
    const size = budget();
    let rs = (seed * 7919 + 1) & 0x7fffffff;
    function draw() {
      rs = (rs * 1103515245 + 12345) & 0x7fffffff;
      return rs / 0x80000000;
    }
    // Spawn spacing uses the BODY estimate (a fish is ~2x its fitted height
    // long), not the height: overlapping births are never acceptable.
    const pts = Swim.spawnPoisson(walls, n, size * 2.2, draw);
    const states = [];
    for (let i = 0; i < n; i++) {
      const entry = fishPool[i % fishPool.length];
      const variant = Swim.fishProportions(i, seed);
      const fish = new Swim.Fish(i, seed + i, inradius(), inradius(), (walls.yMin + walls.yMax) / 2, waterLevel, entry.size);
      fish.variant = variant;
      // Seeded clip rotation / attack cooldown: data only (no QML objects).
      fish.behavior = Behavior.init(seed, i, entry.clips, 0);
      fish.clipName = fish.behavior.current;
      fish.clipChanges = 0;
      fish.attackCount = 0;
      fish.rest = null;
      // Surge and banking state: the sprint multiplier (1 = cruise) and the
      // previous yaw the roll rate reads (null resets the history).
      fish.surge = 1;
      fish.surgeLeft = 0;
      fish.bankYaw = null;
      fish.bankReset = true;
      fish.position = Qt.vector3d(pts[i].x, walls.yMin + draw() * (walls.yMax - walls.yMin), pts[i].z);
      states.push(fish);
    }
    const names = [];
    const gains = [];
    for (let i = 0; i < states.length; i++) {
      names.push(states[i].clipName);
      gains.push(1);
    }
    aquarium.clipNames = names;
    aquarium.fishGains = gains;
    fishState = states;
  }

  function clearFish() {
    fishState = [];
    clipNames = [];
    fishGains = [];
  }

  function register(index, node, model) {
    const nodes = sceneNodes.slice();
    const models = fishModels.slice();
    nodes[index] = node;
    models[index] = model;
    sceneNodes = nodes;
    fishModels = models;
  }

  // Trailing holes are trimmed so the registration arrays carry no dead tail
  // (the mirror reads them by index).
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

  // --------------------------------------------------------------- school ---
  // The model is the fish count for the whole activation: Qt creates one
  // delegate per fish and never recreates them (a model change resets all).
  Repeater3D {
    model: aquarium.active && !aquarium.following ? aquarium.fishState.length : 0
    delegate: Node {
      id: fishRoot
      required property int index
      // Progressive appearance WITHOUT touching the Repeater3D model: the
      // delegate is created once and only the .glb read is delayed, so Qt
      // never destroys/recreates the fish (a model change resets them all).
      // The delay grows with the index on purpose (40 fish spread over ~4.8 s):
      // a cap would land the remaining loads in one frame, the exact
      // compositor block the stagger exists to avoid.
      property bool shown: false
      Timer {
        interval: fishRoot.index * 120
        running: aquarium.active
        onTriggered: fishRoot.shown = true
      }
      readonly property var fish: aquarium.fishState[index] !== undefined ? aquarium.fishState[index] : null
      readonly property var entry: aquarium.fishPool.length > 0 ? aquarium.fishPool[index % aquarium.fishPool.length] : null
      readonly property var variant: fish !== null ? fish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // A skeleton-driven mesh must NEVER be scaled non-uniformly: the bones
      // inherit the scale, so a wide/tall variant shears the skin and the
      // fins stop matching the clip. Skinned fish get one uniform factor.
      readonly property bool skinned: entry !== null && entry.skinned === true
      scale: skinned ? Qt.vector3d(variant.height, variant.height, variant.height) : Qt.vector3d(variant.length, 1, variant.width)
      // ISOLATION: InteriorModel.qml imports QtQuick3D.AssetUtils. Behind a
      // Loader a missing module ends ONLY this loader; the cube, the caps,
      // the Hull and the HUD keep painting (no 3D fish, one warning).
      Loader {
        id: fishModelLoader
        source: "InteriorModel.qml"
        // Low quality never loads the mesh at all.
        active: !aquarium.lowQuality
        onStatusChanged: {
          if (status === Loader.Error && !aquarium.modelWarned) {
            aquarium.modelWarned = true;
            console.warn("kube-effect: animated models unavailable (QtQuick3D.AssetUtils missing?); the school paints the sprite fish");
          }
        }
        onLoaded: {
          // Bindings, not assignments: the KCM and the schedule change the
          // clip and the gain while the fish swims.
          item.sceneParent = Qt.binding(() => fishRoot);
          item.warningSink = Qt.binding(() => aquarium);
          item.modelFile = Qt.binding(() => fishRoot.shown && fishRoot.entry !== null ? Qt.resolvedUrl("../" + fishRoot.entry.path) : "");
          item.clipName = Qt.binding(() => aquarium.clipNames[fishRoot.index] !== undefined ? aquarium.clipNames[fishRoot.index] : (fishRoot.entry !== null && fishRoot.entry.clips !== undefined && fishRoot.entry.clips.length > 0 ? fishRoot.entry.clips[0] : ""));
          item.motionGain = Qt.binding(() => aquarium.fishGains[fishRoot.index] !== undefined ? aquarium.fishGains[fishRoot.index] : 1);
          item.playback = Qt.binding(() => fishRoot.entry !== null ? fishRoot.entry.static !== true : false);
          item.fitHeight = Qt.binding(() => aquarium.budget() * fishRoot.variant.height);
          item.fitWidth = Qt.binding(() => aquarium.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height);
          item.fitDepth = Qt.binding(() => aquarium.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height);
          item.spinActive = Qt.binding(() => false);
          item.mirrorCopy = Qt.binding(() => false);
          item.phaseOffset = Qt.binding(() => aquarium.fishState.length > 0 ? fishRoot.index / aquarium.fishState.length : 0);
          aquarium.register(fishRoot.index, fishRoot, fishModelLoader.item);
        }
        onItemChanged: aquarium.register(fishRoot.index, fishRoot, fishModelLoader.item)
      }
      // Zero-dependency fish: a camera-facing sprite quad from the built-in
      // meshes, the same picture the reflection draws. The inverse scale
      // cancels the delegate's non-uniform variant scale, so the numbers are
      // plain pixels. LowQuality never loads the holder at all; a holder that
      // fails INSIDE (assimp missing, undecodable file) reaches
      // RuntimeLoader.Error long after this QML Loader reached Ready, so its
      // own modelFailed flag is what asks for the sprite.
      readonly property bool fallback: aquarium.lowQuality || fishModelLoader.status === Loader.Error || (fishModelLoader.item !== null && fishModelLoader.item.modelFailed === true)
      readonly property real fbLength: aquarium.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height
      Node {
        id: fallbackFish
        visible: fishRoot.fallback && fishRoot.shown
        scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(fishRoot.scale.x)), 1, 1 / Math.max(0.01, Math.abs(fishRoot.scale.z)))
        // 2D sprite: the quad always faces the camera, so the fish keeps its
        // size and never turns edge-on. The reflection draws the same quad
        // with mirrorSpriteEuler, so both schools show one picture.
        Model {
          source: "#Rectangle"
          pickable: false
          castsShadows: false
          receivesShadows: false
          eulerRotation: aquarium.fishSpriteEuler
          scale: Qt.vector3d(fishRoot.fbLength / 100, fishRoot.fbLength / 100, 1)
          materials: aquarium.fishSpriteMaterial(fishRoot.index)
        }
      }
      // Register the NODE regardless of the model: the Boids writes the
      // position into it, and with LowQuality the loader never loads (so its
      // callbacks never run) — without this every fish sat at the centre.
      Component.onCompleted: aquarium.register(fishRoot.index, fishRoot, fishModelLoader.item)
      Component.onDestruction: aquarium.unregister(index, fishRoot)
    }
  }

  // 2D fallback fish: a camera-facing quad with the generated CC0 sprite.
  // Three colour variants share three materials.
  readonly property var fishSpriteEuler: {
    const n = aquarium.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // The reflection lives under the mirror node scaled (1, -1, 1), so a
  // billboard built for the leader faces the wrong way there. The quad's
  // normal is the parent flip times the local +Z: to keep it on the camera
  // direction n the local pitch must be asin(n.y) (the leader's -asin(n.y)
  // mirrored through the Y flip); the yaw is unchanged.
  readonly property var mirrorSpriteEuler: {
    const n = aquarium.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // BLEND, with the shared mirrorStrength as the opacity: the same materials
  // paint the leader (1) and its reflection (the floor fade). An alpha-test
  // (MASK) pass was tried and the whole school vanished, so the sprite art is
  // kept in the transparent pass; the corner seam that made a fish show over
  // the desktop is prevented by the containment (inscribed circle), not here.
  readonly property var fishSpriteMaterials: [fishSpriteMat0, fishSpriteMat1, fishSpriteMat2]
  function fishSpriteMaterial(index) {
    return aquarium.fishSpriteMaterials[Math.abs(Math.floor(Number(index) || 0)) % 3];
  }
  Texture {
    id: fishSpriteTex0
    source: Qt.resolvedUrl("../backgrounds/fish-1.png")
  }
  Texture {
    id: fishSpriteTex1
    source: Qt.resolvedUrl("../backgrounds/fish-2.png")
  }
  Texture {
    id: fishSpriteTex2
    source: Qt.resolvedUrl("../backgrounds/fish-3.png")
  }
  PrincipledMaterial {
    id: fishSpriteMat0
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: aquarium.mirrorStrength
    baseColorMap: fishSpriteTex0
  }
  PrincipledMaterial {
    id: fishSpriteMat1
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: aquarium.mirrorStrength
    baseColorMap: fishSpriteTex1
  }
  PrincipledMaterial {
    id: fishSpriteMat2
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: aquarium.mirrorStrength
    baseColorMap: fishSpriteTex2
  }

  // The clock owns dt: Interior.tickAll passes the elapsed time between swim
  // passes (rdt x swimEvery), so the headcount/LOD stride skips keep px/s
  // constant. The 200 ms clamp only guards a suspended compositor; the old
  // self-measured 50 ms clamp silently slowed 13+ fish and LOD 2.
  function step(dtIn) {
    if (!simulating) {
      return;
    }
    const walls = volumeWalls();
    const levelY = (walls.yMin + walls.yMax) / 2;
    const now = Date.now();
    const dt = Math.min(0.2, Math.max(0.001, Number.isFinite(dtIn) ? dtIn : 1 / 62.5));
    dtLast = dt;
    dtMax = Math.max(dtMax, dt);
    aquarium.simClock += dt;
    const simNow = aquarium.simClock;
    // Per-step constants: budget()/inradius() re-read the walls, so they are
    // hoisted out of the per-fish loops (the walls object is already built).
    const budget = aquarium.budget();
    const inradius = aquarium.inradiusFrom(walls);
    const boost = 1 + 1.6 * aquarium.disturbance;
    // Scratch arrays (see the properties): resized in place, never allocated
    // per tick.
    const bodies = aquarium.scratchBodies;
    const lengths = aquarium.scratchLengths;
    const radii = aquarium.scratchRadii;
    const halfHeights = aquarium.scratchHalfHeights;
    const count = fishState.length;
    bodies.length = count;
    lengths.length = count;
    radii.length = count;
    halfHeights.length = count;
    let maxBody = 0;
    for (let i = 0; i < fishState.length; i++) {
      // Collision and containment come from the REAL post-fit extents the
      // holder reports. The contain-fit box is the body (height x
      // height*FISH_BODY_ASPECT), so a species fills it and the extents cover
      // head and tail; until the first bounds exist the same box is assumed.
      const fish = fishState[i];
      const md = fishModels[i];
      const ex = md !== null && md !== undefined && md.xExtent > 0 ? md.xExtent : 0;
      const ez = md !== null && md !== undefined && md.zExtent > 0 ? md.zExtent : 0;
      const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
      // The sprite fallback has no holder bounds: use its own square quad
      // (length x length) and the species height, or the fish leaves the
      // solid at the walls. The glb path keeps the post-fit extents.
      const vh = fish.variant !== null && fish.variant !== undefined && Number.isFinite(fish.variant.height) && fish.variant.height > 0 ? fish.variant.height : 1;
      const spriteSide = budget * Atlantis.FISH_BODY_ASPECT * vh;
      // Contain the VISIBLE body, not the transparent square around it: the
      // art spans the quad width and one body height, so the body box is
      // (side x budget) and its half diagonal is what a yawed fish sweeps.
      // Using the quad circumradius reserved a sphere 40 % bigger and parked
      // the school in the middle of the tank.
      const bodyHeight = budget * vh;
      const spriteRadius = 0.5 * Math.sqrt(spriteSide * spriteSide + bodyHeight * bodyHeight);
      // Horizontal bounding circle of the body as it is REALLY drawn: the
      // containment must clear the head and the tail, not just the centre of mass.
      const radius = ex > 0 && ez > 0 ? 0.5 * Math.sqrt(ex * ex + ez * ez) : spriteRadius;
      // Vertical half extent: the species body height. The sprite art fills
      // one body height of its taller quad, so its own half height is what
      // must stay between the floor and the lid.
      const halfHeight = ey > 0 ? 0.5 * ey : bodyHeight * 0.5;
      // Separation distance: the longest visible side (the body length), or
      // the sprite side while the holder has no bounds.
      const body = ex > 0 || ez > 0 || ey > 0 ? Math.max(ex, ey, ez) : spriteSide;
      bodies[i] = body;
      lengths[i] = body;
      radii[i] = radius;
      halfHeights[i] = halfHeight;
      maxBody = Math.max(maxBody, body);
    }
    // Crowd cap: a separation nobody can satisfy is worse than a smaller
    // one (the relaxation would give up and leave overlaps). The tank area
    // bounds the pair distance each fish can claim.
    const area = Math.PI * inradius * inradius;
    const sepCap = fishState.length > 0 ? 0.42 * Math.sqrt(area / fishState.length) : Infinity;
    for (let i = 0; i < bodies.length; i++) {
      bodies[i] = Math.min(bodies[i], sepCap / 1.4);
    }
    const grid = fishState.length > 8 ? Swim.buildGrid(fishState, Math.max(Swim.PERCEPTION_RADIUS, maxBody * 3)) : null;
    if (breachOn) {
      // Eligible indexes only: the shark and both turtles never leave the
      // water, so an ineligible species can no longer swallow the event (the
      // old retry loop re-armed the timer on its first call and attempts 2-4
      // returned -1).
      const eligible = aquarium.scratchEligible;
      eligible.length = 0;
      for (let i = 0; i < fishState.length; i++) {
        if (breachEligible(i, walls)) {
          eligible.push(i);
        }
      }
      const pick = Behavior.pickEligible(breachState, eligible, breachRate, dt, Swim.frandom);
      if (pick >= 0) {
        startJump(pick, walls, now);
      }
    }
    // Fast spin: the school panics. The chance is per second
    // (disturbance * 0.35) scaled by dt, so the event rate does not depend on
    // the clock; only a seeded ELIGIBLE fish is picked.
    if (aquarium.disturbance > 0.05 && Swim.frandom() < aquarium.disturbance * 0.35 * dt) {
      const n = fishState.length;
      const start = n > 0 ? Math.floor(Swim.frandom() * n) % n : 0;
      for (let k = 0; k < n; k++) {
        const idx = (start + k) % n;
        if (breachEligible(idx, walls)) {
          startJump(idx, walls, now);
          break;
        }
      }
    }
    const poses = aquarium.scratchPoses;
    let clipChanged = false;
    // Jacobi update with a seeded shuffled order: every steering term below
    // reads the PRE-tick snapshot captured here, so a turn cannot propagate
    // through the school inside one frame (no lockstep headings).
    const order = Swim.beginTick(fishState);
    for (let k = 0; k < order.length; k++) {
      const i = order[k];
      const fish = fishState[i];
      // Surge schedule (independent of the cube): armed on every due tick so
      // attempts never queue; the multiplier holds for its seeded window and
      // decays back to the cruise afterwards.
      if (Behavior.surgeDue(fish.behavior, simNow)) {
        Behavior.surgeArmed(fish.behavior, simNow, fish.behavior.rng);
        fish.surgeLeft = fish.behavior.surge.hold;
        fish.surge = fish.behavior.surge.mult;
      }
      if (fish.surgeLeft > 0) {
        fish.surgeLeft = Math.max(0, fish.surgeLeft - dt);
        fish.surge = fish.behavior.surge.mult;
      } else if (fish.surge > 1.0001) {
        fish.surge = 1 + (fish.surge - 1) * Math.exp(-dt / 0.3);
      } else {
        fish.surge = 1;
      }
      // A hard shake wakes the fish; a busy tank never starts a rest. The
      // sand spot also keeps its distance from the other resting fish
      // (startRest enforces it).
      if (fish.rest !== null && fish.rest !== undefined && (Swim.restDisturbed(aquarium.disturbance) || Swim.restPushed(fish.position, fish.rest, Swim.REST_PUSH_LIMIT))) {
        endRest(fish, 1.0);
        clipChanged = true;
      }
      // Rest owns the fish before anything else: the school, the breach and
      // the clip schedule stay out of its way while it is on the sand. The
      // schedule is re-armed on every attempt, so a busy frame cannot pile
      // attempts up; a resting or breaching fish is never eligible.
      if ((fish.rest === null || fish.rest === undefined) && !fish.breach && Swim.restAllowed(aquarium.disturbance) && Behavior.restDue(fish.behavior, simNow)) {
        if (startRest(i, fish, walls, halfHeights[i], simNow)) {
          clipChanged = true;
        }
      }
      if (fish.rest !== null && fish.rest !== undefined) {
        if (Swim.restStep(fish, fish.rest, walls, halfHeights[i], dt)) {
          const rv = fish.velocity;
          const restPose = aquarium.poseFor(i);
          restPose.position = fish.position;
          restPose.velocity = rv;
          restPose.yaw = fish.yaw;
          restPose.pitch = fish.pitch;
          restPose.speed = fish.rest.phase === "hold" ? 0 : Math.sqrt(rv.x * rv.x + rv.y * rv.y + rv.z * rv.z);
          continue;
        }
        endRest(fish);
        clipChanged = true;
      }
      const wasBreaching = fish.breach !== null && fish.breach !== undefined;
      // Surface-crossing snapshot: breachStep flips b.out, so the pre-step
      // value is what tells the Aquarium the crossing happened THIS tick.
      const breachWasOut = wasBreaching ? fish.breach.out === true : true;
      const breachMaxY = wasBreaching ? fish.breach.maxY : 0;
      const breachT0 = wasBreaching ? fish.breach.t0 : 0;
      const breachEntry = wasBreaching ? fish.breach.logEntry : undefined;
      // Constant cruise: the clip clock wraps, so any speed modulation keyed
      // to it reads as a repeated surge (small jumps in a loop).
      // Cruise breathing: a slow per-fish sine (period 6-15 s) so a fish
      // accelerates and coasts instead of gliding at one frozen speed.
      const phaseMod = 1 + 0.22 * Math.sin(2 * Math.PI * (simNow / Math.max(4, fish.speedPeriod)) + fish.speedPhase);
      // Cruise x breathing x spin panic x surge: the multipliers only scale
      // the speed, never the heading or the containment.
      Swim.step(fish, fishState, walls, levelY, waterLevel, fishSpeed * phaseMod * boost * fish.surge, bodies[i], grid, dt, radii[i], halfHeights[i], aquarium.poseFor(i), true);
      if (wasBreaching && !fish.breach) {
        splash(fish.position.x, fish.position.z, walls.surfaceY);
        if (breachEntry !== undefined && breachEntry !== null && breachEntry.dur === 0) {
          breachEntry.apex = breachMaxY - walls.surfaceY;
          breachEntry.dur = now / 1000 - breachT0;
        }
      }
      // A jump invalidates the yaw history: the landing must not bank the
      // body with the spike of the arc.
      if (wasBreaching || (fish.breach !== null && fish.breach !== undefined)) {
        fish.bankReset = true;
      }
      // Splash exactly once per crossing, on the tick the flag flips.
      if (fish.breach && !breachWasOut && fish.breach.out) {
        splash(fish.position.x, fish.position.z, walls.surfaceY);
      }
    }
    // Hard non-overlap pass before any node write: two fish never share the
    // same space (the soft separation alone can be overruled by cohesion).
    Swim.resolveOverlaps(fishState, walls, bodies, radii, halfHeights);
    // Clip rotation + proximity attack (data only, seeded): the swimmers are
    // already integrated and de-overlapped, so a clip event never touches the
    // trajectories. Bodies fall back to the size budget before model bounds
    // are valid (so the 1.2-body range still means something).
    const liveLengths = aquarium.scratchLiveLengths;
    liveLengths.length = count;
    for (let i = 0; i < count; i++) {
      liveLengths[i] = lengths[i] > 0 ? lengths[i] : budget * 2;
    }
    for (let i = 0; i < fishState.length; i++) {
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      if (fish.rest !== null && fish.rest !== undefined) {
        continue;
      }
      if (Behavior.tickAttackEnd(fish.behavior, simNow)) {
        fish.clipName = fish.behavior.current;
        fish.clipChanges++;
        clipChanged = true;
      }
      const next = Behavior.tick(fish.behavior, entry.clips, dt, simNow);
      if (next !== "") {
        fish.clipName = next;
        fish.clipChanges++;
        clipChanged = true;
      }
    }
    // Proximity attack (O(n^2)) runs only when some species carries an
    // attack clip: tickAttackEnd above still ends an attack that started.
    if (aquarium.poolAttacks) {
      for (let i = 0; i < fishState.length; i++) {
        const a = fishState[i];
        if (a.breach || a.rest) {
          continue;
        }
        for (let j = i + 1; j < fishState.length; j++) {
          const b = fishState[j];
          if (b.breach || b.rest) {
            continue;
          }
          const dx = a.position.x - b.position.x;
          const dy = a.position.y - b.position.y;
          const dz = a.position.z - b.position.z;
          const distance = Math.sqrt(dx * dx + dy * dy + dz * dz);
          if (!Behavior.inAttackRange(distance, liveLengths[i], liveLengths[j])) {
            continue;
          }
          // Only the fish with more energy (higher cruise speed) may strike.
          const faster = a.speed >= b.speed ? a : b;
          const pairEntry = fishPool[faster.index % fishPool.length];
          const attack = Behavior.tryAttack(faster.behavior, pairEntry.attack, simNow);
          if (attack !== "") {
            faster.clipName = attack;
            faster.attackCount++;
            clipChanged = true;
          }
        }
      }
    }
    if (clipChanged) {
      const names = [];
      for (let i = 0; i < fishState.length; i++) {
        names.push(fishState[i].clipName);
      }
      aquarium.clipNames = names;
    }
    // Direct node write: the swim clock IS the render cadence.
    for (let i = 0; i < fishState.length; i++) {
      const node = sceneNodes[i];
      if (!node) {
        continue;
      }
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      const s = poses[i];
      node.position = fish.position;
      // Quaternion composition, not euler angles: eulerRotation is ordered
      // YXZ, so a yawed fish would pitch/roll about WORLD axes and its lateral
      // tail sway would read as up/down. Yaw about world Y, then pitch about
      // the fish's OWN lateral axis, then the per-species roll.
      const yawDeg = Swim.headingToYawDeg(s.yaw * 180 / Math.PI, entry.axis || "Zp");
      // A rotation about +X maps the model's forward (+Z) to (0, -sin, cos):
      // a POSITIVE angle points the nose DOWN. fish.pitch is the climb angle
      // (negative while ascending, see Swim.step/breachStep), so the node needs
      // the SAME sign: negating it made every breach leave the water tail
      // first and dive back nose-down.
      const pitchDeg = s.pitch * 180 / Math.PI + (entry.pitchOff || 0);
      // Banking: a sharp turn rolls the body into the turn, so the fish reads
      // as swimming instead of sliding. The rate comes from the previous yaw;
      // a jump resets the history (bankReset) so the arc never banks the body.
      let yawRate = 0;
      if (!fish.bankReset && typeof fish.bankYaw === "number") {
        let delta = yawDeg - fish.bankYaw;
        while (delta > 180) {
          delta -= 360;
        }
        while (delta < -180) {
          delta += 360;
        }
        yawRate = delta / Math.max(1e-3, dt);
      }
      fish.bankYaw = yawDeg;
      fish.bankReset = false;
      const bank = Swim.bankAngle(yawRate);
      const yawQ = axisAngle(0, 1, 0, yawDeg);
      const pitchQ = axisAngle(1, 0, 0, pitchDeg);
      const rollQ = axisAngle(0, 0, 1, (entry.roll || 0) + bank);
      node.rotation = yawQ.times(pitchQ).times(rollQ);
    }
  }

  // --------------------------------------------------------------- mirror ---
  // The reflected school copies the leader transforms (no second Boids, no
  // second file read): bindings only, Qt owns the delegates.
  Repeater3D {
    model: aquarium.active && aquarium.following && aquarium.followAquarium !== null && aquarium.followAquarium !== undefined ? aquarium.followAquarium.fishState.length : 0
    delegate: Node {
      id: mirrorRoot
      required property int index
      readonly property var leaderNode: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.sceneNodes[index] !== undefined ? aquarium.followAquarium.sceneNodes[index] : null
      readonly property var leaderModel: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishModels[index] !== undefined ? aquarium.followAquarium.fishModels[index] : null
      position: leaderNode !== null ? leaderNode.position : Qt.vector3d(0, 0, 0)
      rotation: leaderNode !== null ? leaderNode.rotation : Qt.quaternion(1, 0, 0, 0)
      // The whole mirrored Interior already hangs under FloorMirror's node
      // (scale 1, -1, 1 at 2 * planeY): that flip IS the reflection. A second
      // Y flip here cancelled it and the reflected school swam upright. Copy
      // the leader's scale verbatim: the body ends upside down, showing the
      // belly the way a floor mirror must.
      scale: leaderNode !== null ? leaderNode.scale : Qt.vector3d(1, 1, 1)
      // Same isolation as the leader school: one Loader per reflected fish.
      // Its own file is parsed ONLY while the leader draws a real model: a
      // .glb copy is never loaded to sit hidden behind a leader fallback.
      Loader {
        id: mirrorModelLoader
        source: "InteriorModel.qml"
        active: !aquarium.lowQuality && !mirrorRoot.fallback && mirrorRoot.leaderModelNow !== null
        onLoaded: {
          item.sceneParent = Qt.binding(() => mirrorRoot);
          item.warningSink = Qt.binding(() => aquarium);
          item.modelFile = Qt.binding(() => mirrorRoot.leaderModel !== null && mirrorRoot.leaderModel !== undefined ? mirrorRoot.leaderModel.modelFile : "");
          item.playback = Qt.binding(() => false);
          item.mirrorCopy = Qt.binding(() => true);
          item.mirrorStrength = Qt.binding(() => aquarium !== undefined && aquarium !== null ? aquarium.mirrorStrength : 1);
          item.fitHeight = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitHeight : 0);
          item.fitWidth = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitWidth : 0);
          item.fitDepth = Qt.binding(() => mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitDepth : 0);
          item.spinActive = Qt.binding(() => false);
          aquarium.register(mirrorRoot.index, mirrorRoot, mirrorModelLoader.item);
        }
        onItemChanged: aquarium.register(mirrorRoot.index, mirrorRoot, mirrorModelLoader.item)
      }
      // Same zero-dependency fish for the reflection: without it the mirror
      // shows an empty tank while the leader swims.
      readonly property var leaderFish: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishState[index] !== undefined ? aquarium.followAquarium.fishState[index] : null
      readonly property var variant: leaderFish !== null ? leaderFish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // The reflection must show the SAME thing as the leader, never a
      // stand-in the leader does not paint: it copies the leader delegate's
      // OWN state instead of re-answering the quality knobs. shown false
      // covers the 120 ms stagger (leader still loading, so nothing to
      // reflect yet); fallback true covers LowQuality AND a holder that
      // failed inside (assimp missing). Both are false while the leader
      // draws a real .glb, which is what keeps sprite fish out of a
      // high-quality tank.
      readonly property var leaderModelNow: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishModels[index] !== undefined ? aquarium.followAquarium.fishModels[index] : null
      readonly property bool fallback: leaderNode !== null && leaderNode.fallback === true && leaderNode.shown === true
      // Same size as the leader quad: the contain-fit box is the body, so
      // the sprite reads at the fish's visible height.
      readonly property real fbLength: aquarium.budget() * Atlantis.FISH_BODY_ASPECT * variant.height
      Node {
        visible: mirrorRoot.fallback
        scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(mirrorRoot.scale.x)), 1, 1 / Math.max(0.01, Math.abs(mirrorRoot.scale.z)))
        // The SAME camera-facing sprite as the leader, billboarded for the
        // flipped frame (mirrorSpriteEuler) and faded with the floor through
        // the shared sprite materials (aquarium.mirrorStrength).
        Model {
          source: "#Rectangle"
          pickable: false
          castsShadows: false
          receivesShadows: false
          eulerRotation: aquarium.mirrorSpriteEuler
          scale: Qt.vector3d(mirrorRoot.fbLength / 100, mirrorRoot.fbLength / 100, 1)
          materials: aquarium.fishSpriteMaterial(mirrorRoot.index)
        }
      }
      Component.onCompleted: aquarium.register(index, mirrorRoot, mirrorModelLoader.item)
      Component.onDestruction: aquarium.unregister(index, mirrorRoot)
    }
  }

  // Unit quaternion for a rotation of 'deg' about the given axis.
  function axisAngle(x, y, z, deg) {
    const half = deg * Math.PI / 360;
    const s = Math.sin(half);
    return Qt.quaternion(Math.cos(half), x * s, y * s, z * s);
  }

  // --------------------------------------------------------------- breach ---
  function splash(x, z, surfaceY) {
    if (splashTarget) {
      splashTarget.splash(x, z, surfaceY, 3);
    }
  }
}
