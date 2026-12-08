/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis aquarium: a glTF school inside the solid, simulated over
// fishState by atlantisSwim.js. Each school is a Repeater3D over a model
// fixed per activation; per-delegate Timers stagger the .glb reads.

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
  // Per-fish live clip (the delegates bind it): replaced on clip changes
  // only, never per tick.
  property var clipNames: []
  // Per-fish animation gain: replaced when a rest starts or ends. A
  // fishState slice would not re-emit (the fish objects keep identity).
  property var fishGains: []
  // Step scratch, allocated once and refilled in place every tick (arrays
  // and pose objects are consumed within the same tick, at 15-30 Hz).
  property var scratchBodies: []
  property var scratchLengths: []
  property var scratchRadii: []
  property var scratchHalfHeights: []
  property var scratchLiveLengths: []
  property var scratchEligible: []
  property var scratchPoses: []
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
  property var breachLog: []
  property var splashTarget: null
  property real dtLast: 0.016
  property real dtMax: 0
  // Any species ships an attack clip (recomputed on pool changes). The
  // shipped pool has none, so the O(n^2) proximity pass stays off.
  property bool poolAttacks: false
  // One warning per activation when the model module is missing.
  property bool modelWarned: false
  // Simple shapes, no .glb (LowQuality, the factory default): both schools
  // paint the sprite fish, so leader and reflection agree.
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

  // One failure message per activation for every fish holder.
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

  // Inradius of an already-built walls object: step builds the walls once
  // per tick and must not pay a second volumeWalls().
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

  // Reused pose slot per fish: filled by Swim.step (or the rest branch) and
  // read by the node write in the same tick, never handed to a later one.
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

  // Drop a fish to the sand: seeded spot near the rim, rest clip and a
  // reduced gain. Spots closer than 1.2 bodies to another rest redraw (4
  // tries); the schedule re-arms either way. Returns whether the clip changed.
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
    // Replace the gains array only: the model and the fish objects stay.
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

  // Leave the sand: scheduled clip, full gain. A wake keeps a tighter line
  // (regain 1.0) than a finished hold (1.5).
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
    // The arc takes 10-20 % of the air under the lid, so the visible body
    // never pokes through the top cap.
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
    // A rebuild resets the clock: a stale dtLast would read as this frame.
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
    // Spawn spacing uses the body estimate (~2x the fitted height) so
    // births never overlap.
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
      // Surge multiplier (1 = cruise) and the bank yaw history (null resets).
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

  // --------------------------------------------------------------- school ---
  // The model is the fish count for the whole activation: a model change
  // resets every delegate.
  Repeater3D {
    model: aquarium.active && !aquarium.following ? aquarium.fishState.length : 0
    delegate: Node {
      id: fishRoot
      required property int index
      // Only the .glb read is staggered (delay grows with the index): the
      // delegate exists from the start, and piling loads into one frame
      // would block the compositor.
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
      // Skinned meshes must never scale non-uniformly: the bones inherit
      // the scale and shear the skin, so they get one uniform factor.
      readonly property bool skinned: entry !== null && entry.skinned === true
      scale: skinned ? Qt.vector3d(variant.height, variant.height, variant.height) : Qt.vector3d(variant.length, 1, variant.width)
      // Isolation: behind a Loader, a missing QtQuick3D.AssetUtils ends
      // only this loader; the rest of the scene keeps painting.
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
      // Zero-dependency fallback: camera-facing sprite quad; the inverse
      // scale cancels the variant scale, so numbers are plain pixels. A
      // holder failing INSIDE asks for it through its own modelFailed flag.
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
      // Register the NODE regardless of the model: Boids writes positions
      // into it, and with LowQuality the loader callbacks never run.
      Component.onCompleted: aquarium.register(fishRoot.index, fishRoot, fishModelLoader.item)
      Component.onDestruction: aquarium.unregister(index, fishRoot)
    }
  }

  // Fallback fish: a camera-facing quad with the CC0 sprite; three colour
  // variants share three materials.
  readonly property var fishSpriteEuler: {
    const n = aquarium.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // Under the mirror's (1,-1,1) a leader billboard faces the wrong way:
  // the quad normal is the parent flip times the local +Z, so the local
  // pitch is asin(n.y) (the leader uses -asin(n.y)); the yaw is unchanged.
  readonly property var mirrorSpriteEuler: {
    const n = aquarium.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // One set of materials for both schools: opacity is the shared
  // mirrorStrength (1 for the leader, the floor fade for the reflection).
  // Mask makes the sprite a depth-written, depth-tested opaque pass.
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

  // Interior.tickAll owns dt: it passes the elapsed time between swim
  // passes (rdt x swimEvery), so stride skips keep px/s constant. The
  // 200 ms clamp only guards a suspended compositor.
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
    // Hoisted per step: budget()/inradius() would re-read the walls.
    const budget = aquarium.budget();
    const inradius = aquarium.inradiusFrom(walls);
    const boost = 1 + 1.6 * aquarium.disturbance;
    // Scratch arrays: resized in place, never allocated per tick.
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
      // Containment uses the REAL post-fit extents of the holder; before
      // the first bounds, the contain-fit box (height x FISH_BODY_ASPECT)
      // is assumed.
      const fish = fishState[i];
      const md = fishModels[i];
      const ex = md !== null && md !== undefined && md.xExtent > 0 ? md.xExtent : 0;
      const ez = md !== null && md !== undefined && md.zExtent > 0 ? md.zExtent : 0;
      const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
      // The sprite fallback has no holder bounds, so it sizes from the
      // budget and the species variant.
      const vh = fish.variant !== null && fish.variant !== undefined && Number.isFinite(fish.variant.height) && fish.variant.height > 0 ? fish.variant.height : 1;
      const spriteSide = budget * Atlantis.FISH_BODY_ASPECT * vh;
      // Contain the VISIBLE body (side x one body height), not the
      // transparent square around it: its half diagonal is what a yawed
      // fish sweeps.
      const bodyHeight = budget * vh;
      const spriteRadius = 0.5 * Math.sqrt(spriteSide * spriteSide + bodyHeight * bodyHeight);
      // Horizontal bounding circle: the containment must clear head and tail.
      const radius = ex > 0 && ez > 0 ? 0.5 * Math.sqrt(ex * ex + ez * ez) : spriteRadius;
      // Vertical half extent: the species body height, which must stay
      // between the floor and the lid.
      const halfHeight = ey > 0 ? 0.5 * ey : bodyHeight * 0.5;
      // Separation distance: the longest visible side.
      const body = ex > 0 || ez > 0 || ey > 0 ? Math.max(ex, ey, ez) : spriteSide;
      bodies[i] = body;
      lengths[i] = body;
      radii[i] = radius;
      halfHeights[i] = halfHeight;
      maxBody = Math.max(maxBody, body);
    }
    // Crowd cap: the tank area bounds the separation each fish can claim;
    // an unsatisfiable separation leaves overlaps anyway.
    const area = Math.PI * inradius * inradius;
    const sepCap = fishState.length > 0 ? 0.42 * Math.sqrt(area / fishState.length) : Infinity;
    for (let i = 0; i < bodies.length; i++) {
      bodies[i] = Math.min(bodies[i], sepCap / 1.4);
    }
    const grid = fishState.length > 8 ? Swim.buildGrid(fishState, Math.max(Swim.PERCEPTION_RADIUS, maxBody * 3)) : null;
    if (breachOn) {
      // Eligible indexes only: the shark and the turtles never leave the
      // water, so they cannot swallow a jump event.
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
    // Fast spin: panic jumps at disturbance * 0.35 per second (dt-scaled),
    // among seeded eligible fish only.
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
    // Jacobi update, seeded shuffled order: steering reads the pre-tick
    // snapshot, so a turn cannot propagate through the school in one frame.
    const order = Swim.beginTick(fishState);
    for (let k = 0; k < order.length; k++) {
      const i = order[k];
      const fish = fishState[i];
      // Surge: armed on every due tick so attempts never queue; the
      // multiplier holds its seeded window, then decays to the cruise.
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
      // A hard shake or a strong push wakes a resting fish; a busy tank
      // never starts a rest.
      if (fish.rest !== null && fish.rest !== undefined && (Swim.restDisturbed(aquarium.disturbance) || Swim.restPushed(fish.position, fish.rest, Swim.REST_PUSH_LIMIT))) {
        endRest(fish, 1.0);
        clipChanged = true;
      }
      // Rest owns the fish before the school, the breach and the clip
      // schedule; a resting or breaching fish is never eligible, and the
      // schedule re-arms on every attempt so busy frames never pile up.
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
      // Cruise breathing: a slow per-fish sine (period 6-15 s). Speed is
      // never keyed to the clip clock, which wraps into repeated surges.
      const phaseMod = 1 + 0.22 * Math.sin(2 * Math.PI * (simNow / Math.max(4, fish.speedPeriod)) + fish.speedPhase);
      // Cruise x breathing x panic x surge: speed multipliers only, never
      // the heading or the containment.
      Swim.step(fish, fishState, walls, levelY, waterLevel, fishSpeed * phaseMod * boost * fish.surge, bodies[i], grid, dt, radii[i], halfHeights[i], aquarium.poseFor(i), true);
      if (wasBreaching && !fish.breach) {
        splash(fish.position.x, fish.position.z, walls.surfaceY);
        if (breachEntry !== undefined && breachEntry !== null && breachEntry.dur === 0) {
          breachEntry.apex = breachMaxY - walls.surfaceY;
          breachEntry.dur = now / 1000 - breachT0;
        }
      }
      // A jump resets the yaw history: the landing must not bank on the arc.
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
    // Clip rotation + proximity attack (data only, seeded): runs after
    // integration, so a clip event never touches trajectories. Bodies fall
    // back to the budget before model bounds are valid.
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
    // The O(n^2) pass runs only when the pool ships attack clips; attacks
    // already started still end in tickAttackEnd above.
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
      // Quaternion composition, not eulerRotation (fixed order YXZ): yaw
      // about world Y, pitch about the fish's own lateral axis, then the
      // per-species roll.
      const yawDeg = Swim.headingToYawDeg(s.yaw * 180 / Math.PI, entry.axis || "Zp");
      // A rotation about +X maps the model forward (+Z) to (0, -sin, cos):
      // a positive angle points the nose DOWN. fish.pitch is the climb
      // angle (negative while ascending), so the node keeps the same sign.
      const pitchDeg = s.pitch * 180 / Math.PI + (entry.pitchOff || 0);
      // Banking: a turn rolls the body in, driven by the yaw rate; a jump
      // resets the history, so the arc never banks the landing.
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
      // FloorMirror's node (scale 1,-1,1 at 2*planeY) is the reflection
      // itself: copy the leader's scale verbatim. A second Y flip here
      // would cancel the flip and the reflected school would swim upright.
      scale: leaderNode !== null ? leaderNode.scale : Qt.vector3d(1, 1, 1)
      // One Loader per reflected fish, parsed only while the leader draws
      // a real model: a copy never loads behind a leader fallback.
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
      // The reflection draws the same fallback, or the mirror shows an
      // empty tank while the leader swims.
      readonly property var leaderFish: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishState[index] !== undefined ? aquarium.followAquarium.fishState[index] : null
      readonly property var variant: leaderFish !== null ? leaderFish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // The reflection copies the leader delegate's OWN state, never the
      // quality knobs: fallback needs the leader shown AND falling back, so
      // a high-quality tank never shows a sprite fish in the mirror.
      readonly property var leaderModelNow: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishModels[index] !== undefined ? aquarium.followAquarium.fishModels[index] : null
      readonly property bool fallback: leaderNode !== null && leaderNode.fallback === true && leaderNode.shown === true
      // Same size as the leader quad (the contain-fit box is the body).
      readonly property real fbLength: aquarium.budget() * Atlantis.FISH_BODY_ASPECT * variant.height
      Node {
        visible: mirrorRoot.fallback
        scale: Qt.vector3d(1 / Math.max(0.01, Math.abs(mirrorRoot.scale.x)), 1, 1 / Math.max(0.01, Math.abs(mirrorRoot.scale.z)))
        // Billboarded for the flipped frame (mirrorSpriteEuler), faded
        // through the shared sprite materials (mirrorStrength).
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
