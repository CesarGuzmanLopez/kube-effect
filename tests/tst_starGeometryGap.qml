// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/interior/starGeometry.js" as Star
import "lib/starTestLib.js" as Lib

TestCase {
  name: "StarGeometryGap"

  readonly property var evenCounts: [6, 8, 10]
  readonly property var depths: [40, 70, 95]

  function test_point_wall_is_the_clamped_axis_distance() {
    // The axis reaches the panel segment at its closest point. A deep cut can
    // put the perpendicular foot inside the side, so the wall is not always
    // the inner vertex; it never exceeds it.
    for (var n of evenCounts) {
      for (var depth of depths) {
        var outer = Star.starPointOuterRadius(1600, n, depth);
        var inner = Star.starPointInnerRadius(1600, n, depth);
        var half = Math.PI / n;
        var ax = 0;
        var az = outer;
        var bx = inner * Math.sin(half);
        var bz = inner * Math.cos(half);
        var segX = bx - ax;
        var segZ = bz - az;
        var length2 = segX * segX + segZ * segZ;
        var t = length2 > 0 ? Math.min(1, Math.max(0, -(ax * segX + az * segZ) / length2)) : 0;
        var expected = Math.hypot(ax + t * segX, az + t * segZ);
        var wall = Star.starPointWallRadius(1600, n, depth);
        fuzzyCompare(wall, expected, 1e-9);
        verify(wall <= inner + 1e-9, "wall never outside the inner point N=" + n + " d=" + depth);
        verify(wall > 0, "wall positive N=" + n + " d=" + depth);
        verify(wall < outer, "wall inside the points N=" + n);
      }
    }
    compare(Star.starPointWallRadius(0, 6, 70), 0);
    compare(Star.starPointWallRadius(NaN, 6, 70), 0);
  }

  function test_folded_gap_is_real_space_between_panels() {
    const gaps = [0, 80, 200];
    for (var n of [3, 4, 5, 7, 9]) {
      const slots = Math.max(3, n);
      const tent = Star.starTentDegrees(1600, n, 30);
      const flat = 1600 * Math.cos(tent * Math.PI / 180);
      for (const gap of gaps) {
        const apothem = Star.starRingRadius(1600, n, tent, gap);
        const outer = Star.starOuterRadius(1600, n, tent, gap);
        const crease = Star.starInnerRadius(1600, n, tent, gap);
        // Ring side = the panel chord (W on its own plane, W*cos(tent) once
        // folded) plus the gap, so neighbours leave exactly g.
        fuzzyCompare(2 * apothem * Math.tan(Math.PI / slots), flat + gap, 1e-6, "chord N=" + n + " g=" + gap);
        fuzzyCompare(outer, apothem / Math.cos(Math.PI / slots), 1e-6);
        fuzzyCompare(crease, Math.max(0, apothem - Star.starCreaseDepth(1600, tent)), 1e-6);
        for (var i = 0; i < slots; ++i) {
          const right = Lib.gappedCorner(i, slots, 1, gap);
          const nextLeft = Lib.gappedCorner((i + 1) % slots, slots, -1, gap);
          // Each panel edge sits g/2 inside the shared ring vertex.
          const joint = {
            x: outer * Math.sin(2 * Math.PI * (i + 0.5) / slots),
            z: outer * Math.cos(2 * Math.PI * (i + 0.5) / slots)
          };
          fuzzyCompare(Math.hypot(right.x - joint.x, right.z - joint.z), 0.5 * gap, 1e-5, "right edge N=" + n + " i=" + i);
          fuzzyCompare(Math.hypot(nextLeft.x - joint.x, nextLeft.z - joint.z), 0.5 * gap, 1e-5, "left edge N=" + n + " i=" + i);
          // The corner sits on the chord, g/2 inside the circumradius.
          fuzzyCompare(Math.hypot(right.x, right.z), Math.hypot(apothem, flat / 2), 1e-5);
        }
      }
    }
    // Negative and garbage gaps answer the glued ring, like the cylinder.
    fuzzyCompare(Star.starRingRadius(1600, 4, 20, -80), Star.starRingRadius(1600, 4, 20, 0), 1e-12);
    fuzzyCompare(Star.starRingRadius(1600, 4, 20, "x"), Star.starRingRadius(1600, 4, 20, 0), 1e-12);
    fuzzyCompare(Star.starOuterRadius(1600, 4, 20, -80), Star.starOuterRadius(1600, 4, 20, 0), 1e-12);
  }

  function test_point_gap_is_half_a_slit_at_each_end() {
    for (var n of evenCounts) {
      const half = Math.PI / n;
      for (var depth of depths) {
        for (const gap of [0, 80, 200]) {
          const side = 800 + 0.5 * gap;
          const outer = Star.starPointOuterRadius(1600, n, depth, gap);
          const inner = Star.starPointInnerRadius(1600, n, depth, gap);
          // Outline side = panel half (W/2) + g/2: every panel end leaves
          // exactly g/2 of its side open at the point/notch ends.
          const measured = Math.hypot(inner * Math.sin(half), outer - inner * Math.cos(half));
          fuzzyCompare(measured, side, 1e-6, "side N=" + n + " g=" + gap);
          fuzzyCompare(side - 800, 0.5 * gap, 1e-9);
          fuzzyCompare(inner, depth / 100 * outer, 1e-9);
          // The fold is the outline point angle of the gapped side.
          const expected = 2 * Math.asin(Math.min(1, inner * Math.sin(half) / side)) * 180 / Math.PI;
          fuzzyCompare(Star.starPointAngle(1600, n, depth, gap), expected, 1e-9);
          // The wall stays on the PANEL half, never on the empty end.
          const reach = 800 / side;
          const endX = inner * Math.sin(half) * reach;
          const endZ = outer + (inner * Math.cos(half) - outer) * reach;
          const segX = endX;
          const segZ = endZ - outer;
          const length2 = segX * segX + segZ * segZ;
          const t = length2 > 0 ? Math.min(1, Math.max(0, -(outer * segZ) / length2)) : 0;
          const closest = Math.hypot(t * segX, outer + t * segZ);
          const wall = Star.starPointWallRadius(1600, n, depth, gap);
          fuzzyCompare(wall, closest, 1e-9, "wall N=" + n + " g=" + gap);
          verify(wall > 0 && wall < outer);
        }
      }
    }
    // Degenerate input answers 0, never NaN.
    compare(Star.starPointOuterRadius(0, 6, 70, 80), 0);
    compare(Star.starPointWallRadius(NaN, 6, 70, 80), 0);
  }
}
