/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/gridLayout.js" as Grid
import "../package/contents/ui/domain/common/geometry/unfoldLayout.js" as Unfold

TestCase {
  name: "UnfoldLayout"

  function compareLayouts(actual, expected) {
    compare(actual.columns, expected.cols);
    compare(actual.cols, expected.cols);
    compare(actual.rows, expected.rows);
    fuzzyCompare(actual.width, expected.width, 1e-9);
    fuzzyCompare(actual.height, expected.height, 1e-9);
    compare(actual.positions.length, expected.positions.length);
    compare(actual.rotations.length, expected.rotations.length);
    for (let i = 0; i < expected.positions.length; ++i) {
      fuzzyCompare(actual.positions[i].x, expected.positions[i].x, 1e-9);
      fuzzyCompare(actual.positions[i].y, expected.positions[i].y, 1e-9);
      compare(actual.positions[i].z, 0);
      compare(actual.rotations[i], {
        x: 0,
        y: 0,
        z: 0
      });
    }
  }

  function test_single_face_is_centered_frontal() {
    const layout = Unfold.unfoldLayout(0, 1, {
      width: 1600,
      height: 900
    }, 10);
    compare(layout.columns, 1);
    compare(layout.rows, 1);
    compare(layout.width, 1600);
    compare(layout.height, 900);
    compare(layout.positions.length, 1);
    fuzzyCompare(layout.positions[0].x, 0, 1e-9);
    fuzzyCompare(layout.positions[0].y, 0, 1e-9);
    fuzzyCompare(layout.positions[0].z, 0, 1e-9);
    compare(layout.rotations[0], {
      x: 0,
      y: 0,
      z: 0
    });
  }

  function test_grid_uses_existing_gap_and_zero_rotations() {
    const layout = Unfold.unfoldLayout(0, 4, {
      width: 100,
      height: 50
    }, 10);
    compare(layout.columns, 2);
    compare(layout.rows, 2);
    compare(layout.width, 210);
    compare(layout.height, 110);
    compare(layout.positions.length, 4);
    compare(layout.rotations.length, 4);
    const expected = [
      { x: -55, y: 30 },
      { x: 55, y: 30 },
      { x: -55, y: -30 },
      { x: 55, y: -30 }
    ];
    for (let i = 0; i < expected.length; ++i) {
      fuzzyCompare(layout.positions[i].x, expected[i].x, 1e-9);
      fuzzyCompare(layout.positions[i].y, expected[i].y, 1e-9);
      compare(layout.rotations[i].x, 0);
      compare(layout.rotations[i].y, 0);
      compare(layout.rotations[i].z, 0);
    }
  }

  function test_ragged_row_is_centered_and_shapes_fall_back_planarly() {
    const layout = Unfold.unfoldLayout(3, 3, {
      width: 200,
      height: 100
    }, 20);
    compare(layout.columns, 2);
    compare(layout.rows, 2);
    compare(layout.width, 420);
    compare(layout.height, 220);
    fuzzyCompare(layout.positions[0].x, -110, 1e-9);
    fuzzyCompare(layout.positions[1].x, 110, 1e-9);
    fuzzyCompare(layout.positions[0].y, 60, 1e-9);
    fuzzyCompare(layout.positions[2].x, 0, 1e-9);
    fuzzyCompare(layout.positions[2].y, -60, 1e-9);
    // Non-polygon shapes still answer a valid planar wall.
    const star = Unfold.unfoldLayout(3, 6, {
      width: 100,
      height: 50
    }, 0);
    compare(star.columns, 3);
    compare(star.rows, 2);
    compare(star.positions.length, 6);
    fuzzyCompare(star.positions[0].x, -100, 1e-9);
    fuzzyCompare(star.positions[0].y, 25, 1e-9);
    fuzzyCompare(star.positions[5].x, 100, 1e-9);
    fuzzyCompare(star.positions[5].y, -25, 1e-9);
  }

  function test_expo_and_unfold_match_grid_layout() {
    const faceSize = {
      width: 100,
      height: 50
    };
    const grid = Grid.gridLayout(4, 0, 0, faceSize, 10);
    const unfold = Unfold.unfoldLayout(0, 4, faceSize, 10);
    const expo = Unfold.expoLayout(0, 4, faceSize, 10);
    compareLayouts(expo, grid);
    compareLayouts(unfold, grid);
    compare(expo.width, 210);
    compare(expo.height, 110);
    // KWin-style hints apply identically to Wall (grid), Unfold and Expo.
    const wide = Grid.gridLayout(4, 4, 1, faceSize, 10);
    const wideUnfold = Unfold.unfoldLayout(0, 4, faceSize, 10, 4, 1);
    const wideExpo = Unfold.expoLayout(0, 4, faceSize, 10, 4, 1);
    compare(wide.cols, 4);
    compare(wide.rows, 1);
    compareLayouts(wideUnfold, wide);
    compareLayouts(wideExpo, wide);
    fuzzyCompare(wideExpo.width, 430, 1e-9);
    fuzzyCompare(wideExpo.positions[3].x, 165, 1e-9);
    // 3 faces: ragged last row centered, still planar.
    const ragged = Unfold.expoLayout(3, 3, faceSize, 10, 0, 0);
    compareLayouts(ragged, Grid.gridLayout(3, 0, 0, faceSize, 10));
    compare(ragged.cols, 2);
    compare(ragged.rows, 2);
    fuzzyCompare(ragged.positions[2].x, 0, 1e-9);
    // Garbage input stays finite / empty.
    const empty = Unfold.expoLayout(0, NaN, null, NaN, NaN, NaN);
    compare(empty.positions.length, 0);
    compare(empty.rotations.length, 0);
    compare(empty.width, 0);
    compare(empty.height, 0);
  }

  function test_garbage_and_negative_gap_are_safe() {
    const zero = Unfold.unfoldLayout(0, 0, null, NaN);
    compare(zero.columns, 0);
    compare(zero.rows, 0);
    compare(zero.width, 0);
    compare(zero.height, 0);
    compare(zero.positions.length, 0);
    // A negative gap collapses to 0: the cells touch, never overlap.
    const touching = Unfold.unfoldLayout(0, 2, {
      width: 100,
      height: 100
    }, -50);
    fuzzyCompare(touching.positions[0].x, -50, 1e-9);
    fuzzyCompare(touching.positions[1].x, 50, 1e-9);
    compare(touching.width, 200);
  }
}
