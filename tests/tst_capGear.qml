/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap

// Folded-star lid: a 2N gear fan alternating the ring corners (joint
// azimuths) and the crease (panel-centre azimuths), flat at y = 0.
TestCase {
  name: "CapGear"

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

  function test_gear_alternates_ring_and_crease() {
    const outer = 300;
    const inner = 120;
    const sides = 4;
    const step = 2 * Math.PI / sides;
    const g = Cap.capGearGeometry(outer, inner, sides, 450);
    compare(g.positions.length, 1 + 2 * sides);
    compare(g.uvs.length, 1 + 2 * sides);
    compare(g.indexes.length, 2 * sides * 3);
    fuzzyCompare(g.positions[0].x, 0, 1e-9);
    fuzzyCompare(g.positions[0].z, 0, 1e-9);
    for (let k = 0; k < sides; ++k) {
      const crease = g.positions[1 + 2 * k];
      const ring = g.positions[2 + 2 * k];
      fuzzyCompare(Math.hypot(crease.x, crease.z), inner, 1e-4);
      fuzzyCompare(Math.hypot(ring.x, ring.z), outer, 1e-4);
      fuzzyCompare(crease.y, 0, 1e-6);
      fuzzyCompare(ring.y, 0, 1e-6);
      fuzzyCompare(g.normals[1 + 2 * k].y, 1, 1e-6);
      // Crease at the panel centre k*step, ring at the joint k+0.5.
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

  function test_gear_rejects_degenerate_input() {
    compare(Cap.capGearGeometry(0, 50, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(100, 0, 4, 10).positions.length, 0);
    // An inner radius at or past the outer one is not a fold.
    compare(Cap.capGearGeometry(100, 100, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(100, 120, 4, 10).positions.length, 0);
    compare(Cap.capGearGeometry(100, 50, 2, 10).positions.length, 0);
    compare(Cap.capGearGeometry(100, 50, 4, 0).positions.length, 0);
  }

}
