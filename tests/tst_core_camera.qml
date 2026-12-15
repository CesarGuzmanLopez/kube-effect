/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "CoreResolversCamera"

  function test_camera_azimuth_nudge_wraps_or_clamps() {
    // One hjkl press moves 5 deg, no face snap and no desktop change.
    compare(Constants.CAMERA_KEY_STEP_DEG, 5);
    // Open range (both bounds unset): wrap modulo 360, like the drag.
    compare(Constants.nudgeAzimuth(350, 1, Constants.CAMERA_KEY_STEP_DEG, null, null), 355);
    compare(Constants.nudgeAzimuth(358, 1, Constants.CAMERA_KEY_STEP_DEG, null, null), 3);
    compare(Constants.nudgeAzimuth(2, -1, Constants.CAMERA_KEY_STEP_DEG, null, null), -3);
    compare(Constants.nudgeAzimuth(10, 1, 5, undefined, undefined), 15);
    // Limited shape: the sum clamps to the range, it never wraps past it.
    compare(Constants.nudgeAzimuth(10, 1, 5, -80, 80), 15);
    compare(Constants.nudgeAzimuth(78, 1, 5, -80, 80), 80);
    compare(Constants.nudgeAzimuth(-78, -1, 5, -80, 80), -80);
    // Garbage never answers NaN: a bad azimuth starts at the front, a bad
    // direction keeps the pose, a bad step falls back to the key constant and
    // a garbage bound reads as an open range.
    compare(Constants.nudgeAzimuth(NaN, 1, 5, null, null), 5);
    compare(Constants.nudgeAzimuth(100, NaN, 5, -80, 80), 80);
    compare(Constants.nudgeAzimuth(350, undefined, 5, null, null), 350);
    compare(Constants.nudgeAzimuth(0, 1, NaN, null, null), 5);
    compare(Constants.nudgeAzimuth(358, 1, 5, NaN, NaN), 3);
    verify(!isNaN(Constants.nudgeAzimuth(NaN, NaN, NaN, NaN, NaN)));
  }

  function test_camera_tilt_keys_reach_both_bounds() {
    // One press is 5 deg and direction > 0 is up.
    compare(Constants.stepElevation(0, 1, -30, 30, Constants.CAMERA_KEY_STEP_DEG), 5);
    compare(Constants.stepElevation(0, -1, -30, 30, Constants.CAMERA_KEY_STEP_DEG), -5);
    // Pressing past a bound stops ON it, never beyond.
    let elevation = 0;
    for (let i = 0; i < 20; ++i) {
      elevation = Constants.stepElevation(elevation, 1, -30, 30, Constants.CAMERA_KEY_STEP_DEG);
      verify(elevation <= 30);
    }
    compare(elevation, 30);
    for (let i = 0; i < 40; ++i) {
      elevation = Constants.stepElevation(elevation, -1, -30, 30, Constants.CAMERA_KEY_STEP_DEG);
      verify(elevation >= -30);
    }
    compare(elevation, -30);
    // A pose already outside the range is pulled back onto the bound.
    compare(Constants.stepElevation(45, 1, -30, 30, 5), 30);
    // Garbage never answers NaN: a bad elevation starts at the bound it
    // travels from, a bad direction keeps the pose, a bad step falls back.
    compare(Constants.stepElevation(NaN, 1, -30, 30, 5), -25);
    compare(Constants.stepElevation(NaN, -1, -30, 30, 5), 25);
    compare(Constants.stepElevation(undefined, 1, -30, 30, 5), -25);
    compare(Constants.stepElevation("garbage", 1, -30, 30, 5), -25);
    compare(Constants.stepElevation(10, NaN, -30, 30, 5), 10);
    compare(Constants.stepElevation(10, undefined, -30, 30, 5), 10);
    compare(Constants.stepElevation(0, 1, -30, 30, NaN), 5);
    compare(Constants.stepElevation(0, 1, -30, 30, 0), 5);
    // No bounds: open range, the step still applies.
    compare(Constants.stepElevation(0, 1, null, null, 5), 5);
    verify(!isNaN(Constants.stepElevation(NaN, 1, NaN, NaN, NaN)));
  }

  function test_camera_zoom_keys_clamp_like_the_wheel() {
    const min = 1200;
    const max = 16000;
    compare(Constants.CAMERA_ZOOM_STEP, 0.85);
    // In multiplies by the factor (closer), out divides it.
    fuzzyCompare(Constants.stepZoom(2000, 1, min, max, Constants.CAMERA_ZOOM_STEP), 1700, 1e-9);
    fuzzyCompare(Constants.stepZoom(2000, -1, min, max, Constants.CAMERA_ZOOM_STEP), 2000 / 0.85, 1e-9);
    // A ratio, not an offset: the same press moves twice as far on twice the
    // radius.
    fuzzyCompare(Constants.stepZoom(4000, 1, min, max, Constants.CAMERA_ZOOM_STEP), 3400, 1e-9);
    // Presses clamp at both ends of the wheel range.
    let radius = 2000;
    for (let i = 0; i < 200; ++i) {
      radius = Constants.stepZoom(radius, 1, min, max, Constants.CAMERA_ZOOM_STEP);
      verify(radius >= min);
    }
    fuzzyCompare(radius, min, 1e-9);
    for (let i = 0; i < 200; ++i) {
      radius = Constants.stepZoom(radius, -1, min, max, Constants.CAMERA_ZOOM_STEP);
      verify(radius <= max);
    }
    fuzzyCompare(radius, max, 1e-9);
    // Garbage direction answers the incoming radius clamped; garbage radius
    // starts at the bound it comes from, and nothing answers NaN.
    fuzzyCompare(Constants.stepZoom(2000, NaN, min, max, 0.85), 2000, 1e-9);
    fuzzyCompare(Constants.stepZoom(10, NaN, min, max, 0.85), min, 1e-9);
    fuzzyCompare(Constants.stepZoom(1e9, NaN, min, max, 0.85), max, 1e-9);
    fuzzyCompare(Constants.stepZoom(NaN, 1, min, max, 0.85), max * 0.85, 1e-9);
    fuzzyCompare(Constants.stepZoom(NaN, -1, min, max, 0.85), min / 0.85, 1e-9);
    verify(!isNaN(Constants.stepZoom(NaN, NaN, NaN, NaN, NaN)));
    // Garbage factor falls back to the key constant.
    fuzzyCompare(Constants.stepZoom(2000, 1, min, max, NaN), 1700, 1e-9);
  }

  function test_camera_held_keys_step_with_the_frame() {
    // CAMERA_KEY_HOLD_HZ = 8: a held key covers 8 steps per second, so a hold
    // moves at 40 deg/s while a tap stays one CAMERA_KEY_STEP_DEG step.
    compare(Constants.CAMERA_KEY_HOLD_HZ, 8);
    compare(Constants.CAMERA_KEY_STEP_DEG, 5);
    compare(Constants.CAMERA_KEY_STEP_DEG * Constants.CAMERA_KEY_HOLD_HZ, 40);
    // Step count for one frame. dt clamps to 0..0.1 s so a stalled frame
    // cannot jump, and garbage answers 0 (no motion, never NaN).
    compare(Constants.holdSteps(0, Constants.CAMERA_KEY_HOLD_HZ), 0);
    fuzzyCompare(Constants.holdSteps(0.016, Constants.CAMERA_KEY_HOLD_HZ), 0.128, 1e-9);
    fuzzyCompare(Constants.holdSteps(0.1, Constants.CAMERA_KEY_HOLD_HZ), 0.8, 1e-9);
    // A 1 s frame is clamped to the 0.1 s ceiling: 0.8 steps, never 8.
    fuzzyCompare(Constants.holdSteps(1, Constants.CAMERA_KEY_HOLD_HZ), 0.8, 1e-9);
    compare(Constants.holdSteps(NaN, 8), 0);
    compare(Constants.holdSteps(undefined, 8), 0);
    compare(Constants.holdSteps(null, 8), 0);
    compare(Constants.holdSteps("garbage", 8), 0);
    compare(Constants.holdSteps(-0.5, 8), 0);
    // A garbage rate falls back to the factory 8 Hz.
    fuzzyCompare(Constants.holdSteps(0.1, NaN), 0.8, 1e-9);
    fuzzyCompare(Constants.holdSteps(0.1, undefined), 0.8, 1e-9);
  }

  function test_camera_held_zoom_and_axes_combine() {
    const min = 1200;
    const max = 16000;
    const frameSteps = Constants.holdSteps(0.016, Constants.CAMERA_KEY_HOLD_HZ);
    // The zoom uses the same step count as a fractional exponent: 0.85^0.128
    // is one frame, inside the bounds, moving in the right direction.
    const exposure = Math.pow(Constants.CAMERA_ZOOM_STEP, frameSteps);
    verify(exposure < 1);
    const closer = Constants.stepZoom(2000, 1, min, max, exposure);
    verify(closer < 2000 && closer >= min);
    // A frame zooms less than a whole tap but still moves.
    const tapCloser = Constants.stepZoom(2000, 1, min, max, Constants.CAMERA_ZOOM_STEP);
    verify(closer > tapCloser);
    const farther = Constants.stepZoom(2000, -1, min, max, exposure);
    verify(farther > 2000 && farther <= max);
    // Up+Down cancel: direction 0 keeps the radius.
    fuzzyCompare(Constants.stepZoom(2000, 0, min, max, exposure), 2000, 1e-9);
    // One second of held zoom: 62 frames of 16 ms is 62 * 0.128 steps, so the
    // product is 0.85^(62*0.128) and lands within 2 % of the eight whole tap
    // steps the 8 steps per second buy.
    let radius = 8000;
    for (let frame = 0; frame < 62; ++frame) {
      radius = Constants.stepZoom(radius, 1, min, max, exposure);
    }
    fuzzyCompare(radius, 8000 * Math.pow(Constants.CAMERA_ZOOM_STEP, 62 * frameSteps), 1e-9);
    verify(Math.abs(radius - 8000 * Math.pow(Constants.CAMERA_ZOOM_STEP, Constants.CAMERA_KEY_HOLD_HZ)) < 0.02 * radius);
    // The bounds still hold on the fractional path.
    fuzzyCompare(Constants.stepZoom(min, 1, min, max, exposure), min, 1e-9);
    fuzzyCompare(Constants.stepZoom(max, -1, min, max, exposure), max, 1e-9);
    // Combined axes: one dt advances yaw and pitch through two separate
    // helpers, so h+Up turns and tilts in the same frame and the tilt is not
    // pinned to the middle of its range.
    const stepDeg = Constants.CAMERA_KEY_STEP_DEG * frameSteps;
    const azimuth = Constants.nudgeAzimuth(10, 1, stepDeg, null, null);
    const elevation = Constants.stepElevation(0, 1, -30, 30, stepDeg);
    fuzzyCompare(azimuth, 10 + 5 * frameSteps, 1e-9);
    fuzzyCompare(elevation, 5 * frameSteps, 1e-9);
    verify(azimuth > 10 && elevation > 0 && elevation < 30);
    // h+l and j+k cancel out: direction 0 keeps both angles.
    compare(Constants.nudgeAzimuth(10, 0, stepDeg, null, null), 10);
    compare(Constants.stepElevation(7, 0, -30, 30, stepDeg), 7);
    // A held limited shape still stops on the bound instead of wrapping.
    fuzzyCompare(Constants.nudgeAzimuth(79.5, 1, stepDeg, -80, 80), 80, 1e-9);
  }
}
