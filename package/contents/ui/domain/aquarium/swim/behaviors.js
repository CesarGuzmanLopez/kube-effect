/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis Boids spatial behaviours: wall repulsion, tangential steer,
// vertical envelope and pose output.
.import "../../common/geometry/layerGeometry.js" as LayerGeometry
.import "../../common/geometry/hullGeometry.js" as Hull
.import "../atlantisSwimState.js" as State
.import "./helpers.js" as Helpers

const finiteOr = LayerGeometry.finiteOr;

// Wall repulsion inside a 15 % band of the limit (box / N-gon / drum).
function wallRepulsion(fish, walls, body, out, radius, weight) {
  const x = finiteOr(fish.position.x) === null ? 0 : fish.position.x;
  const z = finiteOr(fish.position.z) === null ? 0 : fish.position.z;
  // Turn away one body radius before the face: the visible body, not just the
  // centre, must stay inside.
  const r = finiteOr(radius);
  const margin = Math.max(6, r !== null ? r : (finiteOr(body) === null ? 0 : body) * 0.55);
  let px = 0;
  let pz = 0;
  let push = 0;
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    // Per-axis band: a fish hugging one wall turns off that axis only, never
    // both.
    const slackX = 1 - Math.abs(x) / hx;
    const slackZ = 1 - Math.abs(z) / hz;
    if (slackX <= 0.15) {
      const pushX = (0.15 - slackX) / 0.15;
      px = -Math.sign(x) * pushX;
      push = pushX;
    }
    if (slackZ <= 0.15) {
      const pushZ = (0.15 - slackZ) / 0.15;
      pz = -Math.sign(z) * pushZ;
      push = Math.max(push, pushZ);
    }
  } else {
    // Polygon and drum steer on the same boundary the containment uses (the
    // inscribed circle); per-face distance leaves the diagonals with push 0.
    const outer = finiteOr(walls.cylinder === true ? walls.radius : walls.apothem);
    const limit = outer - margin;
    if (limit > 0) {
      const band = outer * 0.15;
      const rho = Math.sqrt(x * x + z * z);
      if (rho > limit - band && rho > 0) {
        push = State.clamp((rho - (limit - band)) / band, 0, 1);
        px = -x / rho * push;
        pz = -z / rho * push;
      }
    }
  }
  const w = finiteOr(weight) === null ? State.WALL_WEIGHT : weight;
  Helpers.addNormalized(out, px, 0, pz, w * push);
}

// Tangential steering: near a face, keep the speed and turn parallel to it.
// Returns module scratch: the caller must CONSUME it before the next fish.
const tangentScratch = Qt.vector3d(0, 0, 0);

// Weight of the last tangentialSteer result (the ramp inside the wall band).
let tangentStrength = 0;

function tangentialSteer(fish, walls) {
  tangentScratch.x = 0;
  tangentScratch.y = 0;
  tangentScratch.z = 0;
  tangentStrength = 0;
  if (walls.halfX !== undefined || walls.cylinder === true) {
    return tangentScratch;
  }
  const a = finiteOr(walls.apothem) === null ? 0 : walls.apothem;
  if (!(a > 0)) {
    return tangentScratch;
  }
  let bn = null;
  let bd = -1e9;
  for (const nn of Hull.faceNormals(walls.sides, walls.azimuth0)) {
    const d = fish.position.x * nn.x + fish.position.z * nn.z;
    if (d > bd) {
      bd = d;
      bn = nn;
    }
  }
  if (bn === null || bd <= a * 0.80) {
    return tangentScratch;
  }
  const vn = fish.velocity.x * bn.x + fish.velocity.z * bn.z;
  if (vn <= 0) {
    return tangentScratch;
  }
  const tx = fish.velocity.x - bn.x * vn;
  const tz = fish.velocity.z - bn.z * vn;
  const tl = Math.sqrt(tx * tx + tz * tz);
  if (tl <= 1e-6) {
    return tangentScratch;
  }
  const k = 0.3 * State.clamp((bd - a * 0.80) / (a * 0.15), 0, 1);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) || 1;
  tangentScratch.x = tx / tl * sp * k;
  tangentScratch.z = tz / tl * sp * k;
  tangentStrength = k;
  return tangentScratch;
}

function tangentBehaviour(fish, walls, out, weight) {
  const t = tangentialSteer(fish, walls);
  const w = finiteOr(weight) === null ? State.TANGENT_WEIGHT : weight;
  Helpers.addNormalized(out, t.x, 0, t.z, w * tangentStrength);
}

// Vertical envelope: soft repulsion off the surface and the floor, plus a mild
// pull toward the middle of the water column.
function verticalEnvelope(fish, walls, body, out) {
  const surfaceY = finiteOr(walls.surfaceY);
  const floorY = finiteOr(walls.yMin);
  const topY = finiteOr(walls.yMax);
  const margin = Math.max(20, (finiteOr(body) === null ? 0 : body) * 1.5);
  let vy = 0;
  if (surfaceY !== null && surfaceY - fish.position.y < margin) {
    vy -= (1 - Math.max(0, surfaceY - fish.position.y) / margin) * State.WALL_WEIGHT;
  }
  if (floorY !== null && fish.position.y - floorY < margin) {
    vy += (1 - Math.max(0, fish.position.y - floorY) / margin) * State.WALL_WEIGHT;
  }
  // Centre on the WATER COLUMN (floor..surface), never on walls.yMax: the tank
  // top sits above the surface and would pin the school against it.
  const top = surfaceY !== null ? surfaceY : topY;
  if (floorY !== null && top !== null && top > floorY) {
    vy += State.clamp(((floorY + top) / 2 - fish.position.y) / Math.max(1, top - floorY), -0.5, 0.5) * 0.3;
  }
  out.y += vy;
}

// Fill a caller-owned pose object: Aquarium.step reuses one per fish and reads
// it in the same tick.
function poseInto(pose, fish) {
  pose.position = fish.position;
  pose.velocity = fish.velocity;
  pose.yaw = fish.yaw;
  pose.pitch = fish.pitch;
  return pose;
}
