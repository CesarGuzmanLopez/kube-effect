/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "Inertia"

  function test_inertia_velocity_clamps_and_rejects_garbage() {
    fuzzyCompare(Constants.inertiaVelocity(100), 100, 1e-9);
    fuzzyCompare(Constants.inertiaVelocity(-100), -100, 1e-9);
    fuzzyCompare(Constants.inertiaVelocity(1e9), Constants.INERTIA_MAX_SPEED_DEG, 1e-9);
    fuzzyCompare(Constants.inertiaVelocity(-1e9), -Constants.INERTIA_MAX_SPEED_DEG, 1e-9);
    compare(Constants.inertiaVelocity(undefined), 0);
    compare(Constants.inertiaVelocity(null), 0);
    compare(Constants.inertiaVelocity(NaN), 0);
    compare(Constants.inertiaVelocity("garbage"), 0);
    compare(Constants.DEFAULT_DRAG_INERTIA, true);
  }

  function test_inertia_step_decays_exponentially_and_integrates() {
    const dt = 0.016;
    const step = Constants.inertiaStep(360, dt);
    const decay = Math.exp(-dt / Constants.INERTIA_DECAY_SECONDS);
    fuzzyCompare(step.velocity, 360 * decay, 1e-9);
    fuzzyCompare(step.delta, 360 * Constants.INERTIA_DECAY_SECONDS * (1 - decay), 1e-9);
    verify(step.velocity < 360);
    verify(step.delta > 0);
    // Negative velocity moves the other way with the same decay.
    const back = Constants.inertiaStep(-360, dt);
    fuzzyCompare(back.velocity, -360 * decay, 1e-9);
    fuzzyCompare(back.delta, -step.delta, 1e-9);
    // Speed cap applies before the step.
    const capped = Constants.inertiaStep(1e9, dt);
    verify(capped.velocity <= Constants.INERTIA_MAX_SPEED_DEG);
    // A stalled frame clamps dt to INERTIA_DT_MAX.
    const stalled = Constants.inertiaStep(100, 1);
    const clamped = Constants.inertiaStep(100, Constants.INERTIA_DT_MAX);
    fuzzyCompare(stalled.delta, clamped.delta, 1e-9);
    fuzzyCompare(stalled.velocity, clamped.velocity, 1e-9);
    // Zero/garbage never moves and never answers NaN.
    const still = Constants.inertiaStep(0, 0.016);
    compare(still.velocity, 0);
    compare(still.delta, 0);
    const garbage = Constants.inertiaStep(NaN, "x");
    compare(garbage.velocity, 0);
    compare(garbage.delta, 0);
    const zeroDt = Constants.inertiaStep(360, 0);
    fuzzyCompare(zeroDt.velocity, 360, 1e-9);
    compare(zeroDt.delta, 0);
    verify(!isNaN(Constants.inertiaStep(360, NaN).delta));
    // Over all frames the travel is bounded by v0 * tau (exact exponential
    // integral), never growing with smaller frames.
    let velocity = 360;
    let total = 0;
    for (let i = 0; i < 120; ++i) {
      const s = Constants.inertiaStep(velocity, 0.016);
      velocity = s.velocity;
      total += s.delta;
    }
    verify(total > 0 && total < 360 * Constants.INERTIA_DECAY_SECONDS);
    verify(Math.abs(total - 360 * Constants.INERTIA_DECAY_SECONDS) < 1);
  }

  function test_inertia_stop_threshold_and_snap_angle() {
    compare(Constants.inertiaStopped(0), true);
    compare(Constants.inertiaStopped(Constants.INERTIA_STOP_SPEED_DEG - 1), true);
    compare(Constants.inertiaStopped(Constants.INERTIA_STOP_SPEED_DEG), false);
    compare(Constants.inertiaStopped(-Constants.INERTIA_STOP_SPEED_DEG), false);
    compare(Constants.inertiaStopped(undefined), true);
    // Ring faces: nearest in either direction, continuous around the wrap.
    fuzzyCompare(Constants.nearestFaceAngle(100, [0, 120, 240], null, null), 120, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(10, [0, 120, 240], null, null), 0, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(350, [0, 120, 240], null, null), 360, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(350, [0, 120, 240], null, null) % 360, 0, 1e-9);
    // Sheet two faces.
    fuzzyCompare(Constants.nearestFaceAngle(170, [0, 180], null, null), 180, 1e-9);
    // Limited range clamps the nearest face.
    fuzzyCompare(Constants.nearestFaceAngle(30, [0, 180], -80, 80), 0, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(170, [0, 180], -80, 80), 80, 1e-9);
    // Garbage faces answers the clamped current angle; garbage azimuth -> 0.
    fuzzyCompare(Constants.nearestFaceAngle(42, [], null, null), 42, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(42, null, -80, 80), 42, 1e-9);
    fuzzyCompare(Constants.nearestFaceAngle(NaN, [0, 90], null, null), 0, 1e-9);
    // Garbage entries in the face list are skipped.
    fuzzyCompare(Constants.nearestFaceAngle(95, [NaN, 90, "x"], null, null), 90, 1e-9);
  }

  function test_zoom_radius_clamps_pinch_factor() {
    fuzzyCompare(Constants.zoomRadius(2000, 0.9, 1200, 16000), 1800, 1e-9);
    fuzzyCompare(Constants.zoomRadius(2000, 1.1, 1200, 16000), 2200, 1e-9);
    fuzzyCompare(Constants.zoomRadius(1210, 0.9, 1200, 16000), 1200, 1e-9);
    fuzzyCompare(Constants.zoomRadius(15000, 1.1, 1200, 16000), 16000, 1e-9);
    // Garbage factor keeps the clamped current radius; non-positive rejected.
    fuzzyCompare(Constants.zoomRadius(2000, NaN, 1200, 16000), 2000, 1e-9);
    fuzzyCompare(Constants.zoomRadius(2000, 0, 1200, 16000), 2000, 1e-9);
    fuzzyCompare(Constants.zoomRadius(2000, -1, 1200, 16000), 2000, 1e-9);
    fuzzyCompare(Constants.zoomRadius(10, 1.1, 1200, 16000), 1200, 1e-9);
    fuzzyCompare(Constants.zoomRadius(NaN, 1.1, 1200, 16000), 1200, 1e-9);
  }
}
