/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "CameraPan"

  function test_pan_offset_applies_and_clamps_to_radius_fraction() {
    let p = Constants.panOffset(0, 0, 100, 50, 1000, 0.5);
    fuzzyCompare(p.x, 100, 1e-9);
    fuzzyCompare(p.y, 50, 1e-9);
    p = Constants.panOffset(450, -450, 200, -200, 1000, 0.5);
    fuzzyCompare(p.x, 500, 1e-9);
    fuzzyCompare(p.y, -500, 1e-9);
    // A limit above 1 caps at one radius; 0 freezes the axis at the origin.
    p = Constants.panOffset(0, 0, 900, 900, 100, 2);
    fuzzyCompare(p.x, 100, 1e-9);
    fuzzyCompare(p.y, 100, 1e-9);
    p = Constants.panOffset(10, -10, 50, -50, 1000, 0);
    fuzzyCompare(p.x, 0, 1e-9);
    fuzzyCompare(p.y, 0, 1e-9);
    // Default limit is 0.5 * radius.
    p = Constants.panOffset(0, 0, 9999, -9999, 200, null);
    fuzzyCompare(p.x, 100, 1e-9);
    fuzzyCompare(p.y, -100, 1e-9);
  }

  function test_pan_offset_never_answers_nan_or_moves_on_garbage() {
    let p = Constants.panOffset(NaN, undefined, NaN, "garbage", 1000, 0.5);
    fuzzyCompare(p.x, 0, 1e-9);
    fuzzyCompare(p.y, 0, 1e-9);
    // A non-finite radius falls back to 1; a negative radius clamps to 0.
    p = Constants.panOffset(0, 0, 5, -5, null, 0.5);
    fuzzyCompare(p.x, 0.5, 1e-9);
    fuzzyCompare(p.y, -0.5, 1e-9);
    p = Constants.panOffset(0, 0, 5, 5, -10, 0.5);
    fuzzyCompare(p.x, 0, 1e-9);
    fuzzyCompare(p.y, 0, 1e-9);
    // Out-of-range current values are pulled onto the limit too.
    p = Constants.panOffset(900, -900, 0, 0, 1000, 0.25);
    fuzzyCompare(p.x, 250, 1e-9);
    fuzzyCompare(p.y, -250, 1e-9);
  }
}
