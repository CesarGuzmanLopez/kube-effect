/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/scaleLayout.js" as Scale
import "../package/contents/ui/domain/common/keys.js" as ViewKeys

TestCase {
  name: "ScaleLayout"

  function verifyFiniteRects(layout) {
    for (let i = 0; i < layout.rects.length; ++i) {
      const rect = layout.rects[i];
      verify(Number.isFinite(rect.x));
      verify(Number.isFinite(rect.y));
      verify(Number.isFinite(rect.width));
      verify(Number.isFinite(rect.height));
      verify(rect.width >= 0);
      verify(rect.height >= 0);
    }
  }

  function overlaps(a, b) {
    return a.x < b.x + b.width - 1e-6 && b.x < a.x + a.width - 1e-6 && a.y < b.y + b.height - 1e-6 && b.y < a.y + a.height - 1e-6;
  }

  function test_empty_and_garbage_are_finite() {
    const empty = Scale.scaleLayout(0, 1600, 900, [], 16, 40);
    compare(empty.cols, 0);
    compare(empty.rows, 0);
    compare(empty.rects.length, 0);
    compare(empty.area, 0);
    const garbage = Scale.scaleLayout("x", NaN, -5, null, -10, -20);
    compare(garbage.cols, 0);
    compare(garbage.rows, 0);
    verifyFiniteRects(garbage);
    const oneGarbage = Scale.scaleLayout(1, NaN, "bad", [NaN], NaN, NaN);
    compare(oneGarbage.rects.length, 1);
    verifyFiniteRects(oneGarbage);
    // Invalid aspects fall back to 16:9 and still produce finite rects.
    const fallback = Scale.scaleLayout(2, 1600, 900, [0, { width: 0, height: 0 }], 16, 40);
    compare(fallback.rects.length, 2);
    verifyFiniteRects(fallback);
    fuzzyCompare(fallback.rects[0].width / fallback.rects[0].height, 16 / 9, 1e-6);
  }

  function test_one_window_keeps_aspect_and_is_centered() {
    const layout = Scale.scaleLayout(1, 1600, 900, [4 / 3], 16, 40);
    compare(layout.cols, 1);
    compare(layout.rows, 1);
    compare(layout.rects.length, 1);
    const rect = layout.rects[0];
    fuzzyCompare(rect.width / rect.height, 4 / 3, 1e-6);
    // Viewport minus margins is 1520x820; 4:3 is height-limited (1093.33 px).
    fuzzyCompare(rect.height, 820, 1e-6);
    fuzzyCompare(rect.width, 820 * 4 / 3, 1e-6);
    fuzzyCompare(rect.x + rect.width / 2, 800, 1e-6);
    fuzzyCompare(rect.y + rect.height / 2, 450, 1e-6);
    verifyFiniteRects(layout);
  }

  function test_two_windows_land_side_by_side_without_overlap() {
    const layout = Scale.scaleLayout(2, 1600, 900, [16 / 9, 16 / 9], 16, 40);
    compare(layout.cols, 2);
    compare(layout.rows, 1);
    compare(layout.rects.length, 2);
    verify(!overlaps(layout.rects[0], layout.rects[1]));
    verify(layout.rects[0].x + layout.rects[0].width < layout.rects[1].x);
    verify(layout.rects[1].x - (layout.rects[0].x + layout.rects[0].width) >= 16 - 1e-6);
    for (let i = 0; i < 2; ++i) {
      const rect = layout.rects[i];
      verify(rect.x >= 40 - 1e-6);
      verify(rect.y >= 40 - 1e-6);
      verify(rect.x + rect.width <= 1560 + 1e-6);
      verify(rect.y + rect.height <= 860 + 1e-6);
      fuzzyCompare(rect.width / rect.height, 16 / 9, 1e-6);
    }
    fuzzyCompare(layout.rects[0].y, layout.rects[1].y, 1e-6);
  }

  function test_four_windows_balanced_grid_and_no_overlap() {
    const layout = Scale.scaleLayout(4, 1920, 1080, [16 / 9, 4 / 3, 16 / 10, 1], 12, 30);
    compare(layout.rects.length, 4);
    verify(layout.cols >= 1 && layout.rows >= 1);
    for (let i = 0; i < 4; ++i) {
      for (let j = i + 1; j < 4; ++j) {
        verify(!overlaps(layout.rects[i], layout.rects[j]));
      }
      const rect = layout.rects[i];
      verify(rect.x >= 30 - 1e-6);
      verify(rect.y >= 30 - 1e-6);
      verify(rect.x + rect.width <= 1890 + 1e-6);
      verify(rect.y + rect.height <= 1050 + 1e-6);
    }
    const aspects = [16 / 9, 4 / 3, 16 / 10, 1];
    for (let i = 0; i < 4; ++i) {
      fuzzyCompare(layout.rects[i].width / layout.rects[i].height, aspects[i], 1e-6);
    }
    verifyFiniteRects(layout);
  }

  function test_ragged_last_row_is_centered() {
    const layout = Scale.scaleLayout(5, 1600, 900, [16 / 9, 16 / 9, 16 / 9, 16 / 9, 16 / 9], 10, 20);
    compare(layout.rects.length, 5);
    for (let i = 0; i < 5; ++i) {
      for (let j = i + 1; j < 5; ++j) {
        verify(!overlaps(layout.rects[i], layout.rects[j]));
      }
    }
    verifyFiniteRects(layout);
    // The ragged last row is centered as a whole: its outer centers average
    // to the viewport center x=800.
    const cols = layout.cols;
    compare(cols, 3);
    const lastRow = Math.floor(4 / cols);
    const firstIndex = lastRow * cols;
    const lastIndex = 4;
    const left = layout.rects[firstIndex];
    const right = layout.rects[lastIndex];
    const leftCenter = left.x + left.width / 2;
    const rightCenter = right.x + right.width / 2;
    fuzzyCompare((leftCenter + rightCenter) / 2, 800, 1e-6);
  }

  function test_index_at() {
    const layout = Scale.scaleLayout(4, 1600, 900, [16 / 9, 16 / 9, 16 / 9, 16 / 9], 16, 40);
    const first = layout.rects[0];
    compare(Scale.indexAt(first.x + first.width / 2, first.y + first.height / 2, layout.rects), 0);
    const second = layout.rects[1];
    compare(Scale.indexAt(second.x + 1, second.y + 1, layout.rects), 1);
    compare(Scale.indexAt(0, 0, layout.rects), -1);
    compare(Scale.indexAt(NaN, 10, layout.rects), -1);
    compare(Scale.indexAt(10, 10, null), -1);
  }

  function test_navigation_helpers() {
    compare(Scale.clampIndex(9, 4), 3);
    compare(Scale.clampIndex(-2, 4), 0);
    compare(Scale.clampIndex(0, 0), -1);
    compare(Scale.firstIndex(3), 0);
    compare(Scale.lastIndex(3), 2);
    compare(Scale.lastIndex(0), -1);
    compare(Scale.cycleIndex(2, 3, 1), 0);
    compare(Scale.cycleIndex(0, 3, -1), 2);
    // 5 windows in a 3-column grid: rows [0,1,2], [3,4].
    compare(Scale.stepIndex(1, 5, 3, 2, 0, 1), 4);
    compare(Scale.stepIndex(2, 5, 3, 2, 0, 1), 4);
    compare(Scale.stepIndex(0, 5, 3, 2, -1, 0), 0);
    compare(Scale.stepIndex(4, 5, 3, 2, 1, 0), 4);
    compare(Scale.stepIndex(0, 0, 1, 1, 1, 0), -1);
  }

  function test_scale_keys() {
    compare(ViewKeys.actionFor(Qt.Key_O, false, false), ViewKeys.Action.Scale);
    compare(ViewKeys.actionFor(Qt.Key_O, false, true), ViewKeys.Action.Scale);
    compare(ViewKeys.scaleActionFor(Qt.Key_Escape, false, false), ViewKeys.ScaleAction.Close);
    compare(ViewKeys.scaleActionFor(Qt.Key_O, false, false), ViewKeys.ScaleAction.Toggle);
    compare(ViewKeys.scaleActionFor(Qt.Key_O, false, true), ViewKeys.ScaleAction.Toggle);
    compare(ViewKeys.scaleActionFor(Qt.Key_Left, false, false), ViewKeys.ScaleAction.Left);
    compare(ViewKeys.scaleActionFor(Qt.Key_H, false, true), ViewKeys.ScaleAction.Left);
    compare(ViewKeys.scaleActionFor(Qt.Key_Right, false, false), ViewKeys.ScaleAction.Right);
    compare(ViewKeys.scaleActionFor(Qt.Key_D, false, false), ViewKeys.ScaleAction.Right);
    compare(ViewKeys.scaleActionFor(Qt.Key_Up, false, false), ViewKeys.ScaleAction.Up);
    compare(ViewKeys.scaleActionFor(Qt.Key_K, false, false), ViewKeys.ScaleAction.Up);
    compare(ViewKeys.scaleActionFor(Qt.Key_Down, false, false), ViewKeys.ScaleAction.Down);
    compare(ViewKeys.scaleActionFor(Qt.Key_J, false, false), ViewKeys.ScaleAction.Down);
    compare(ViewKeys.scaleActionFor(Qt.Key_Tab, false, false), ViewKeys.ScaleAction.Next);
    compare(ViewKeys.scaleActionFor(Qt.Key_Tab, true, false), ViewKeys.ScaleAction.Prev);
    compare(ViewKeys.scaleActionFor(Qt.Key_Backtab, false, false), ViewKeys.ScaleAction.Prev);
    compare(ViewKeys.scaleActionFor(Qt.Key_Home, false, false), ViewKeys.ScaleAction.First);
    compare(ViewKeys.scaleActionFor(Qt.Key_End, false, false), ViewKeys.ScaleAction.Last);
    compare(ViewKeys.scaleActionFor(Qt.Key_Return, false, false), ViewKeys.ScaleAction.Activate);
    compare(ViewKeys.scaleActionFor(Qt.Key_Enter, false, false), ViewKeys.ScaleAction.Activate);
    compare(ViewKeys.scaleActionFor(Qt.Key_Space, false, false), ViewKeys.ScaleAction.Activate);
    compare(ViewKeys.scaleActionFor(Qt.Key_Space, false, true), ViewKeys.ScaleAction.None);
    compare(ViewKeys.scaleActionFor(Qt.Key_Z, false, false), ViewKeys.ScaleAction.None);
  }
}
