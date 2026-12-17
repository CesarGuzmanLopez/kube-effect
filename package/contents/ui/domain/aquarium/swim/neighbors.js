/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis Boids neighbour scan: one pool scan fills every accumulator.
.import "../atlantisSwimState.js" as State

const TOP_K = State.TOP_K;

// JACOBI UPDATE: every fish reads the same pre-tick snapshot and the pool is
// walked in seeded shuffled order, so no fish sees this tick's turns.
const tickSnap = {
  count: 0,
  x: [],
  y: [],
  z: [],
  vx: [],
  vy: [],
  vz: [],
  yaw: [],
  speed: [],
  species: []
};

const tickOrder = [];

// Capture the pool and return this tick's shuffled visit order (seeded
// Fisher-Yates over the index array).
let tickCaptured = false;

function beginTick(pool) {
  const n = pool ? pool.length : 0;
  tickOrder.length = n;
  tickSnap.count = n;
  tickSnap.x.length = n;
  tickSnap.y.length = n;
  tickSnap.z.length = n;
  tickSnap.vx.length = n;
  tickSnap.vy.length = n;
  tickSnap.vz.length = n;
  tickSnap.yaw.length = n;
  tickSnap.speed.length = n;
  tickSnap.species.length = n;
  for (let i = 0; i < n; i++) {
    const f = pool[i];
    tickSnap.x[i] = f.position.x;
    tickSnap.y[i] = f.position.y;
    tickSnap.z[i] = f.position.z;
    tickSnap.vx[i] = f.velocity.x;
    tickSnap.vy[i] = f.velocity.y;
    tickSnap.vz[i] = f.velocity.z;
    tickSnap.yaw[i] = f.yaw;
    tickSnap.speed[i] = f.speed;
    tickSnap.species[i] = f.species;
    tickOrder[i] = i;
  }
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(State.frandom() * (i + 1));
    const tmp = tickOrder[i];
    tickOrder[i] = tickOrder[j];
    tickOrder[j] = tmp;
  }
  tickCaptured = true;
  return tickOrder;
}

// Snapshot for a step call: the captured one only when the caller asked.
function snapshotFor(useSnapshot) {
  return useSnapshot === true && tickCaptured ? tickSnap : null;
}

// One pool scan fills every accumulator (separation, school statistics, the
// cohesion centroid and the TOP_K headings): order-independent sums.
const scan = {
  sx: 0,
  sy: 0,
  sz: 0,
  crowd: 0,
  ax: 0,
  ay: 0,
  az: 0,
  weight: 0,
  cx: 0,
  cy: 0,
  cz: 0,
  count: 0,
  species: 0,
  speedSum: 0,
  vxSum: 0,
  vzSum: 0
};

const nearD = [0, 0, 0, 0, 0, 0];

const nearVX = [0, 0, 0, 0, 0, 0];

const nearVY = [0, 0, 0, 0, 0, 0];

const nearVZ = [0, 0, 0, 0, 0, 0];

// Neighbours read the tick snapshot when the caller passed one, else live state.
function scanNeighbors(fish, pool, minDist, reach, snap) {
  scan.sx = 0;
  scan.sy = 0;
  scan.sz = 0;
  scan.crowd = 0;
  scan.ax = 0;
  scan.ay = 0;
  scan.az = 0;
  scan.weight = 0;
  scan.cx = 0;
  scan.cy = 0;
  scan.cz = 0;
  scan.count = 0;
  scan.species = 0;
  scan.speedSum = 0;
  scan.vxSum = 0;
  scan.vzSum = 0;
  for (let q = 0; q < TOP_K; q++) {
    nearD[q] = Infinity;
    nearVX[q] = 0;
    nearVY[q] = 0;
    nearVZ[q] = 0;
  }
  const min2 = minDist * minDist;
  for (let k = 0; k < pool.length; k++) {
    const o = pool[k];
    if (o.index === fish.index) {
      continue;
    }
    const use = snap !== null && snap !== undefined && o.index >= 0 && o.index < snap.count;
    const ox = use ? snap.x[o.index] : o.position.x;
    const oy = use ? snap.y[o.index] : o.position.y;
    const oz = use ? snap.z[o.index] : o.position.z;
    const ovx = use ? snap.vx[o.index] : o.velocity.x;
    const ovy = use ? snap.vy[o.index] : o.velocity.y;
    const ovz = use ? snap.vz[o.index] : o.velocity.z;
    const oyaw = use ? snap.yaw[o.index] : o.yaw;
    const ospecies = use ? snap.species[o.index] : o.species;
    const ospeed = use ? snap.speed[o.index] : o.speed;
    const dx = fish.position.x - ox;
    const dy = fish.position.y - oy;
    const dz = fish.position.z - oz;
    const d2 = dx * dx + dy * dy + dz * dz;
    const d = Math.sqrt(d2);
    // Separation: away from every neighbour closer than minDist, weighted by
    // the crowd (d == 0 has no direction and only crowds).
    if (d2 < min2) {
      const w = (minDist - d) / minDist;
      if (d > 1e-9) {
        scan.sx += dx / d * w;
        scan.sy += dy / d * w;
        scan.sz += dz / d * w;
      }
      scan.crowd += w;
    }
    // Alignment is TOPOLOGICAL: the nearest TOP_K inside reach, never everyone
    // in a radius (a global average turns the whole school as one).
    if (d <= reach) {
      let slot = TOP_K;
      for (let q = 0; q < TOP_K; q++) {
        if (d < nearD[q]) {
          slot = q;
          break;
        }
      }
      if (slot < TOP_K) {
        for (let q = TOP_K - 1; q > slot; q--) {
          nearD[q] = nearD[q - 1];
          nearVX[q] = nearVX[q - 1];
          nearVY[q] = nearVY[q - 1];
          nearVZ[q] = nearVZ[q - 1];
        }
        nearD[slot] = d;
        nearVX[slot] = ovx;
        nearVY[slot] = ovy;
        nearVZ[slot] = ovz;
      }
    }
    scan.cx += ox;
    scan.cy += oy;
    scan.cz += oz;
    scan.count++;
    if (ospecies === fish.species) {
      scan.species++;
      scan.speedSum += ospeed;
      // The school heading comes from the velocity; a stationary neighbour
      // contributes its yaw rather than a zero vector.
      const still = Math.abs(ovx) + Math.abs(ovz) < 1e-9;
      scan.vxSum += still ? Math.cos(oyaw) : ovx;
      scan.vzSum += still ? Math.sin(oyaw) : ovz;
    }
  }
  // Equal-weight heading average of the selected neighbours.
  for (let q = 0; q < TOP_K; q++) {
    if (nearD[q] < Infinity) {
      scan.ax += nearVX[q];
      scan.ay += nearVY[q];
      scan.az += nearVZ[q];
      scan.weight++;
    }
  }
}
