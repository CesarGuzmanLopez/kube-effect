/* SPDX-License-Identifier: CC0-1.0 */
import QtTest 1.3
import "../package/contents/ui/domain/christmas/garlandPlan.js" as Garland
import "../package/contents/ui/domain/interior/interiorPlacement.js" as Placement
import "../package/contents/ui/domain/common/rng.js" as Rng

TestCase {
  name: "GarlandPlacement"

  function test_rng_matches_shared_lcg() {
    const draw = Rng.makeLcg(1);
    verify(Math.abs(draw() - 1103527590 / 2147483648) < 1e-12);
    const zero = Rng.makeLcg(0);
    verify(Math.abs(zero() - 1103527590 / 2147483648) < 1e-12);
  }

  function test_garland_drum_ring_and_helix() {
    const ring = Garland.rimCorners(true, 100, 0.9, 4, 80, 0);
    compare(ring.length, 8);
    verify(Math.abs(ring[0].x - 90) < 1e-9);
    verify(Math.abs(ring[0].z) < 1e-9);
    const bulb = Garland.helixPos(0, 40, 200, -100);
    verify(Math.abs(bulb.x - 60) < 1e-9);
    verify(Math.abs(bulb.y - (-100 + 20)) < 1e-9);
    verify(Math.abs(bulb.z) < 1e-9);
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

  function test_polygon_rim_and_degenerate_row() {
    const corners = Garland.rimCorners(false, 0, 0.9, 4, 100, 0);
    compare(corners.length, 4);
    verify(Math.abs(Math.hypot(corners[0].x, corners[0].z) - 100 / Math.cos(Math.PI / 4)) < 1e-9);
    compare(Garland.rowCorner(0, 0, [{x: 4, z: 5}], 1, 0.9), {x: 0, y: 0, z: 0});
  }

  function test_placement_contain_and_halves() {
    const wide = Placement.imageFitSize(100, 40, 200, 100);
    compare(wide.width, 80);
    compare(wide.height, 40);
    const tall = Placement.imageFitSize(100, 1000, 100, 200);
    compare(tall.width, 50);
    compare(tall.height, 100);
    const square = Placement.imageFitSize(60, 1000, 0, 0);
    compare(square.width, 60);
    compare(square.height, 60);
    compare(Placement.objHalf(true, 80, true, 50, 30), 40);
    compare(Placement.objHalf(false, 80, true, 50, 30), 25);
    compare(Placement.objHalf(false, 80, false, 50, 30), 15);
  }
}
