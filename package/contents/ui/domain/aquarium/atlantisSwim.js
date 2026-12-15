/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/
// Atlantis Boids model: neighbours | behaviours | steering | step | overlap.
// State (Fish/RNG) lives in atlantisSwimState.js, rest in atlantisSwimRest.js,
// world helpers in atlantisSwimWorld.js; the Boids passes live in swim/*
// (neighbors, helpers, behaviors, step, overlap); this facade keeps the Swim.*
// API.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "atlantisSwimWorld.js" as World
.import "atlantisSwimState.js" as State
.import "atlantisSwimRest.js" as Rest
.import "./swim/helpers.js" as Helpers
.import "./swim/neighbors.js" as Neighbors
.import "./swim/behaviors.js" as Behaviors
.import "./swim/step.js" as Step
.import "./swim/overlap.js" as Overlap

const finiteOr = LayerGeometry.finiteOr;
const MAX_FISH = State.MAX_FISH;
const MIN_SPEED = State.MIN_SPEED;
const MAX_SPEED = State.MAX_SPEED;
const PERCEPTION_RADIUS = State.PERCEPTION_RADIUS;
const MIN_DISTANCE = State.MIN_DISTANCE;
const TURN_RATE = State.TURN_RATE;
const STEER_RATE = State.STEER_RATE;
const SEP_WEIGHT = State.SEP_WEIGHT;
const SEEK_WEIGHT = State.SEEK_WEIGHT;
const ALI_WEIGHT = State.ALI_WEIGHT;
const COH_WEIGHT = State.COH_WEIGHT;
const SCHOOL_MIN_FISH = State.SCHOOL_MIN_FISH;
const SCHOOL_ALIGN_BOOST = State.SCHOOL_ALIGN_BOOST;
const SCHOOL_COH_BOOST = State.SCHOOL_COH_BOOST;
const SCHOOL_SPEED_BLEND = State.SCHOOL_SPEED_BLEND;
const WALL_WEIGHT = State.WALL_WEIGHT;
const TANGENT_WEIGHT = State.TANGENT_WEIGHT;
const TARGET_MEAN_SECONDS = State.TARGET_MEAN_SECONDS;
const TARGET_TTL_MIN = State.TARGET_TTL_MIN;
const TARGET_TTL_MAX = State.TARGET_TTL_MAX;
const TARGET_RADIUS_MIN = State.TARGET_RADIUS_MIN;
const TARGET_RADIUS_MAX = State.TARGET_RADIUS_MAX;
const TARGET_ARRIVE = State.TARGET_ARRIVE;
const HEADING_NOISE = State.HEADING_NOISE;
const TOP_K = State.TOP_K;
const TRAIT_MIN = State.TRAIT_MIN;
const TRAIT_MAX = State.TRAIT_MAX;
const TARGET_SPREAD = State.TARGET_SPREAD;
const SCHOOL_FADE = State.SCHOOL_FADE;
const COH_DEAD_ZONE = State.COH_DEAD_ZONE;
const VERTICAL_SHARE = State.VERTICAL_SHARE;
const PITCH_LIMIT = State.PITCH_LIMIT;
function setSeed(value) { return State.setSeed(value); }
function frandom() { return State.frandom(); }
function Fish(index, seed, halfX, halfZ, levelY, waterLevel, species) { return new State.Fish(index, seed, halfX, halfZ, levelY, waterLevel, species); }
function fishProportions(index, seed) { return State.fishProportions(index, seed); }
function bankAngle(yawRateDeg) { return State.bankAngle(yawRateDeg); }
function headingToYawDeg(phiDeg, axis) { return State.headingToYawDeg(phiDeg, axis); }
function unit(x, y, z) { return State.unit(x, y, z); }
const clamp = State.clamp;
function restStep(fish, rest, walls, halfHeight, dt) { return Rest.restStep(fish, rest, walls, halfHeight, dt); }
const REST_PUSH_LIMIT = Rest.REST_PUSH_LIMIT;
function restAllowed(disturbance) { return Rest.restAllowed(disturbance); }
function restDisturbed(disturbance) { return Rest.restDisturbed(disturbance); }
function restPushed(position, rest, limit) { return Rest.restPushed(position, rest, limit); }
function restSpotFree(x, z, pool, minSep, skipIndex) { return Rest.restSpotFree(x, z, pool, minSep, skipIndex); }

const DEFAULT_TRAITS = Step.DEFAULT_TRAITS;

// Tick snapshot, shuffled order and the last scan accumulators stay in the
// shared objects owned by swim/neighbors.js.
const tickSnap = Neighbors.tickSnap;
const tickOrder = Neighbors.tickOrder;
let tickCaptured = false;

function beginTick(pool) {
  const order = Neighbors.beginTick(pool);
  tickCaptured = true;
  return order;
}

const scan = Neighbors.scan;
const nearD = Neighbors.nearD;
const nearVX = Neighbors.nearVX;
const nearVY = Neighbors.nearVY;
const nearVZ = Neighbors.nearVZ;

function scanNeighbors(fish, pool, minDist, reach, snap) { return Neighbors.scanNeighbors(fish, pool, minDist, reach, snap); }
function addNormalized(out, x, y, z, weight) { return Helpers.addNormalized(out, x, y, z, weight); }
function wanderDraw(fish) { return Helpers.wanderDraw(fish); }
function targetLimit(walls, margin) { return Helpers.targetLimit(walls, margin); }
function retarget(fish, walls, limit) { return Helpers.retarget(fish, walls, limit); }
function wallRepulsion(fish, walls, body, out, radius, weight) { return Behaviors.wallRepulsion(fish, walls, body, out, radius, weight); }
const tangentScratch = Behaviors.tangentScratch;
function tangentialSteer(fish, walls) { return Behaviors.tangentialSteer(fish, walls); }
function tangentBehaviour(fish, walls, out, weight) { return Behaviors.tangentBehaviour(fish, walls, out, weight); }
function verticalEnvelope(fish, walls, body, out) { return Behaviors.verticalEnvelope(fish, walls, body, out); }
function poseInto(pose, fish, speed) { return Behaviors.poseInto(pose, fish, speed); }
function step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt, radius, halfHeight, out, useSnapshot) {
  return Step.step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt, radius, halfHeight, out, useSnapshot);
}
function stepAll(pool, walls, levelY, waterLevel, speedMultiplier, bodies, grid, dt, radii, halfHeights, poses) {
  const order = Step.stepAll(pool, walls, levelY, waterLevel, speedMultiplier, bodies, grid, dt, radii, halfHeights, poses);
  tickCaptured = true;
  return order;
}
const MAX_OVERLAP_PASSES = Overlap.MAX_OVERLAP_PASSES;
const _overlapSep = Overlap._overlapSep;
const _overlapBb = Overlap._overlapBb;
const _overlapRr = Overlap._overlapRr;
const _overlapHh = Overlap._overlapHh;
function resolveOverlaps(pool, walls, bodies, radii, halfHeights) { return Overlap.resolveOverlaps(pool, walls, bodies, radii, halfHeights); }

function spawnPoisson(walls, count, bodyLen, draw) { return World.spawnPoisson(walls, count, bodyLen, draw); }

function buildGrid(fishes, cellSize) { return World.buildGrid(fishes, cellSize); }

function gridNeighbors(grid, position, radius) { return World.gridNeighbors(grid, position, radius); }

function startBreach(fish, surfaceY, usableHeight, draw, walls) { return World.startBreach(fish, surfaceY, usableHeight, draw, walls); }

function breachStep(fish, dt, surfaceY, topY, walls, body, radius, halfHeight) { return World.breachStep(fish, dt, surfaceY, topY, walls, body, radius, halfHeight); }

function clampPosition(position, walls, levelY, body, radius, halfHeight) { return World.clampPosition(position, walls, levelY, body, radius, halfHeight); }

function clampPositionInPlace(position, walls, levelY, body, radius, halfHeight) { return World.clampPositionInPlace(position, walls, levelY, body, radius, halfHeight); }
