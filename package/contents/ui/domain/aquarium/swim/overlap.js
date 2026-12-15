/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis Boids pair overlap relaxation pass.
.import "../../common/geometry/layerGeometry.js" as LayerGeometry
.import "../atlantisSwimState.js" as State
.import "../atlantisSwimWorld.js" as World

const finiteOr = LayerGeometry.finiteOr;

// Push each pair closer than the body-scaled minimum apart by half the deficit,
// then re-contain; a breaching or resting fish is exempt. O(n^2) on <= MAX_FISH.
const MAX_OVERLAP_PASSES = 6;

// Reused per-call scratch: JS is single-threaded and this pass never recurses.
const _overlapSep = [];
const _overlapBb = [];
const _overlapRr = [];
const _overlapHh = [];

function resolveOverlaps(pool, walls, bodies, radii, halfHeights) {
  const n = pool ? pool.length : 0;
  let fixed = 0;
  // Per-fish scalars resolved once per call: the pair and containment loops
  // would otherwise re-run finiteOr per fish.
  const sep = _overlapSep;
  const bb = _overlapBb;
  const rr = _overlapRr;
  const hh = _overlapHh;
  sep.length = n;
  bb.length = n;
  rr.length = n;
  hh.length = n;
  for (let i = 0; i < n; i++) {
    const bi = bodies && bodies[i] !== undefined ? finiteOr(bodies[i]) : 0;
    const b = bi === null ? 0 : bi;
    const ri = radii && radii[i] !== undefined ? finiteOr(radii[i]) : null;
    const hi = halfHeights && halfHeights[i] !== undefined ? finiteOr(halfHeights[i]) : null;
    sep[i] = Math.max(State.MIN_DISTANCE, b * 1.4);
    bb[i] = b;
    rr[i] = ri === null ? undefined : ri;
    hh[i] = hi === null ? undefined : hi;
  }
  // Relaxation passes: pushing one pair apart can crowd a third fish. The wall
  // clamp runs INSIDE each pass with the fish's own margin; a late clamp would
  // press separated fish back together along a face.
  for (let pass = 0; pass < MAX_OVERLAP_PASSES; pass++) {
    let moved = 0;
    for (let i = 0; i < n; i++) {
      const a = pool[i];
      for (let j = i + 1; j < n; j++) {
        const b = pool[j];
        // A jump owns its arc (a push would teleport it back under the
        // surface) and a rest owns its sand spot (a push would shove it off).
        if (a.breach || b.breach || a.rest || b.rest) {
          continue;
        }
        const dx = b.position.x - a.position.x;
        const dy = b.position.y - a.position.y;
        const dz = b.position.z - a.position.z;
        const d2 = dx * dx + dy * dy + dz * dz;
        const minSep = Math.max(sep[i], sep[j]);
        if (!(d2 < minSep * minSep)) {
          continue;
        }
        const d = Math.sqrt(d2);
        const push = (minSep - d) / 2;
        let ux = 0;
        let uy = 0;
        let uz = 0;
        if (d > 1e-6) {
          ux = dx / d;
          uy = dy / d;
          uz = dz / d;
        } else {
          const ang = ((i * 31 + j * 17) % 360) * Math.PI / 180;
          ux = Math.cos(ang);
          uz = Math.sin(ang);
        }
        // Push in place (no vector per pair): the axes are independent, so the
        // sequential writes match a vector rebuild.
        a.position.x -= ux * push;
        a.position.y -= uy * push;
        a.position.z -= uz * push;
        b.position.x += ux * push;
        b.position.y += uy * push;
        b.position.z += uz * push;
        fixed++;
        moved++;
      }
    }
    if (moved === 0) {
      break;
    }
    // Contain with the fish's own body margin: body 0 lets the wall press two
    // pushed fish back together.
    for (let i = 0; i < n; i++) {
      const fish = pool[i];
      // A breaching fish keeps its height: only x/z are contained, so y is
      // captured and restored (the clamp writes all axes).
      const py = fish.position.y;
      World.clampPositionInPlace(fish.position, walls, 0, bb[i], rr[i], hh[i]);
      if (fish.breach) {
        fish.position.y = py;
      }
    }
  }
  return fixed;
}
