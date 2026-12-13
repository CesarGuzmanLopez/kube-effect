/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Folded-star lid: a fan that walks the folded WALL (crease, panel corner,
// ring corner, next corner) so it stays flush with the glass and still closes
// the gap between panels; glued panels collapse to the 2N gear. Flat at y = 0.
TestCase {
  name: "CapGear"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property real halfHeight: 450

  function wrapPi(angle) {
    let a = angle;
    while (a > Math.PI) {
      a -= 2 * Math.PI;
    }
    while (a < -Math.PI) {
      a += 2 * Math.PI;
    }
    return a;
  }

  // The three radii the wall and the ring give the lid, for one layout.
  function gearFor(n, tent, gap) {
    return {
      outer: Star.starOuterRadius(faceWidth, n, tent, gap),
      inner: Star.starInnerRadius(faceWidth, n, tent, gap),
      corner: Star.starPanelCornerRadius(faceWidth, n, tent, gap),
      angle: Star.starPanelCornerAngle(faceWidth, n, tent, gap)
    };
  }

  function build(n, gear) {
    return Cap.capGearGeometry(gear.inner, gear.outer, gear.corner, gear.angle, n, halfHeight);
  }

  // Distance from a point to the lid's ring boundary (x/z).
  function boundaryDistance(g, x, z) {
    let best = 1e9;
    const m = g.positions.length - 1;
    for (let i = 0; i < m; ++i) {
      const a = g.positions[1 + i];
      const b = g.positions[1 + (i + 1) % m];
      const dx = b.x - a.x;
      const dz = b.z - a.z;
      const len2 = dx * dx + dz * dz;
      const t = len2 > 0 ? Math.min(1, Math.max(0, ((x - a.x) * dx + (z - a.z) * dz) / len2)) : 0;
      best = Math.min(best, Math.hypot(a.x + t * dx - x, a.z + t * dz - z));
    }
    return best;
  }

  // Point-in-polygon (ray casting on x/z) over the fan's ring vertices.
  function covered(g, x, z) {
    let inside = false;
    const m = g.positions.length - 1;
    for (let i = 0, j = m - 1; i < m; j = i++) {
      const a = g.positions[1 + i];
      const b = g.positions[1 + j];
      if ((a.z > z) !== (b.z > z) && x < (b.x - a.x) * (z - a.z) / (b.z - a.z) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }

  function test_glued_gear_alternates_ring_and_crease() {
    const sides = 4;
    const tent = 20;
    const gear = gearFor(sides, tent, 0);
    // Glued: the panel corner IS the ring vertex (same radius, half a slot).
    fuzzyCompare(gear.corner, gear.outer, 1e-9);
    fuzzyCompare(gear.angle, Math.PI / sides, 1e-9);
    const g = build(sides, gear);
    compare(g.positions.length, 1 + 2 * sides);
    compare(g.uvs.length, 1 + 2 * sides);
    compare(g.indexes.length, 2 * sides * 3);
    fuzzyCompare(g.positions[0].x, 0, 1e-9);
    fuzzyCompare(g.positions[0].z, 0, 1e-9);
    const step = 2 * Math.PI / sides;
    for (let k = 0; k < sides; ++k) {
      const crease = g.positions[1 + 2 * k];
      const ring = g.positions[2 + 2 * k];
      fuzzyCompare(Math.hypot(crease.x, crease.z), gear.inner, 1e-4);
      fuzzyCompare(Math.hypot(ring.x, ring.z), gear.outer, 1e-4);
      fuzzyCompare(crease.y, 0, 1e-6);
      fuzzyCompare(ring.y, 0, 1e-6);
      fuzzyCompare(g.normals[1 + 2 * k].y, 1, 1e-6);
      fuzzyCompare(wrapPi(Math.atan2(crease.x, crease.z) - step * k), 0, 1e-6);
      fuzzyCompare(wrapPi(Math.atan2(ring.x, ring.z) - step * (k + 0.5)), 0, 1e-6);
    }
    // UVs are planar over the outer radius and stay in [0, 1].
    for (let i = 0; i < g.uvs.length; ++i) {
      verify(g.uvs[i].x >= 0 && g.uvs[i].x <= 1);
      verify(g.uvs[i].y >= 0 && g.uvs[i].y <= 1);
    }
    // Every fan triangle winds CCW seen from +Y.
    for (let t = 0; t < g.indexes.length; t += 3) {
      const a = g.positions[g.indexes[t]];
      const b = g.positions[g.indexes[t + 1]];
      const c = g.positions[g.indexes[t + 2]];
      const crossY = (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z);
      verify(crossY > 0);
    }
  }

  function test_gapped_lid_is_flush_with_the_wall() {
    for (const n of [3, 4, 5, 7, 9]) {
      const tent = Star.starTentDegrees(faceWidth, n, 20);
      for (const gap of [80, 200]) {
        const gear = gearFor(n, tent, gap);
        verify(gear.corner < gear.outer, "corner inside the ring vertex N=" + n);
        verify(gear.angle < Math.PI / n, "corner before the joint N=" + n);
        const g = build(n, gear);
        // One crease + two corners + one ring corner per panel.
        compare(g.positions.length, 1 + 4 * n, "N=" + n + " g=" + gap);
        compare(g.indexes.length, 4 * n * 3);
        const step = 2 * Math.PI / n;
        for (let k = 0; k < n; ++k) {
          const crease = g.positions[1 + 4 * k];
          const right = g.positions[2 + 4 * k];
          const joint = g.positions[3 + 4 * k];
          const left = g.positions[4 + 4 * k];
          fuzzyCompare(Math.hypot(crease.x, crease.z), gear.inner, 0.05, "crease N=" + n);
          fuzzyCompare(Math.hypot(right.x, right.z), gear.corner, 0.05, "corner N=" + n);
          fuzzyCompare(Math.hypot(joint.x, joint.z), gear.outer, 0.05, "ring vertex N=" + n);
          fuzzyCompare(Math.hypot(left.x, left.z), gear.corner, 0.05, "next corner N=" + n);
          fuzzyCompare(wrapPi(Math.atan2(crease.x, crease.z) - step * k), 0, 1e-5);
          fuzzyCompare(wrapPi(Math.atan2(joint.x, joint.z) - step * (k + 0.5)), 0, 1e-5);
          // The wall's top edge (crease -> panel corner) IS the lid boundary,
          // so no crack opens between the glass and the closing surface.
          for (const f of [0, 0.25, 0.5, 0.75, 1]) {
            const sx = crease.x + (right.x - crease.x) * f;
            const sz = crease.z + (right.z - crease.z) * f;
            verify(boundaryDistance(g, sx, sz) < 0.1, "wall edge off the lid N=" + n + " g=" + gap + " panel=" + k + " f=" + f);
          }
          // The panel side is covered (a point just inside the glass).
          verify(covered(g, 0.99 * right.x, 0.99 * right.z), "corner inside N=" + n);
          // The joint pokes past the panel corners: the gap stays closed.
          const cornerArc = Math.hypot(right.x, right.z);
          verify(Math.hypot(joint.x, joint.z) > cornerArc + 1, "lid covers the gap N=" + n);
        }
        // No fan triangle is inverted or degenerate.
        for (let t = 0; t < g.indexes.length; t += 3) {
          const a = g.positions[g.indexes[t]];
          const b = g.positions[g.indexes[t + 1]];
          const c = g.positions[g.indexes[t + 2]];
          const crossY = (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z);
          verify(crossY > 0, "winding N=" + n + " g=" + gap);
        }
      }
    }
  }

  function test_gap_widens_the_lid_without_touching_the_fold() {
    const n = 5;
    const tent = Star.starTentDegrees(faceWidth, n, 20);
    const glued = gearFor(n, tent, 0);
    const gapped = gearFor(n, tent, 200);
    // The fold keeps its depth; the ring and the corner grow with the gap.
    const depth = Star.starCreaseDepth(faceWidth, tent);
    fuzzyCompare(Star.starRingRadius(faceWidth, n, tent, 0) - glued.inner, depth, 1e-6);
    fuzzyCompare(Star.starRingRadius(faceWidth, n, tent, 200) - gapped.inner, depth, 1e-6);
    verify(gapped.outer > glued.outer);
    verify(gapped.corner > glued.corner);
    verify(gapped.inner > glued.inner);
  }

  function test_lid_is_mirror_symmetric_for_the_south_side() {
    // The bottom cap is the SAME mesh turned 180 deg about Z, i.e. azimuth
    // phi -> -phi on the y = 0 lid. The vertex set must be invariant under
    // that or the south lid would not line up with the south wall.
    for (const n of [3, 5, 6, 8]) {
      const tent = Star.starTentDegrees(faceWidth, n, 20);
      for (const gap of [0, 80, 200]) {
        const g = build(n, gearFor(n, tent, gap));
        const m = g.positions.length - 1;
        for (let i = 0; i < m; ++i) {
          const p = g.positions[1 + i];
          let best = 1e9;
          for (let j = 0; j < m; ++j) {
            const q = g.positions[1 + j];
            best = Math.min(best, Math.hypot(q.x + p.x, q.z - p.z));
          }
          verify(best < 0.05, "mirror N=" + n + " g=" + gap + " i=" + i + " d=" + best);
        }
      }
    }
  }

  function test_gear_rejects_degenerate_input() {
    compare(Cap.capGearGeometry(0, 100, 100, 0.3, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(50, 0, 100, 0.3, 4, 10).positions.length, 0);
    // An inner radius at or past the joint one is not a fold.
    compare(Cap.capGearGeometry(100, 100, 100, 0.3, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(120, 100, 100, 0.3, 4, 10).positions.length, 0);
    // A corner past the ring vertex, a zero corner or a zero angle is garbage.
    compare(Cap.capGearGeometry(50, 100, 120, 0.3, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(50, 100, 0, 0.3, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(50, 100, 90, 0, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(50, 100, 90, 0.3, 2, 10).positions.length, 0);
    compare(Cap.capGearGeometry(50, 100, 90, 0.3, 4, 0).positions.length, 0);
  }
}
