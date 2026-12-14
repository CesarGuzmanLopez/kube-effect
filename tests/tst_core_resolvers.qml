/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "CoreResolvers"

  function test_background_shape_opacity_and_distance() {
    compare(Constants.backgroundMode(99), Constants.Background.Image);
    compare(Constants.backgroundMode(Constants.Background.Color), Constants.Background.Color);
    compare(Constants.shape(99), Constants.Shape.Polygon);
    compare(Constants.shape(Constants.Shape.Globe), Constants.Shape.Globe);
    compare(Constants.shapeName(Constants.Shape.Globe), "globe");
    compare(Constants.shape(Constants.Shape.Star), Constants.Shape.Star);
    compare(Constants.shapeName(Constants.Shape.Star), "star");
    fuzzyCompare(Constants.globeRadius(1, 100, 0), 100 / (2 * Math.PI), 1e-9);
    fuzzyCompare(Constants.globeRadius(3, 100, 0), 300 / (2 * Math.PI), 1e-9);
    compare(Constants.globeRadius(0, 100, 0), 0);
    verify(Constants.STAR_TENT_DEG > 0 && Constants.STAR_TENT_DEG <= 20);
    compare(Constants.STAR_TENT_DEG, 20);
    // StarPointDepth: Int 40..95, factory 70; garbage keeps the factory.
    compare(Constants.DEFAULT_STAR_POINT_DEPTH, 70);
    compare(Constants.STAR_POINT_DEPTH_MIN, 40);
    compare(Constants.STAR_POINT_DEPTH_MAX, 95);
    compare(Constants.starPointDepth(undefined), 70);
    compare(Constants.starPointDepth(null), 70);
    compare(Constants.starPointDepth(NaN), 70);
    compare(Constants.starPointDepth(10), 40);
    compare(Constants.starPointDepth(99), 95);
    compare(Constants.starPointDepth(70.9), 70);
    compare(Constants.starPointDepth("80"), 80);
    compare(Constants.faceOpacity(-2, 0.8, false), 0.1);
    compare(Constants.faceOpacity(4, 2, false), 1);
    compare(Constants.faceOpacity(null, 0.4, true), 0.4);
    // RotationTransparency ships true so the pre-switch behavior stays.
    compare(Constants.DEFAULT_ROTATION_TRANSPARENCY, true);
    compare(Constants.flag(undefined, Constants.DEFAULT_ROTATION_TRANSPARENCY), true);
    compare(Constants.flag(false, Constants.DEFAULT_ROTATION_TRANSPARENCY), false);
    compare(Constants.distanceFactor(0), 0.5);
    compare(Constants.distanceFactor(99), 5);
    compare(Constants.distanceFactor(undefined), Constants.DISTANCE_FACTOR_DEFAULT);
  }

  function test_cylinder_arrow_and_gradient_geometry() {
    fuzzyCompare(Constants.cylinderRadius(4, 100, 0), 200 / Math.PI, 1e-9);
    compare(Constants.cylinderRadius(0, 100, 0), 0);
    compare(Constants.arrowAzimuth(0, 1, 90, null, null, []), 90);
    compare(Constants.arrowAzimuth(270, 1, 90, null, null, []), 360);
    compare(Constants.gradientStopMargin(0, 100, 0, false), 0);
    verify(Constants.gradientStopMargin(100, 100, 30, false) > 0);
    compare(Constants.azimuthRangeFor(Constants.Shape.Cylinder, 4, true), [null, null]);
    compare(Constants.azimuthRangeFor(Constants.Shape.Globe, 4, true), [null, null]);
    compare(Constants.azimuthRangeFor(Constants.Shape.Globe, 1, false), [-80, 80]);
    compare(Constants.autoRotateDelay(undefined), 5);
    compare(Constants.autoRotateDelay(-3), 0);
    compare(Constants.autoRotateDelay(999), 120);
    fuzzyCompare(Constants.autoRotateSpeed(undefined), 0.15, 1e-9);
    fuzzyCompare(Constants.autoRotateSpeed(0), 0.01, 1e-9);
    fuzzyCompare(Constants.autoRotateSpeed(99), 5, 1e-9);
    fuzzyCompare(Constants.autoRotateSpeed(0.15) * 36, 5.4, 1e-9);
    compare(Constants.azimuthRangeFor(Constants.Shape.Polygon, 1, false), [-80, 80]);
  }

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

  function test_interior_caps_and_floor_are_clamped() {
    compare(Constants.interiorOffsetPx(200, Constants.InteriorOffsetXUnits.Percent, 50), 50);
    compare(Constants.interiorOffsetPx(-200, Constants.InteriorOffsetXUnits.Percent, 50), -50);
    compare(Constants.interiorOffsetPx(999, Constants.InteriorOffsetXUnits.Pixels, 50), 500);
    compare(Constants.interiorOffsetPx(null, Constants.InteriorOffsetXUnits.Pixels, 50), 0);
    compare(Constants.capOpacity(50), 0.5);
    // Factory cap opacity 60 (main.xml CapTopOpacity/CapBottomOpacity).
    compare(Constants.DEFAULT_CAP_OPACITY, 60);
    compare(Constants.capOpacity(undefined), 0.6);
    compare(Constants.floorIor(99), 3);
    compare(Constants.floorIor(undefined), 1.5);
    compare(Constants.floorStrength(1), 0);
    compare(Constants.floorStrength(3), 1);
  }

  function test_cap_content_defaults_to_the_side_colour() {
    // Each cap has its OWN background: Color is the first choice and the
    // schema default on BOTH sides; unknown kwinrc values fall back to it.
    // Background stays the last (append-only) choice, never the default.
    compare(Constants.CapTopContent.Color, 0);
    compare(Constants.CapTopContent.Background, 3);
    compare(Constants.CapBottomContent.Background, 3);
    compare(Constants.DEFAULT_CAP_TOP_CONTENT, Constants.CapTopContent.Color);
    compare(Constants.DEFAULT_CAP_BOTTOM_CONTENT, Constants.CapBottomContent.Color);
    compare(Constants.capContent(undefined), Constants.CapTopContent.Color);
    compare(Constants.capContent(null), Constants.CapTopContent.Color);
    compare(Constants.capContent(99), Constants.CapTopContent.Color);
    compare(Constants.capContent("2"), Constants.CapTopContent.Color);
    // The explicit choices keep working.
    compare(Constants.capContent(0), Constants.CapTopContent.Color);
    compare(Constants.capContent(1), Constants.CapTopContent.Gradient);
    compare(Constants.capContent(2), Constants.CapTopContent.Image);
    compare(Constants.capContent(3), Constants.CapTopContent.Background);
    // Background paint: the panorama only wins on an equirect Image; the flat
    // caps scale any Image onto the cap, and colour/gradient/video map to the
    // Background colours.
    compare(Constants.capBackgroundPaint(Constants.Background.Image, true, true, true), Constants.CapBackgroundPaint.Image);
    compare(Constants.capBackgroundPaint(Constants.Background.Image, false, true, true), Constants.CapBackgroundPaint.Color);
    compare(Constants.capBackgroundPaint(Constants.Background.Image, false, true, false), Constants.CapBackgroundPaint.Image);
    compare(Constants.capBackgroundPaint(Constants.Background.Color, true, true, true), Constants.CapBackgroundPaint.Color);
    compare(Constants.capBackgroundPaint(Constants.Background.Gradient, true, true, true), Constants.CapBackgroundPaint.Gradient);
    compare(Constants.capBackgroundPaint(Constants.Background.Video, true, true, true), Constants.CapBackgroundPaint.Color);
    compare(Constants.capBackgroundPaint(Constants.Background.Image, true, false, true), Constants.CapBackgroundPaint.Color);
    compare(Constants.capBackgroundSource(Constants.Background.Image, true, "panorama.exr", true), "panorama.exr");
    compare(Constants.capBackgroundSource(Constants.Background.Image, false, "panorama.exr", true), "");
    compare(Constants.capBackgroundSource(Constants.Background.Image, false, "picture.png", false), "picture.png");
    compare(Constants.capBackgroundSource(Constants.Background.Video, true, "clip.mp4", true), "");
    compare(Constants.capBackgroundSource(Constants.Background.Color, true, "panorama.exr", true), "");
  }

  function test_cap_side_gate_is_independent_per_side() {
    // Per-side truth table: the north cap draws ONLY with CapTop on and the
    // south ONLY with CapBottom on; on the globe an off side stays a hole.
    // [CapTop, CapBottom, north visible, south visible]
    const cases = [[true, false, true, false], [false, true, false, true], [true, true, true, true], [false, false, false, false]];
    for (let i = 0; i < cases.length; ++i) {
      const c = cases[i];
      compare(Constants.capSideVisible(c[0], true, true), c[2], "top=" + c[0] + " bottom=" + c[1]);
      compare(Constants.capSideVisible(c[1], true, true), c[3], "top=" + c[0] + " bottom=" + c[1]);
    }
    verify(!Constants.capSideVisible(true, false, true), "open solid draws no cap");
    verify(!Constants.capSideVisible(true, true, false), "no mesh draws no cap");
    verify(!Constants.capSideVisible("true", true, true), "garbage switch is off");
    // The Caps-tab material is the same through the deformed path (globe
    // equirect, lids planar) and on both sides: no shape/side override.
    compare(Constants.capContent(3), Constants.CapTopContent.Background);
    compare(Constants.capContent(3), Constants.CapBottomContent.Background);
    compare(Constants.capContent(2), Constants.CapTopContent.Image);
    compare(Constants.capOpacity(60), 0.6);
    compare(Constants.capGradientType(1), Constants.CapTopGradientType.LinearHorizontal);
    compare(Constants.capImageFit(2), Constants.CapTopImageFit.Stretch);
  }

  function test_cap_paint_falls_back_to_the_sides_own_layers() {
    // [content, imageReady, backgroundImagePainted, backgroundGradientPainted]
    // -> which layer paints. Pure per side: nothing here reads the other cap.
    let plan = Constants.capPaint(Constants.CapTopContent.Color, false, false, false);
    verify(plan.color);
    verify(!plan.image && !plan.gradient);
    // Image with its own ready file paints that file only...
    plan = Constants.capPaint(Constants.CapTopContent.Image, true, false, false);
    verify(plan.image);
    verify(!plan.color && !plan.gradient);
    // ...and an Image side with an empty/broken URL falls back to ITS colour,
    // never to the other side or to the hull background (a ready panorama
    // changes nothing).
    plan = Constants.capPaint(Constants.CapTopContent.Image, false, false, false);
    verify(plan.color);
    verify(!plan.image && !plan.gradient);
    plan = Constants.capPaint(Constants.CapTopContent.Image, false, true, false);
    verify(plan.color);
    verify(!plan.image && !plan.gradient);
    plan = Constants.capPaint(Constants.CapTopContent.Gradient, false, false, false);
    verify(plan.gradient);
    verify(!plan.color && !plan.image);
    // Background (opt-in continuity) is the only content that paints the hull
    // picture; its Video mode has no cap decoder and falls back to the
    // background colour.
    plan = Constants.capPaint(Constants.CapTopContent.Background, false, true, false);
    verify(!plan.color && !plan.gradient && !plan.image);
    plan = Constants.capPaint(Constants.CapTopContent.Background, false, false, true);
    verify(plan.gradient);
    verify(!plan.color && !plan.image);
    plan = Constants.capPaint(Constants.CapTopContent.Background, false, false, false);
    verify(plan.color);
    // An unknown content never leaves the cap transparent: it paints the colour.
    plan = Constants.capPaint(99, true, true, true);
    verify(plan.color);
    verify(!plan.image && !plan.gradient);
  }

  function test_cap_image_and_slice_are_per_side() {
    // Each side resolves ONLY its own key: different keys give different
    // sources and neither can read the other's.
    const top = Constants.capImageSource("file:///tmp/top.png");
    const bottom = Constants.capImageSource("file:///tmp/bottom.png");
    compare(top, "file:///tmp/top.png");
    compare(bottom, "file:///tmp/bottom.png");
    verify(top !== bottom);
    // Remote or traversal values never reach a cap: that side keeps its own
    // colour through capPaint.
    compare(Constants.capImageSource("https://example.com/a.png"), "");
    compare(Constants.capImageSource("../a.png"), "");
    compare(Constants.capImageSource(undefined), "");
    // Globe cap slice: the top cap samples the north band of the TOP image and
    // the bottom cap the south band of the BOTTOM one (different files, own
    // sizes), under the cap mesh's equirect UVs.
    const capHalf = 0.86;
    const topSlice = Constants.capImageSlice(4000, 2000, capHalf, true, true);
    const bottomSlice = Constants.capImageSlice(2000, 1000, capHalf, false, true);
    compare(topSlice.x, 0);
    compare(topSlice.y, 0);
    compare(topSlice.width, 4000);
    fuzzyCompare(topSlice.height, 2000 * capHalf / Math.PI, 1e-6);
    compare(bottomSlice.width, 2000);
    fuzzyCompare(bottomSlice.height, 1000 * capHalf / Math.PI, 1e-6);
    fuzzyCompare(bottomSlice.y, 1000 - 1000 * capHalf / Math.PI, 1e-6);
    // Flat lids map the whole picture through the planar cap UVs: no clip.
    const flat = Constants.capImageSlice(400, 300, 0, true, false);
    compare(flat.x, 0);
    compare(flat.y, 0);
    compare(flat.width, 0);
    compare(flat.height, 0);
    // No decoded size yet -> empty rect (the slice updates on decode).
    compare(Constants.capImageSlice(0, 0, capHalf, true, true).width, 0);
  }

  function test_source_guards_reject_traversal_and_remote() {
    compare(Constants.interiorImageSource("/tmp/%2e%2e/etc/passwd"), "");
    compare(Constants.interiorImageSource("../etc/passwd"), "");
    compare(Constants.interiorImageSource("/tmp/a.png"), "/tmp/a.png");
    compare(Constants.interiorImageSource("https://x/y.png"), "");
    compare(Constants.modelSource("https://x/y.glb"), "");
  }

  function test_low_quality_resolver_and_failure_fallback() {
    // The factory ships HIGH quality: both booleans are real answers, garbage
    // (a hand-edited kwinrc) falls back to the schema default.
    compare(Constants.DEFAULT_LOW_QUALITY, false);
    compare(Constants.lowQuality(false), false);
    compare(Constants.lowQuality(true), true);
    compare(Constants.lowQuality(undefined), false);
    compare(Constants.lowQuality(null), false);
    compare(Constants.lowQuality("garbage"), false);
    compare(Constants.lowQuality(2), false);
    // Requested high + a healthy model -> high.
    compare(Constants.lowQualityEffective(false, false), false);
    // Requested high + a failed .glb (assimp absent, undecodable file) -> low.
    compare(Constants.lowQualityEffective(false, true), true);
    // Requested low never attempts the .glb; the failure flag changes nothing.
    compare(Constants.lowQualityEffective(true, false), true);
    compare(Constants.lowQualityEffective(true, true), true);
    // Unset request + a failure still lands on the sprite/simple variant.
    compare(Constants.lowQualityEffective(undefined, true), true);
    // The flag is stricter than truthiness: only true flips it.
    compare(Constants.lowQualityEffective(false, "true"), false);
    compare(Constants.lowQualityEffective(false, 1), false);
    compare(Constants.lowQualityEffective(false, undefined), false);
    compare(Constants.lowQualityEffective(true, undefined), true);
    // Strict booleans: a string is not the switch (a hand-edited kwinrc);
    // with the factory default false both answers are the same value, so the
    // contract is "non-boolean input never turns the switch ON".
    compare(Constants.lowQuality(0), false);
    compare(Constants.lowQuality("false"), false);
    compare(Constants.lowQuality("true"), false);
  }

  function test_boolean_flag_answers_the_schema_default() {
    // One convention for every Bool entry: a real boolean is the answer...
    compare(Constants.flag(true, false), true);
    compare(Constants.flag(false, true), false);
    compare(Constants.flag(true, true), true);
    compare(Constants.flag(false, false), false);
    // ...anything that is not a real boolean answers the schema default, so a
    // hand-edited kwinrc never flips a switch by accident.
    compare(Constants.flag(undefined, true), true);
    compare(Constants.flag(undefined, false), false);
    compare(Constants.flag(null, true), true);
    compare(Constants.flag(null, false), false);
    compare(Constants.flag("false", true), true);
    compare(Constants.flag("true", false), false);
    compare(Constants.flag(0, true), true);
    compare(Constants.flag(1, false), false);
    compare(Constants.flag(NaN, true), true);
    compare(Constants.flag([], false), false);
    compare(Constants.flag({}, true), true);
    // The fallbacks in use: CursorScreenOnly/BackgroundImageRotate/MouseInverted
    // ship true, DimWhileRotating/DebugOverlay/WindowLayering/AutoRotate false.
    compare(Constants.flag(undefined, Constants.DEFAULT_FLOOR), true);
    compare(Constants.flag(undefined, Constants.DEFAULT_LOW_QUALITY), false);
  }

  function test_facade_exports_all() {
    compare(Constants.pick(1, [0, 1], 0), 1);
    const values = ["isFiniteNumber", "finiteOr", "Background", "BackgroundImageLayout", "BackgroundImageFit", "DEFAULT_IMAGE_FIT", "DEFAULT_DIM_AMOUNT", "DEFAULT_GRADIENT_STOP", "BackgroundGradientType", "BackgroundGradientRotation", "DEFAULT_PANORAMA_PATH", "Shape", "DEFAULT_CUBE_FACE_DISPLACEMENT", "DEFAULT_FACE_OPACITY", "DEFAULT_FACE_ROTATION_OPACITY", "DEFAULT_ROTATION_TRANSPARENCY", "MIN_FACE_OPACITY", "DISTANCE_FACTOR_DEFAULT", "DISTANCE_FACTOR_MIN", "DISTANCE_FACTOR_MAX", "SHEET_AZIMUTH_LIMIT_DEG", "CYLINDER_SEGMENTS", "GLOBE_SEGMENTS_U", "STAR_TENT_DEG", "DEFAULT_STAR_POINT_DEPTH", "STAR_POINT_DEPTH_MIN", "STAR_POINT_DEPTH_MAX", "CAMERA_KEY_STEP_DEG", "CAMERA_ZOOM_STEP", "CAMERA_KEY_HOLD_HZ", "CapBackgroundPaint", "Preset", "DEFAULT_PRESET", "DEFAULT_PRESET_NAME", "USER_PRESET_KEYS", "DEFAULT_AUTO_ROTATE", "DEFAULT_AUTO_ROTATE_DELAY", "DEFAULT_AUTO_ROTATE_SPEED", "CapTopContent", "CapBottomContent", "CapTopGradientType", "CapBottomGradientType", "CapTopImageFit", "CapBottomImageFit", "DEFAULT_CAP_TOP_CONTENT", "DEFAULT_CAP_BOTTOM_CONTENT", "DEFAULT_CAP_TOP_GRADIENT_TYPE", "DEFAULT_CAP_TOP_IMAGE_FIT", "DEFAULT_CAP_OPACITY", "DEFAULT_LOW_QUALITY", "InteriorObject", "ChristmasLightMode", "InteriorSource", "InteriorFrame", "InteriorAnchorX", "InteriorAnchorY", "InteriorOffsetXUnits", "InteriorOffsetYUnits", "InteriorImageFacing", "InteriorSide", "ModelExample", "DEFAULT_INTERIOR_SOURCE", "DEFAULT_MODEL_EXAMPLE", "EXAMPLE_PATHS", "DEFAULT_INTERIOR_OBJECT", "DEFAULT_INTERIOR_FRAME", "DEFAULT_INTERIOR_ANCHOR_X", "DEFAULT_INTERIOR_ANCHOR_Y", "DEFAULT_INTERIOR_OFFSET_UNITS", "OFFSET_UNITS", "DEFAULT_INTERIOR_IMAGE_FACING", "DEFAULT_INTERIOR_SIDE", "INTERIOR_COLOR_DEFAULT", "INTERIOR_FIT", "INTERIOR_PERCENT_LIMIT", "INTERIOR_PIXEL_LIMIT", "MODEL_SCALE_DEFAULT", "MODEL_SCALE_MIN", "MODEL_SCALE_MAX", "DEFAULT_MODEL_CLIP", "MODEL_CLIP_MAX", "DEFAULT_FLOOR", "FLOOR_DISTANCE_DEFAULT", "FLOOR_SIZE_DEFAULT", "FLOOR_IOR_DEFAULT", "FLOOR_OPACITY_DEFAULT", "FLOOR_COLOR_DEFAULT"];
    for (let i = 0; i < values.length; i++)
      verify(Constants[values[i]] !== undefined, values[i]);
    const fns = ["flag", "presetTable", "presetPick", "userPresetName", "parseUserPreset", "resolvePreset", "autoRotateDelay", "autoRotateSpeed", "globeRadius", "pick", "clamp01", "percent01", "hexColorOr", "localSource", "backgroundMode", "backgroundName", "usesEquirectMapping", "imageFit", "dimOpacity", "skyBoxExposure", "gradientStopPosition", "gradientRotationAngle", "gradientVisibleSpan", "gradientStopMargin", "gradientFollows", "capBackgroundPaint", "capBackgroundSource", "shape", "shapeName", "starPointDepth", "drawOnScreen", "faceOpacity", "faceFadeDuration", "distanceFactor", "sheetAzimuthLimit", "normalizeSheetAzimuth", "clampAzimuthRange", "sheetDesktopAt", "flatAzimuthRange", "azimuthRangeFor", "nudgeAzimuth", "stepElevation", "stepZoom", "holdSteps", "cylinderRadius", "finiteFaces", "standingFace", "nextFaceInDirection", "wrapFace", "bandedArrowAzimuth", "ringArrowAzimuth", "arrowAzimuth", "capOpacity", "capContent", "capGradientType", "capImageFit", "capImageSource", "capPaint", "capImageSlice", "capSideVisible", "interiorSource", "modelExample", "examplePath", "interiorObject", "interiorFrame", "interiorAnchorX", "interiorAnchorY", "interiorOffsetUnits", "interiorImageFacing", "interiorSide", "interiorColor", "lowQuality", "lowQualityEffective", "modelScale", "modelClip", "interiorLightAngle", "interiorOffsetPx", "interiorAnchorXOffset", "interiorAnchorYOffset", "interiorZ", "floorDistance", "floorSizePercent", "floorIor", "floorOpacity", "floorStrength", "floorColor", "floorEnabled", "floorReflectWindows", "floorReflectInterior", "backgroundImageSource", "videoSource", "modelSource", "interiorImageSource"];
    for (let i = 0; i < fns.length; i++) {
      compare(typeof Constants[fns[i]], "function", fns[i]);
      let threw = false;
      try {
        Constants[fns[i]]([], [], [], []);
      } catch (e) {
        threw = true;
      }
      verify(!threw, fns[i]);
    }
  }
}
