/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/christmas/christmasPlan.js" as Plan
import "../package/contents/ui/domain/christmas/lights.js" as Lights
import "../package/contents/ui/domain/christmas/snowfall.js" as Snow
import "../package/contents/ui/domain/christmas/christmasConstants.js" as Christmas
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "Christmas"

  function test_plan_counts_floor_and_footprint() {
    // (seed, inradius, floorY, interiorHeight, trees, gifts, snowman, santa)
    const plan = Plan.christmasPlan(5, 200, -150, 300, 3, 2, true, false);
    compare(plan.pines.length, 2);
    compare(plan.gifts.length, 2);
    verify(plan.snowman !== null && plan.santa === null);
    for (const piece of [plan.central].concat(plan.pines).concat(plan.gifts).concat([plan.snowman])) {
      verify(piece !== null);
      verify(Math.hypot(piece.x, piece.z) <= plan.inradius + 1e-6);
      compare(piece.y, plan.floorY + piece.height / 2);
    }
    const off = Plan.christmasPlan(5, 200, -150, 300, 0, 0, false, false);
    compare(off.pines.length, 0);
    compare(off.gifts.length, 0);
    compare(off.snowman, null);
    compare(off.santa, null);
  }

  function test_globe_plan_stands_on_the_band() {
    // The globe caller passes the equatorial band (globeBandY/-Radius), so
    // the props start half a radius down, not on the south pole.
    const radius = 200;
    const floor = -radius / 2;
    const inradius = Math.sqrt(radius * radius - floor * floor);
    const plan = Plan.christmasPlan(7, inradius, floor, 2 * radius, 4, 2, true, true);
    compare(plan.floorY, floor);
    verify(plan.central.height > 0 && plan.central.y > floor);
    for (const piece of [plan.central].concat(plan.pines).concat(plan.gifts).concat([plan.snowman, plan.santa])) {
      verify(piece !== null);
      verify(Math.hypot(piece.x, piece.z) <= inradius + 1e-6);
      verify(piece.y - piece.height / 2 >= floor - 1e-6);
    }
  }

  function test_globe_scene_stays_inside_the_band() {
    // Interior height on the sphere = the band height, never the ball radius:
    // the tree (68 % of the column) and the snow ground must stay under the
    // band edge and inside the ball at the band floor. The ball-sized column
    // (the bug) leaves the glass at every share. A face wide enough that the
    // plan's 20 px interior floor never kicks in.
    const width = 800;
    const shares = [0, 35, 50, 90];
    for (let n = 2; n <= 10; ++n) {
      const radius = n * width / (2 * Math.PI);
      for (const share of shares) {
        const halfY = Globe.globeBandHalfHeight(radius, share);
        const floor = Globe.globeBandY(radius);
        const inradius = Globe.globeBandRadius(radius);
        const groundY = floor + 2;
        const plan = Plan.christmasPlan(3, inradius, floor, 2 * halfY, 6, 4, true, true);
        // Same 68 % budget the plan and ChristmasLights read.
        fuzzyCompare(plan.central.height, 0.68 * 2 * halfY, 1e-9);
        const top = plan.central.y + plan.central.height / 2;
        verify(top <= halfY + 1e-6, "tree under the band n=" + n + " share=" + share);
        const pieces = [plan.central].concat(plan.pines).concat(plan.gifts).concat([plan.snowman, plan.santa]);
        for (const piece of pieces) {
          verify(piece !== null);
          const pieceTop = piece.y + piece.height / 2;
          const pieceBase = piece.y - piece.height / 2;
          verify(pieceTop <= halfY + 1e-6, "piece under the band n=" + n + " share=" + share);
          verify(Math.hypot(piece.x, pieceTop, piece.z) <= radius + 1e-6, "piece inside the ball n=" + n);
          verify(Math.hypot(piece.x, pieceBase, piece.z) <= radius + 1e-6, "piece on the ground n=" + n);
        }
        // Snow ground disc: rim on the sphere circle at the band floor.
        verify(Math.hypot(inradius, groundY) <= radius + 1e-6, "ground inside the ball n=" + n);
        // The ball-sized fit this fix removes: 68 % of 2R leaves the band.
        verify(0.68 * 2 * radius > halfY + 1e-6);
      }
    }
  }

  function test_light_modes_change_with_time() {
    compare(Lights.bulbLit(0, 8, 0, Lights.MODE_STEADY), true);
    compare(Lights.bulbLit(0, 8, 0.4, Lights.MODE_BLINK), true);
    compare(Lights.bulbLit(0, 8, 1.2, Lights.MODE_BLINK), false);
    compare(Lights.bulbLit(0, 8, 0, Lights.MODE_CHASE), true);
    compare(Lights.bulbLit(0, 8, 4 * Lights.CHASE_STEP, Lights.MODE_CHASE), false);
    compare(Lights.bulbLit(4, 8, 4 * Lights.CHASE_STEP, Lights.MODE_CHASE), true);
    for (let i = 0; i < 20; ++i) {
      const palette = Lights.bulbPalette(i);
      verify(palette >= 0 && palette < Lights.PALETTE_SIZE);
      compare(palette, Lights.bulbPalette(i));
    }
  }

  function test_snowfall_step_lands_and_disturbance_relaunches() {
    const state = Snow.makeState(9, 1, 100, 100, -100);
    const y0 = state[0].y;
    const result = Snow.step(state, 0.1, 0, 100, 100, -100, () => 0.5);
    verify(state[0].y < y0);
    verify(result.shaken === false);
    state[0].y = -100;
    state[0].rest = true;
    state[0].restLeft = 10;
    const shaken = Snow.step(state, 0.016, 1, 100, 100, -100, () => 0.5);
    compare(shaken.shaken, true);
    verify(state[0].y > -100 && state[0].y < 100);
    compare(Snow.flakeCount(0), 0);
    compare(Snow.flakeCount(100), Snow.MAX_FLAKES);
    compare(Snow.flakeCount(null), 72);
  }

  function test_constant_resolvers_use_schema_contract() {
    compare(Christmas.christmasTrees(NaN), Christmas.DEFAULT_CHRISTMAS_TREES);
    compare(Christmas.christmasTrees(-1), 0);
    compare(Christmas.christmasTrees(99), Christmas.CHRISTMAS_TREES_MAX);
    compare(Christmas.christmasLightMode(99), 3);
    compare(Christmas.christmasLightMode(-1), 0);
  }
}
