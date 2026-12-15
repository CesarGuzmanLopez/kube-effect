/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/expoNav.js" as ExpoNav

TestCase {
  name: "ExpoNav"

  function test_clamp_cycle_first_last() {
    compare(ExpoNav.clampIndex(2, 4), 2);
    compare(ExpoNav.clampIndex(-3, 4), 0);
    compare(ExpoNav.clampIndex(9, 4), 3);
    compare(ExpoNav.clampIndex(NaN, 4), 0);
    compare(ExpoNav.clampIndex(0, 0), -1);
    compare(ExpoNav.firstIndex(3), 0);
    compare(ExpoNav.lastIndex(3), 2);
    compare(ExpoNav.firstIndex(0), -1);
    compare(ExpoNav.lastIndex(-2), -1);
    compare(ExpoNav.cycleIndex(2, 3, 1), 0);
    compare(ExpoNav.cycleIndex(0, 3, -1), 2);
    compare(ExpoNav.cycleIndex(1, 3, 5), 0);
    compare(ExpoNav.cycleIndex(1, 0, 1), -1);
    compare(ExpoNav.cycleIndex("bad", 3, 1), 1);
  }

  function test_grid_step_4_faces_2x2() {
    compare(ExpoNav.gridStep(0, 4, 2, 2, 1, 0), 1);
    compare(ExpoNav.gridStep(0, 4, 2, 2, 0, 1), 2);
    compare(ExpoNav.gridStep(2, 4, 2, 2, 1, 0), 3);
    compare(ExpoNav.gridStep(3, 4, 2, 2, 0, 1), 3);
    compare(ExpoNav.gridStep(0, 4, 2, 2, -1, 0), 0);
    compare(ExpoNav.gridStep(1, 4, 2, 2, 1, 0), 1);
    compare(ExpoNav.gridStep(3, 4, 2, 2, 0, -1), 1);
  }

  function test_grid_step_ragged_last_row_and_guards() {
    // 5 faces in 3 columns: rows [0,1,2], [3,4]. Down from col 1 picks 4;
    // down from col 2 clamps to the last existing face 4.
    compare(ExpoNav.gridStep(1, 5, 3, 2, 0, 1), 4);
    compare(ExpoNav.gridStep(2, 5, 3, 2, 0, 1), 4);
    compare(ExpoNav.gridStep(4, 5, 3, 2, 0, -1), 1);
    compare(ExpoNav.gridStep(4, 5, 3, 2, 1, 0), 4);
    // Garbage inputs stay finite.
    compare(ExpoNav.gridStep(NaN, 5, 0, NaN, 0, 1), 1);
    compare(ExpoNav.gridStep(0, 0, 2, 2, 1, 0), -1);
    const guarded = ExpoNav.gridStep(100, 5, 3, 2, 0, 0);
    verify(guarded >= 0 && guarded < 5);
  }
}
