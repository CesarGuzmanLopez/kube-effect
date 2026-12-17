/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/keys.js" as ViewKeys

TestCase {
  name: "ViewKeys"

  function test_turn_and_desktop_actions() {
    compare(ViewKeys.actionFor(Qt.Key_Left, false, false), ViewKeys.Action.Left);
    compare(ViewKeys.actionFor(Qt.Key_A, false, false), ViewKeys.Action.Left);
    compare(ViewKeys.actionFor(Qt.Key_Right, false, false), ViewKeys.Action.Right);
    compare(ViewKeys.actionFor(Qt.Key_D, false, false), ViewKeys.Action.Right);
    // Turning repeats with the key.
    compare(ViewKeys.actionFor(Qt.Key_Left, false, true), ViewKeys.Action.Left);
    compare(ViewKeys.actionFor(Qt.Key_A, false, true), ViewKeys.Action.Left);
    compare(ViewKeys.actionFor(Qt.Key_Escape, false, false), ViewKeys.Action.Escape);
    compare(ViewKeys.actionFor(Qt.Key_E, false, false), ViewKeys.Action.Expo);
    compare(ViewKeys.actionFor(Qt.Key_E, false, true), ViewKeys.Action.Expo);
    // Keys with dedicated handlers stay active with Ctrl/Alt/Meta pressed.
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Escape));
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Left));
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Right));
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Return));
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Enter));
    verify(ViewKeys.allowsModifiedKey(Qt.Key_Space));
    verify(!ViewKeys.allowsModifiedKey(Qt.Key_A));
    verify(!ViewKeys.allowsModifiedKey(Qt.Key_E));
    verify(!ViewKeys.allowsModifiedKey(Qt.Key_Tab));
  }

  function test_tab_home_end_digits_and_select() {
    compare(ViewKeys.actionFor(Qt.Key_Tab, false, false), ViewKeys.Action.TabNext);
    compare(ViewKeys.actionFor(Qt.Key_Tab, true, false), ViewKeys.Action.TabPrev);
    compare(ViewKeys.actionFor(Qt.Key_Backtab, false, false), ViewKeys.Action.TabPrev);
    compare(ViewKeys.actionFor(Qt.Key_Home, false, false), ViewKeys.Action.Home);
    compare(ViewKeys.actionFor(Qt.Key_End, false, false), ViewKeys.Action.End);
    for (let digit = 1; digit <= 9; ++digit) {
      const key = 0x30 + digit;
      compare(ViewKeys.digitFor(key), digit);
      compare(ViewKeys.actionFor(key, false, false), ViewKeys.Action.Digit);
      compare(ViewKeys.actionFor(key, false, true), ViewKeys.Action.None);
    }
    compare(ViewKeys.digitFor(Qt.Key_0), 0);
    compare(ViewKeys.actionFor(Qt.Key_0, false, false), ViewKeys.Action.None);
    compare(ViewKeys.actionFor(Qt.Key_Return, false, false), ViewKeys.Action.Select);
    compare(ViewKeys.actionFor(Qt.Key_Enter, false, false), ViewKeys.Action.Select);
    compare(ViewKeys.actionFor(Qt.Key_Space, false, false), ViewKeys.Action.Select);
    compare(ViewKeys.actionFor(Qt.Key_Space, false, true), ViewKeys.Action.None);
  }

  function test_held_axes_and_aliases() {
    compare(ViewKeys.heldKey(Qt.Key_H), Qt.Key_H);
    compare(ViewKeys.heldKey(Qt.Key_J), Qt.Key_J);
    compare(ViewKeys.heldKey(Qt.Key_K), Qt.Key_K);
    compare(ViewKeys.heldKey(Qt.Key_L), Qt.Key_L);
    compare(ViewKeys.heldKey(Qt.Key_Up), Qt.Key_Up);
    compare(ViewKeys.heldKey(Qt.Key_Down), Qt.Key_Down);
    // w/s are the Up/Down held zoom.
    compare(ViewKeys.heldKey(Qt.Key_W), Qt.Key_Up);
    compare(ViewKeys.heldKey(Qt.Key_S), Qt.Key_Down);
    compare(ViewKeys.heldKey(Qt.Key_A), 0);
    compare(ViewKeys.actionFor(Qt.Key_H, false, false), ViewKeys.Action.Held);
    compare(ViewKeys.actionFor(Qt.Key_W, false, false), ViewKeys.Action.Held);
    compare(ViewKeys.actionFor(Qt.Key_Down, false, false), ViewKeys.Action.Held);
    // Auto-repeat is ignored for held axes (the controller tick drives them).
    compare(ViewKeys.actionFor(Qt.Key_H, false, true), ViewKeys.Action.None);
    compare(ViewKeys.actionFor(Qt.Key_Up, false, true), ViewKeys.Action.None);
    compare(ViewKeys.actionFor(Qt.Key_Z, false, false), ViewKeys.Action.None);
  }

  function test_expo_actions() {
    compare(ViewKeys.expoActionFor(Qt.Key_Escape, false, false), ViewKeys.ExpoAction.Exit);
    compare(ViewKeys.expoActionFor(Qt.Key_E, false, false), ViewKeys.ExpoAction.CloseExpo);
    compare(ViewKeys.expoActionFor(Qt.Key_Left, false, false), ViewKeys.ExpoAction.Left);
    compare(ViewKeys.expoActionFor(Qt.Key_H, false, false), ViewKeys.ExpoAction.Left);
    compare(ViewKeys.expoActionFor(Qt.Key_Right, false, true), ViewKeys.ExpoAction.Right);
    compare(ViewKeys.expoActionFor(Qt.Key_L, false, false), ViewKeys.ExpoAction.Right);
    compare(ViewKeys.expoActionFor(Qt.Key_Up, false, false), ViewKeys.ExpoAction.Up);
    compare(ViewKeys.expoActionFor(Qt.Key_K, false, false), ViewKeys.ExpoAction.Up);
    compare(ViewKeys.expoActionFor(Qt.Key_Down, false, false), ViewKeys.ExpoAction.Down);
    compare(ViewKeys.expoActionFor(Qt.Key_J, false, false), ViewKeys.ExpoAction.Down);
    compare(ViewKeys.expoActionFor(Qt.Key_Tab, false, false), ViewKeys.ExpoAction.Next);
    compare(ViewKeys.expoActionFor(Qt.Key_Tab, true, false), ViewKeys.ExpoAction.Prev);
    compare(ViewKeys.expoActionFor(Qt.Key_Backtab, false, false), ViewKeys.ExpoAction.Prev);
    compare(ViewKeys.expoActionFor(Qt.Key_Home, false, false), ViewKeys.ExpoAction.First);
    compare(ViewKeys.expoActionFor(Qt.Key_End, false, false), ViewKeys.ExpoAction.Last);
    compare(ViewKeys.expoActionFor(Qt.Key_Return, false, false), ViewKeys.ExpoAction.Activate);
    compare(ViewKeys.expoActionFor(Qt.Key_Enter, false, false), ViewKeys.ExpoAction.Activate);
    compare(ViewKeys.expoActionFor(Qt.Key_Space, false, false), ViewKeys.ExpoAction.Activate);
    compare(ViewKeys.expoActionFor(Qt.Key_Return, false, true), ViewKeys.ExpoAction.None);
    compare(ViewKeys.expoActionFor(0x31, false, false), ViewKeys.ExpoAction.Digit);
    compare(ViewKeys.expoActionFor(0x31, false, true), ViewKeys.ExpoAction.None);
    compare(ViewKeys.expoActionFor(Qt.Key_Z, false, false), ViewKeys.ExpoAction.None);
  }

  function test_wall_actions() {
    compare(ViewKeys.wallActionFor(Qt.Key_Escape, false, false), ViewKeys.WallAction.Escape);
    compare(ViewKeys.wallActionFor(Qt.Key_E, false, false), ViewKeys.WallAction.Expo);
    compare(ViewKeys.wallActionFor(Qt.Key_E, false, true), ViewKeys.WallAction.Expo);
    compare(ViewKeys.wallActionFor(Qt.Key_Left, false, false), ViewKeys.WallAction.Left);
    compare(ViewKeys.wallActionFor(Qt.Key_A, false, false), ViewKeys.WallAction.Left);
    compare(ViewKeys.wallActionFor(Qt.Key_H, false, false), ViewKeys.WallAction.Left);
    compare(ViewKeys.wallActionFor(Qt.Key_Right, false, false), ViewKeys.WallAction.Right);
    compare(ViewKeys.wallActionFor(Qt.Key_D, false, false), ViewKeys.WallAction.Right);
    compare(ViewKeys.wallActionFor(Qt.Key_L, false, false), ViewKeys.WallAction.Right);
    compare(ViewKeys.wallActionFor(Qt.Key_Up, false, false), ViewKeys.WallAction.Up);
    compare(ViewKeys.wallActionFor(Qt.Key_K, false, false), ViewKeys.WallAction.Up);
    compare(ViewKeys.wallActionFor(Qt.Key_Down, false, false), ViewKeys.WallAction.Down);
    compare(ViewKeys.wallActionFor(Qt.Key_J, false, false), ViewKeys.WallAction.Down);
    // Movement repeats with the key.
    compare(ViewKeys.wallActionFor(Qt.Key_Left, false, true), ViewKeys.WallAction.Left);
    compare(ViewKeys.wallActionFor(Qt.Key_Down, false, true), ViewKeys.WallAction.Down);
    // W/S are the zoom axes; they are not physical Up/Down here.
    compare(ViewKeys.wallActionFor(Qt.Key_W, false, false), ViewKeys.WallAction.ZoomIn);
    compare(ViewKeys.wallActionFor(Qt.Key_S, false, false), ViewKeys.WallAction.ZoomOut);
    compare(ViewKeys.wallActionFor(Qt.Key_Tab, false, false), ViewKeys.WallAction.Next);
    compare(ViewKeys.wallActionFor(Qt.Key_Tab, true, false), ViewKeys.WallAction.Prev);
    compare(ViewKeys.wallActionFor(Qt.Key_Backtab, false, false), ViewKeys.WallAction.Prev);
    compare(ViewKeys.wallActionFor(Qt.Key_Home, false, false), ViewKeys.WallAction.First);
    compare(ViewKeys.wallActionFor(Qt.Key_End, false, false), ViewKeys.WallAction.Last);
    compare(ViewKeys.wallActionFor(Qt.Key_Return, false, false), ViewKeys.WallAction.Select);
    compare(ViewKeys.wallActionFor(Qt.Key_Enter, false, false), ViewKeys.WallAction.Select);
    compare(ViewKeys.wallActionFor(Qt.Key_Space, false, false), ViewKeys.WallAction.Select);
    compare(ViewKeys.wallActionFor(Qt.Key_Return, false, true), ViewKeys.WallAction.None);
    compare(ViewKeys.wallActionFor(0x31, false, false), ViewKeys.WallAction.Digit);
    compare(ViewKeys.wallActionFor(0x39, false, true), ViewKeys.WallAction.None);
    compare(ViewKeys.wallActionFor(Qt.Key_Z, false, false), ViewKeys.WallAction.None);
  }
}
