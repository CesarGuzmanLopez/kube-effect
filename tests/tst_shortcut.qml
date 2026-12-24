/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/shortcut.js" as ShortcutGate

TestCase {
  name: "ShortcutGate"

  function test_one_toggle_per_held_press() {
    const gate = ShortcutGate.createGate();
    verify(!ShortcutGate.isHeld(gate));
    // t=0 initial activation opens; repeats at 600 ms and beyond are ignored.
    verify(ShortcutGate.press(gate, 1000));
    verify(ShortcutGate.isHeld(gate));
    for (let t = 1600; t <= 16000; t += 40) {
      verify(!ShortcutGate.press(gate, t));
      verify(ShortcutGate.isHeld(gate));
    }
    // Release of the shortcut key re-arms for a new physical press.
    ShortcutGate.release(gate);
    verify(!ShortcutGate.isHeld(gate));
    verify(ShortcutGate.press(gate, 20000));
    ShortcutGate.release(gate);
    verify(ShortcutGate.press(gate, 20300));
  }

  function test_min_toggle_gap() {
    const gate = ShortcutGate.createGate();
    verify(ShortcutGate.allowToggle(gate, 1000));
    verify(!ShortcutGate.allowToggle(gate, 1299));
    verify(ShortcutGate.allowToggle(gate, 1300));
    // A shortcut press within the gap still arms the hold so its repeats
    // cannot toggle later, even though the immediate toggle is suppressed.
    ShortcutGate.release(gate);
    verify(!ShortcutGate.press(gate, 1400));
    verify(ShortcutGate.isHeld(gate));
    verify(!ShortcutGate.press(gate, 2000));
    ShortcutGate.release(gate);
    verify(ShortcutGate.press(gate, 2000));
  }

  function test_release_keys() {
    verify(ShortcutGate.isReleaseKey(0x43)); // Qt.Key_C
    verify(ShortcutGate.isReleaseKey(0x01000022)); // Qt.Key_Meta
    verify(ShortcutGate.isReleaseKey(0x01000053)); // Qt.Key_Super_L
    verify(ShortcutGate.isReleaseKey(0x01000054)); // Qt.Key_Super_R
    verify(!ShortcutGate.isReleaseKey(0x01000020)); // Qt.Key_Shift
    verify(!ShortcutGate.isReleaseKey(0x01000021)); // Qt.Key_Control
    verify(!ShortcutGate.isReleaseKey(0x01000023)); // Qt.Key_Alt
    verify(ShortcutGate.FALLBACK_MS >= 1500);
  }
}
