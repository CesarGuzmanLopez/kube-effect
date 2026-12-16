/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/gridLayout.js" as Grid

TestCase {
  name: "GridLayout"

  function verifyFinitePoint(point) {
    verify(Number.isFinite(point.x));
    verify(Number.isFinite(point.y));
  }

  function verifyFiniteLayout(layout) {
    verify(Number.isFinite(layout.width));
    verify(Number.isFinite(layout.height));
    compare(layout.columns, layout.cols);
    compare(layout.positions.length, layout.centers.length);
    compare(layout.rotations.length, layout.positions.length);
    for (let i = 0; i < layout.positions.length; ++i) {
      verifyFinitePoint(layout.positions[i]);
      verifyFinitePoint(layout.centers[i]);
      fuzzyCompare(layout.positions[i].x, layout.centers[i].x, 1e-9);
      fuzzyCompare(layout.positions[i].y, layout.centers[i].y, 1e-9);
      compare(layout.positions[i].z, 0);
      compare(layout.rotations[i], {
        x: 0,
        y: 0,
        z: 0
      });
    }
  }

  function test_count_one_is_centered() {
    const layout = Grid.gridLayout(1, 0, 0, { width: 1600, height: 900 }, 20);
    compare(layout.cols, 1);
    compare(layout.rows, 1);
    fuzzyCompare(layout.width, 1600, 1e-9);
    fuzzyCompare(layout.height, 900, 1e-9);
    compare(layout.positions.length, 1);
    fuzzyCompare(layout.positions[0].x, 0, 1e-9);
    fuzzyCompare(layout.positions[0].y, 0, 1e-9);
    fuzzyCompare(layout.centers[0].x, 0, 1e-9);
    verifyFiniteLayout(layout);
  }

  function test_two_three_four_and_six_balanced() {
    const two = Grid.gridLayout(2, 0, 0, { width: 100, height: 50 }, 10);
    compare(two.cols, 2);
    compare(two.rows, 1);
    fuzzyCompare(two.width, 210, 1e-9);
    fuzzyCompare(two.height, 50, 1e-9);
    fuzzyCompare(two.positions[0].x, -55, 1e-9);
    fuzzyCompare(two.positions[1].x, 55, 1e-9);
    fuzzyCompare(two.positions[0].y, 0, 1e-9);

    const three = Grid.gridLayout(3, 0, 0, { width: 100, height: 50 }, 10);
    compare(three.cols, 2);
    compare(three.rows, 2);
    fuzzyCompare(three.width, 210, 1e-9);
    fuzzyCompare(three.height, 110, 1e-9);
    // Reading order left->right, top->bottom; ragged last row centered.
    fuzzyCompare(three.positions[0].x, -55, 1e-9);
    fuzzyCompare(three.positions[0].y, 30, 1e-9);
    fuzzyCompare(three.positions[1].x, 55, 1e-9);
    fuzzyCompare(three.positions[1].y, 30, 1e-9);
    fuzzyCompare(three.positions[2].x, 0, 1e-9);
    fuzzyCompare(three.positions[2].y, -30, 1e-9);

    const four = Grid.gridLayout(4, 0, 0, { width: 100, height: 50 }, 10);
    compare(four.cols, 2);
    compare(four.rows, 2);
    fuzzyCompare(four.positions[3].x, 55, 1e-9);
    fuzzyCompare(four.positions[3].y, -30, 1e-9);

    const six = Grid.gridLayout(6, 0, 0, { width: 100, height: 50 }, 10);
    compare(six.cols, 3);
    compare(six.rows, 2);
    fuzzyCompare(six.width, 320, 1e-9);
    fuzzyCompare(six.height, 110, 1e-9);
    fuzzyCompare(six.positions[0].x, -110, 1e-9);
    fuzzyCompare(six.positions[5].x, 110, 1e-9);
    fuzzyCompare(six.positions[5].y, -30, 1e-9);
  }

  function test_irregular_last_row_is_centered() {
    const five = Grid.gridLayout(5, 0, 0, { width: 100, height: 50 }, 0);
    compare(five.cols, 3);
    compare(five.rows, 2);
    // Row 0: -100, 0, 100; row 1: -50, 50.
    fuzzyCompare(five.positions[0].x, -100, 1e-9);
    fuzzyCompare(five.positions[1].x, 0, 1e-9);
    fuzzyCompare(five.positions[2].x, 100, 1e-9);
    fuzzyCompare(five.positions[3].x, -50, 1e-9);
    fuzzyCompare(five.positions[4].x, 50, 1e-9);
    fuzzyCompare(five.positions[3].y, -25, 1e-9);
    fuzzyCompare(five.positions[4].y, -25, 1e-9);
    verifyFiniteLayout(five);
  }

  function test_hints_are_used_only_when_valid_and_covering() {
    const forced = Grid.gridLayout(4, 4, 1, { width: 100, height: 50 }, 10);
    compare(forced.cols, 4);
    compare(forced.rows, 1);
    fuzzyCompare(forced.width, 430, 1e-9);
    fuzzyCompare(forced.positions[0].x, -165, 1e-9);
    fuzzyCompare(forced.positions[3].x, 165, 1e-9);

    const tall = Grid.gridLayout(6, 2, 3, { width: 100, height: 50 }, 10);
    compare(tall.cols, 2);
    compare(tall.rows, 3);
    fuzzyCompare(tall.width, 210, 1e-9);
    fuzzyCompare(tall.height, 170, 1e-9);
    fuzzyCompare(tall.positions[0].x, -55, 1e-9);
    fuzzyCompare(tall.positions[0].y, 60, 1e-9);
    fuzzyCompare(tall.positions[5].x, 55, 1e-9);
    fuzzyCompare(tall.positions[5].y, -60, 1e-9);

    // Hints whose product is too small fall back to sqrt.
    const tooSmall = Grid.gridLayout(5, 2, 2, { width: 100, height: 50 }, 10);
    compare(tooSmall.cols, 3);
    compare(tooSmall.rows, 2);

    // Invalid hints fall back too.
    const invalid = Grid.gridLayout(4, 0, 3, { width: 100, height: 50 }, 10);
    compare(invalid.cols, 2);
    compare(invalid.rows, 2);
    const negative = Grid.gridLayout(4, -2, -2, { width: 100, height: 50 }, 10);
    compare(negative.cols, 2);
    compare(negative.rows, 2);
    const garbage = Grid.gridLayout(4, "x", NaN, { width: 100, height: 50 }, 10);
    compare(garbage.cols, 2);
    compare(garbage.rows, 2);
  }

  function test_wall_frame_framing() {
    // Single desktop fills the screen; a multi-cell wall frames the cell at
    // ~72 % so neighbours around it stay visible.
    compare(Grid.wallFrameScale(0), 1);
    compare(Grid.wallFrameScale(1), 1);
    fuzzyCompare(Grid.wallFrameScale(2), 1 / 0.72, 1e-9);
    fuzzyCompare(Grid.wallFrameScale(5), 1 / 0.72, 1e-9);
    fuzzyCompare(Grid.wallFrameRadius(1000, 1), 1000, 1e-9);
    fuzzyCompare(Grid.wallFrameRadius(1000, 4), 1000 / 0.72, 1e-6);
    verify(Grid.wallFrameRadius(1000, 4) > Grid.wallFrameRadius(1000, 1));
    // Garbage stays finite and positive.
    verify(Number.isFinite(Grid.wallFrameRadius(NaN, 4)));
    verify(Grid.wallFrameRadius(0, 4) >= 1);
    fuzzyCompare(Grid.wallFrameRadius(1000, "x"), 1000, 1e-9);
  }

  function test_wall_desktop_match() {
    // Same cell as selected: skip resync (our own live navigation).
    compare(Grid.wallDesktopMatchesSelection(2, 2, 0), true);
    compare(Grid.wallDesktopMatchesSelection(0, 0, 3), true);
    // External switch to another cell: resync.
    compare(Grid.wallDesktopMatchesSelection(1, 0, 1), false);
    compare(Grid.wallDesktopMatchesSelection(2, 1, 1), false);
    // Unmatched desktop falls back to currentFaceIndex.
    compare(Grid.wallDesktopMatchesSelection(2, -1, 2), true);
    compare(Grid.wallDesktopMatchesSelection(2, -1, 1), false);
    compare(Grid.wallDesktopMatchesSelection(-1, 0, 0), false);
    compare(Grid.wallDesktopMatchesSelection(NaN, 0, 0), false);
    compare(Grid.wallDesktopMatchesSelection(0, NaN, NaN), false);
  }

  function test_wall_cols_and_rows_helpers() {
    compare(Grid.wallCols(1, 0), 1);
    compare(Grid.wallCols(5, 0), 3);
    compare(Grid.wallCols(5, 3), 3);
    compare(Grid.wallCols(5, -1), 3);
    compare(Grid.wallCols(0, 2), 0);
    compare(Grid.wallRows(1, 0), 1);
    compare(Grid.wallRows(5, 0), 2);
    compare(Grid.wallRows(5, 2), 2);
    compare(Grid.wallRows(6, 0), 2);
    compare(Grid.wallRows(0, 2), 0);
    compare(Grid.wallRows(5, NaN), 2);
  }

  function test_garbage_inputs_are_finite() {
    const empty = Grid.gridLayout(NaN, 2, 2, null, NaN);
    compare(empty.cols, 0);
    compare(empty.rows, 0);
    compare(empty.width, 0);
    compare(empty.height, 0);
    compare(empty.positions.length, 0);
    compare(empty.centers.length, 0);

    const negative = Grid.gridLayout(-4, 0, 0, { width: -10, height: "x" }, -20);
    compare(negative.positions.length, 0);
    compare(negative.width, 0);
    compare(negative.height, 0);

    const finite = Grid.gridLayout(4, 0, 0, { width: "100", height: Infinity }, "20");
    compare(finite.positions.length, 4);
    fuzzyCompare(finite.width, 220, 1e-9);
    // Infinity height is rejected as garbage -> 0.
    fuzzyCompare(finite.height, 20, 1e-9);
    verifyFiniteLayout(finite);
  }

  function test_nearest_cell_and_clamping() {
    const face = { width: 100, height: 50 };
    // 2x2: (-55,30), (55,30), (-55,-30), (55,-30)
    compare(Grid.nearestCell(-55, 30, 4, face, 10, 2, 2), 0);
    compare(Grid.nearestCell(55, 30, 4, face, 10, 2, 2), 1);
    compare(Grid.nearestCell(-55, -30, 4, face, 10, 2, 2), 2);
    compare(Grid.nearestCell(55, -30, 4, face, 10, 2, 2), 3);
    compare(Grid.nearestCell(9999, 9999, 4, face, 10, 2, 2), 1);
    compare(Grid.nearestCell(-9999, -9999, 4, face, 10, 2, 2), 2);
    compare(Grid.nearestCell(NaN, "x", 4, face, 10, 2, 2), 0);
    compare(Grid.nearestCell(0, 0, 0, face, 10, 2, 2), -1);
    // Irregular 5 cells in 3x2: bottom row holds cells 3 (-55) and 4 (55).
    compare(Grid.nearestCell(55, -100, 5, face, 10, 3, 2), 4);
    compare(Grid.nearestCell(-100, -100, 5, face, 10, 3, 2), 3);
    // Garbage hints fall back to sqrt.
    compare(Grid.nearestCell(55, 30, 4, face, 10, 0, 0), 1);
  }

  function test_step_cell_edges_and_ragged_row() {
    // Full 2x2 grid: clamp at every edge, no wrap.
    compare(Grid.stepCell(0, -1, 0, 2, 2, 4), 0);
    compare(Grid.stepCell(0, 0, -1, 2, 2, 4), 0);
    compare(Grid.stepCell(1, 1, 0, 2, 2, 4), 1);
    compare(Grid.stepCell(2, 0, 1, 2, 2, 4), 2);
    compare(Grid.stepCell(0, 1, 0, 2, 2, 4), 1);
    compare(Grid.stepCell(0, 0, 1, 2, 2, 4), 2);
    compare(Grid.stepCell(3, 0, -1, 2, 2, 4), 1);
    compare(Grid.stepCell(3, -1, 0, 2, 2, 4), 2);
    compare(Grid.stepCell(3, 1, 0, 2, 2, 4), 3);
    // Without count, cols*rows is the grid size.
    compare(Grid.stepCell(2, 1, 0, 2, 2), 3);

    // Ragged 5 cells in 3x2 (last row has 2 cells at columns 0 and 1).
    compare(Grid.stepCell(0, 1, 0, 3, 2, 5), 1);
    compare(Grid.stepCell(0, 0, 1, 3, 2, 5), 3);
    compare(Grid.stepCell(1, 0, 1, 3, 2, 5), 4);
    compare(Grid.stepCell(2, 0, 1, 3, 2, 5), 4);
    compare(Grid.stepCell(4, 0, -1, 3, 2, 5), 1);
    compare(Grid.stepCell(4, 1, 0, 3, 2, 5), 4);
    compare(Grid.stepCell(2, 1, 0, 3, 2, 5), 2);
    compare(Grid.stepCell(3, -1, 0, 3, 2, 5), 3);
    compare(Grid.stepCell(3, 0, 1, 3, 2, 5), 3);

    // 1 row / 1 column still clamp in both axes.
    compare(Grid.stepCell(0, 0, -1, 3, 1, 3), 0);
    compare(Grid.stepCell(0, 0, 1, 3, 1, 3), 0);
    compare(Grid.stepCell(0, 0, 1, 1, 3, 3), 1);
    compare(Grid.stepCell(0, 1, 0, 1, 3, 3), 0);

    // Garbage stays finite; empty count answers -1.
    compare(Grid.stepCell(NaN, 99, -99, 2, 2, 4), 1);
    compare(Grid.stepCell(0, 0, 0, 2, 2, 0), -1);
    compare(Grid.cycleCell(2, 4, 1), 3);
    compare(Grid.cycleCell(3, 4, 1), 0);
    compare(Grid.cycleCell(0, 4, -1), 3);
    compare(Grid.cycleCell(NaN, 0, 1), -1);
  }

  function test_center_bounds_and_pan() {
    const face = { width: 100, height: 50 };
    const layout = Grid.gridLayout(3, 2, 2, face, 10);
    const bounds = Grid.centerBounds(layout);
    fuzzyCompare(bounds.minX, -55, 1e-9);
    fuzzyCompare(bounds.maxX, 55, 1e-9);
    fuzzyCompare(bounds.minY, -30, 1e-9);
    fuzzyCompare(bounds.maxY, 30, 1e-9);

    let p = Grid.panTarget(0, 0, 100, 0, 1000, 45, {
      height: 900,
      layout: layout
    });
    // Dragging right moves the target left (content follows the pointer).
    verify(p.x < 0);
    fuzzyCompare(p.y, 0, 1e-9);
    p = Grid.panTarget(0, 0, 0, 100, 1000, 45, {
      height: 900,
      layout: layout
    });
    verify(p.y > 0);
    fuzzyCompare(p.x, 0, 1e-9);

    // Clamped to the cell-center range.
    p = Grid.panTarget(0, 0, -99999, 0, 1000, 45, {
      height: 900,
      layout: layout
    });
    fuzzyCompare(p.x, 55, 1e-9);
    p = Grid.panTarget(0, 0, 99999, 0, 1000, 45, {
      height: 900,
      layout: layout
    });
    fuzzyCompare(p.x, -55, 1e-9);
    p = Grid.panTarget(0, 0, 0, 99999, 1000, 45, {
      height: 900,
      layout: layout
    });
    fuzzyCompare(p.y, 30, 1e-9);
    p = Grid.panTarget(0, 0, 0, -99999, 1000, 45, {
      height: 900,
      layout: layout
    });
    fuzzyCompare(p.y, -30, 1e-9);

    // One row freezes y; one column freezes x.
    const row = Grid.gridLayout(3, 3, 1, face, 10);
    p = Grid.panTarget(0, 0, 0, 500, 1000, 45, {
      height: 900,
      layout: row
    });
    fuzzyCompare(p.y, 0, 1e-9);
    const column = Grid.gridLayout(3, 1, 3, face, 10);
    p = Grid.panTarget(0, 0, 500, 0, 1000, 45, {
      height: 900,
      layout: column
    });
    fuzzyCompare(p.x, 0, 1e-9);

    // Garbage never yields NaN.
    p = Grid.panTarget(NaN, "x", NaN, Infinity, null, "bad", {
      height: 0,
      layout: layout
    });
    verifyFinitePoint(p);
    p = Grid.panTarget(0, 0, 10, 10, 100, 45, {
      height: 900,
      layout: null
    });
    verifyFinitePoint(p);
    compare(Grid.centerBounds(null), null);
  }
}
