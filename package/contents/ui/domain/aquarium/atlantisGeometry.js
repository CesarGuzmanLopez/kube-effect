/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis water wall distance (pure JS): distance from (x, z) to the
// nearest wall of the volume (face half-planes / drum radius). The rest of
// the volume geometry lives in domain/common/geometry/hullGeometry.js.

.import "../common/scalars.js" as Scalars

const num = Scalars.num;

// Distance to the nearest wall (face half-planes / drum radius); the swell
// fades to flat inside marginWall so sheets never poke through the faces.
function wallDistance(x, z, walls) {
  const px = num(x, 0);
  const pz = num(z, 0);
  if (walls === null || walls === undefined) {
    return 0;
  }
  if (walls.halfX !== undefined) {
    const hx = num(walls.halfX, 0);
    const hz = num(walls.halfZ, 0);
    return Math.min(hx - Math.abs(px), hz - Math.abs(pz));
  }
  if (walls.cylinder === true) {
    const r = num(walls.radius, 0);
    return r - Math.sqrt(px * px + pz * pz);
  }
  const a = num(walls.apothem, 0);
  const n = Math.floor(num(walls.sides, 0));
  if (n < 3 || a <= 0) {
    return 0;
  }
  let best = a;
  for (let k = 0; k < n; k++) {
    const az = (num(walls.azimuth0, 0)) + k * 360 / n;
    const rad = az * Math.PI / 180;
    const d = a - (px * Math.sin(rad) + pz * Math.cos(rad));
    if (d < best) {
      best = d;
    }
  }
  return best;
}
