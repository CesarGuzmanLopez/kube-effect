/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/wobble.js" as Wobble

TestCase {
  name: "Wobble"

  function test_constants_are_small_and_positive() {
    verify(Wobble.WOBBLE_AMPLITUDE_PX > 0 && Wobble.WOBBLE_AMPLITUDE_PX <= 8);
    verify(Wobble.WOBBLE_SPEED > 0);
    verify(Wobble.WOBBLE_FREQ_U > 0 && Wobble.WOBBLE_FREQ_V > 0);
    compare(Wobble.wobblePeak(-5), 0);
    compare(Wobble.wobblePeak(3), 3);
  }

  function test_offset_is_bounded_and_evolves_with_time() {
    const a = Wobble.wobbleOffset(0.5, 0.5, 0, 4);
    const b = Wobble.wobbleOffset(0.5, 0.5, 0.3, 4);
    verify(Math.abs(a) <= 4);
    verify(Math.abs(b) <= 4);
    verify(a !== b);
    compare(Wobble.wobbleOffset(0.5, 0.5, 1, 0), 0);
    // At t = 0, u = v = 0 the phase is 0: sin(0) = 0.
    compare(Wobble.wobbleOffset(0, 0, 0, 4), 0);
    verify(Wobble.wobbleOffset(0, 0, 0, 4) === 0);
  }

  function test_garbage_stays_finite() {
    verify(Number.isFinite(Wobble.wobbleOffset(NaN, "bad", null, "x")));
    verify(Number.isFinite(Wobble.wobbleOffset(undefined, undefined, NaN, NaN)));
    compare(Wobble.wobbleOffset(0, 0, 0, NaN), 0);
  }
}
