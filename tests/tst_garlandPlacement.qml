/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/christmas/garlandPlan.js" as Garland

TestCase {
  name: "GarlandPlacement"

  function test_garland_drum_ring_and_helix() {
    const ring = Garland.rimCorners(true, 100, 0.9, 4, 80, 0);
    compare(ring.length, 8);
    verify(Math.abs(ring[0].x - 90) < 1e-9);
    verify(Math.abs(ring[0].z) < 1e-9);
    // The helix stays outside the tree half width at every step.
    const bulb = Garland.helixPos(0, 40, 200, -100, 90);
    verify(Math.abs(bulb.x - 94) < 1e-9);
    verify(Math.abs(bulb.y - (-100 + 20)) < 1e-9);
    verify(Math.abs(bulb.z) < 1e-9);
    const tip = Garland.helixPos(39, 40, 200, -100, 90);
    verify(Math.hypot(tip.x, tip.z) > 90);
  }

  function test_garland_row_frame_and_cable() {
    const corners = [{x: 100, z: 0}, {x: 0, z: 100}, {x: -100, z: 0}, {x: 0, z: -100}];
    const a = Garland.rowCorner(0, 0, corners, 2, 0.9);
    const b = Garland.rowCorner(0, 1, corners, 2, 0.9);
    verify(Math.abs(a.x - 90) < 1e-9);
    verify(Math.abs(b.z - 90) < 1e-9);
    verify(Math.abs(Garland.rowCenterX(0, corners, 2, 0.9) - 45) < 1e-9);
    verify(Math.abs(Garland.rowCenterZ(0, corners, 2, 0.9) - 45) < 1e-9);
    verify(Math.abs(Garland.rowHalfSpan(0, corners, 2, 0.9) - Math.hypot(90, 90) / 2) < 1e-9);
    verify(Math.abs(Garland.rowYaw(0, corners, 2, 0.9) + 135) < 1e-9);
    compare(Garland.rowTop(-50, 30), -20);
    verify(Math.abs(Garland.cableY(0.5, -20, 10) - (-30)) < 1e-9);
    verify(Math.abs(Garland.cableY(0, -20, 10) - (-20)) < 1e-9);
  }

  function test_star_rim_follows_the_footprint_phase() {
    // Point star: an OUTER point on +Z (lid phase).
    const point = Garland.rimCorners(false, 0, 1, 6, 0, 0, { points: 6, outer: 900, inner: 630, phase: 0 });
    compare(point.length, 12);
    verify(Math.abs(Math.hypot(point[0].x, point[0].z) - 900) < 1e-9);
    verify(Math.abs(Math.hypot(point[1].x, point[1].z) - 630) < 1e-9);
    // Folded star: the gear puts the CREASE (inner) on +Z.
    const gear = Garland.rimCorners(false, 0, 1, 5, 0, 0, { points: 5, outer: 900, inner: 630, phase: 1 });
    compare(gear.length, 10);
    verify(Math.abs(gear[0].x) < 1e-9);
    verify(Math.abs(Math.hypot(gear[0].x, gear[0].z) - 630) < 1e-9);
    verify(Math.abs(Math.hypot(gear[1].x, gear[1].z) - 900) < 1e-9);
  }

  function test_polygon_rim_and_degenerate_row() {
    const corners = Garland.rimCorners(false, 0, 0.9, 4, 100, 0);
    compare(corners.length, 4);
    verify(Math.abs(Math.hypot(corners[0].x, corners[0].z) - 100 / Math.cos(Math.PI / 4)) < 1e-9);
    compare(Garland.rowCorner(0, 0, [{x: 4, z: 5}], 1, 0.9), {x: 0, y: 0, z: 0});
  }
}
