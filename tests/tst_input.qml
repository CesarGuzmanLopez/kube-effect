/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "Input"

  function test_edge_enums_and_bool_defaults() {
    compare(Constants.EdgeAction.None, 0);
    compare(Constants.EdgeAction.ToggleCube, 1);
    compare(Constants.EdgeAction.PreviousDesktop, 2);
    compare(Constants.EdgeAction.NextDesktop, 3);
    compare(Constants.DEFAULT_EDGE_ACTION, Constants.EdgeAction.None);
    compare(Constants.edgeAction(undefined), Constants.EdgeAction.None);
    compare(Constants.edgeAction(null), Constants.EdgeAction.None);
    compare(Constants.edgeAction(99), Constants.EdgeAction.None);
    compare(Constants.edgeAction("1"), Constants.EdgeAction.None);
    compare(Constants.edgeAction(1), Constants.EdgeAction.ToggleCube);
    compare(Constants.edgeAction(2), Constants.EdgeAction.PreviousDesktop);
    compare(Constants.edgeAction(3), Constants.EdgeAction.NextDesktop);

    compare(Constants.EdgeSide.Top, 0);
    compare(Constants.EdgeSide.Bottom, 1);
    compare(Constants.EdgeSide.Left, 2);
    compare(Constants.EdgeSide.Right, 3);
    compare(Constants.DEFAULT_EDGE_SIDE, Constants.EdgeSide.Left);
    compare(Constants.edgeSide(undefined), Constants.EdgeSide.Left);
    compare(Constants.edgeSide(99), Constants.EdgeSide.Left);
    compare(Constants.edgeSide("0"), Constants.EdgeSide.Left);
    compare(Constants.edgeSide(0), Constants.EdgeSide.Top);
    compare(Constants.edgeSide(1), Constants.EdgeSide.Bottom);
    compare(Constants.edgeSide(2), Constants.EdgeSide.Left);
    compare(Constants.edgeSide(3), Constants.EdgeSide.Right);

    compare(Constants.DEFAULT_DRAG_INERTIA, true);
    compare(Constants.DEFAULT_WHEEL_ROTATE, false);
    compare(Constants.DEFAULT_GESTURES_ON, false);
    compare(Constants.DEFAULT_MULTI_SCREEN, false);
    compare(Constants.flag(undefined, Constants.DEFAULT_MULTI_SCREEN), false);
    compare(Constants.flag(true, Constants.DEFAULT_MULTI_SCREEN), true);
    // MultiScreen overrides the CursorScreenOnly gate on every output.
    verify(Constants.drawOnScreen(true, "output-a", "output-b", true));
    verify(!Constants.drawOnScreen(true, "output-a", "output-b", false));
    verify(Constants.drawOnScreen(false, "output-a", "output-b", false));
    verify(Constants.drawOnScreen(true, "", "output-b", false));
    compare(Constants.flag(undefined, Constants.DEFAULT_DRAG_INERTIA), true);
    compare(Constants.flag(false, Constants.DEFAULT_DRAG_INERTIA), false);
    compare(Constants.flag(undefined, Constants.DEFAULT_WHEEL_ROTATE), false);
    compare(Constants.flag(true, Constants.DEFAULT_WHEEL_ROTATE), true);
    compare(Constants.flag(undefined, Constants.DEFAULT_GESTURES_ON), false);
    compare(Constants.flag(true, Constants.DEFAULT_GESTURES_ON), true);
  }

  function test_neighborDesktopIndex() {
    compare(Constants.neighborDesktopIndex(0, 3, 1), 1);
    compare(Constants.neighborDesktopIndex(1, 3, 1), 2);
    compare(Constants.neighborDesktopIndex(2, 3, 1), 0);
    compare(Constants.neighborDesktopIndex(0, 3, -1), 2);
    compare(Constants.neighborDesktopIndex(2, 3, -1), 1);
    compare(Constants.neighborDesktopIndex(0, 1, 1), 0);
    compare(Constants.neighborDesktopIndex(0, 1, -1), 0);
    // Multi-step and large cyclic deltas wrap.
    compare(Constants.neighborDesktopIndex(2, 4, -3), 3);
    compare(Constants.neighborDesktopIndex(0, 4, 9), 1);
    compare(Constants.neighborDesktopIndex(-1, 3, 0), 2);
    compare(Constants.neighborDesktopIndex(5, 3, 0), 2);
    // Garbage never returns NaN: empty count -> -1, bad delta keeps current.
    compare(Constants.neighborDesktopIndex(1, 0, 1), -1);
    compare(Constants.neighborDesktopIndex(1, NaN, 1), -1);
    compare(Constants.neighborDesktopIndex(1, "x", 1), -1);
    compare(Constants.neighborDesktopIndex(undefined, 3, 1), 1);
    compare(Constants.neighborDesktopIndex("x", 3, -1), 2);
    compare(Constants.neighborDesktopIndex(1, 3, undefined), 1);
  }
}
