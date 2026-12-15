/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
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

  function test_transition_enum_and_window_flags() {
    compare(Constants.Transition.None, 0);
    compare(Constants.Transition.Glide, 1);
    compare(Constants.Transition.Fold, 2);
    compare(Constants.Transition.Burn, 3);
    compare(Constants.Transition.Slide, 4);
    compare(Constants.Transition.Zoom, 5);
    compare(Constants.DEFAULT_TRANSITION, Constants.Transition.Glide);
    compare(Constants.DEFAULT_FISHEYE, false);
    compare(Constants.FISHEYE_BASE_FOV_DEG, 60);
    compare(Constants.FISHEYE_FOV_DEG, 78);
    compare(Constants.DEFAULT_WINDOW_WOBBLE, false);
    compare(Constants.DEFAULT_WINDOW_DRAG_MOVE, false);
    compare(Constants.transition(undefined), Constants.Transition.Glide);
    compare(Constants.transition(null), Constants.Transition.Glide);
    compare(Constants.transition(99), Constants.Transition.Glide);
    compare(Constants.transition("2"), Constants.Transition.Glide);
    compare(Constants.transition(0), Constants.Transition.None);
    compare(Constants.transition(2), Constants.Transition.Fold);
    compare(Constants.transition(3), Constants.Transition.Burn);
    compare(Constants.transition(4), Constants.Transition.Slide);
    compare(Constants.transition(5), Constants.Transition.Zoom);
    compare(Constants.transition(6), Constants.Transition.Glide);
    compare(Constants.flag(undefined, Constants.DEFAULT_WINDOW_WOBBLE), false);
    compare(Constants.flag(true, Constants.DEFAULT_WINDOW_WOBBLE), true);
    compare(Constants.flag(undefined, Constants.DEFAULT_WINDOW_DRAG_MOVE), false);
    // Fisheye Bool resolver convention: only a real boolean passes.
    compare(Constants.flag(undefined, Constants.DEFAULT_FISHEYE), false);
    compare(Constants.flag(true, Constants.DEFAULT_FISHEYE), true);
    compare(Constants.flag("true", Constants.DEFAULT_FISHEYE), false);
  }

  function test_desktop_label_resolvers() {
    compare(Constants.DesktopLabelPosition.Top, 0);
    compare(Constants.DesktopLabelPosition.Center, 1);
    compare(Constants.DesktopLabelPosition.Bottom, 2);
    compare(Constants.DEFAULT_DESKTOP_LABEL_POSITION, Constants.DesktopLabelPosition.Top);
    compare(Constants.desktopLabelPosition(undefined), Constants.DesktopLabelPosition.Top);
    compare(Constants.desktopLabelPosition(99), Constants.DesktopLabelPosition.Top);
    compare(Constants.desktopLabelPosition("1"), Constants.DesktopLabelPosition.Top);
    compare(Constants.desktopLabelPosition(1), Constants.DesktopLabelPosition.Center);
    compare(Constants.desktopLabelPosition(2), Constants.DesktopLabelPosition.Bottom);
    compare(Constants.DEFAULT_DESKTOP_LABEL_SIZE, 100);
    compare(Constants.desktopLabelSize(undefined), 100);
    compare(Constants.desktopLabelSize(NaN), 100);
    compare(Constants.desktopLabelSize(10), 50);
    compare(Constants.desktopLabelSize(999), 300);
    compare(Constants.desktopLabelSize(150.9), 150);
    compare(Constants.desktopLabelSize("80"), 80);
    compare(Constants.DEFAULT_DESKTOP_LABEL_OPACITY, 100);
    compare(Constants.desktopLabelOpacity(undefined), 100);
    compare(Constants.desktopLabelOpacity(NaN), 100);
    compare(Constants.desktopLabelOpacity(-3), 0);
    compare(Constants.desktopLabelOpacity(999), 100);
    compare(Constants.desktopLabelOpacity(42.9), 42);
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

  function test_source_guards_reject_traversal_and_remote() {
    compare(Constants.interiorImageSource("/images/%2e%2e/etc/passwd"), "");
    compare(Constants.interiorImageSource("../etc/passwd"), "");
    compare(Constants.interiorImageSource("/images/a.png"), "/images/a.png");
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

  function test_background_spin_and_snow_overlay_amount_resolvers() {
    // BackgroundSpin: factory 0.15, range 0..5; 0 is a real static value.
    fuzzyCompare(Constants.backgroundSpin(undefined), 0.15, 1e-9);
    fuzzyCompare(Constants.backgroundSpin(null), 0.15, 1e-9);
    fuzzyCompare(Constants.backgroundSpin(NaN), 0.15, 1e-9);
    fuzzyCompare(Constants.backgroundSpin("garbage"), 0.15, 1e-9);
    fuzzyCompare(Constants.backgroundSpin(0), 0, 1e-9);
    fuzzyCompare(Constants.backgroundSpin(-2), 0, 1e-9);
    fuzzyCompare(Constants.backgroundSpin(9), 5, 1e-9);
    fuzzyCompare(Constants.backgroundSpin("2.5"), 2.5, 1e-9);
    // SnowOverlayAmount: factory 120, range 16..400, rounded.
    compare(Constants.snowOverlayAmount(undefined), 120);
    compare(Constants.snowOverlayAmount(null), 120);
    compare(Constants.snowOverlayAmount(NaN), 120);
    compare(Constants.snowOverlayAmount("garbage"), 120);
    compare(Constants.snowOverlayAmount(-5), 16);
    compare(Constants.snowOverlayAmount(999), 400);
    compare(Constants.snowOverlayAmount(42.9), 43);
    compare(Constants.snowOverlayAmount("80.4"), 80);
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
    const values = ["isFiniteNumber", "finiteOr", "Background", "BackgroundImageLayout", "BackgroundImageFit", "DEFAULT_IMAGE_FIT", "DEFAULT_DIM_AMOUNT", "DEFAULT_BACKGROUND_SPIN", "DEFAULT_SNOW_OVERLAY", "DEFAULT_SNOW_OVERLAY_AMOUNT", "SNOW_OVERLAY_AMOUNT_MIN", "SNOW_OVERLAY_AMOUNT_MAX", "DEFAULT_GRADIENT_STOP", "BackgroundGradientType", "BackgroundGradientRotation", "DEFAULT_PANORAMA_PATH", "Shape", "DEFAULT_CUBE_FACE_DISPLACEMENT", "DEFAULT_FACE_OPACITY", "DEFAULT_FACE_ROTATION_OPACITY", "DEFAULT_ROTATION_TRANSPARENCY", "MIN_FACE_OPACITY", "DISTANCE_FACTOR_DEFAULT", "DISTANCE_FACTOR_MIN", "DISTANCE_FACTOR_MAX", "SHEET_AZIMUTH_LIMIT_DEG", "CYLINDER_SEGMENTS", "GLOBE_SEGMENTS_U", "STAR_TENT_DEG", "DEFAULT_STAR_POINT_DEPTH", "STAR_POINT_DEPTH_MIN", "STAR_POINT_DEPTH_MAX", "CAMERA_KEY_STEP_DEG", "CAMERA_ZOOM_STEP", "CAMERA_KEY_HOLD_HZ", "CapBackgroundPaint", "Preset", "DEFAULT_PRESET", "DEFAULT_PRESET_NAME", "USER_PRESET_KEYS", "DEFAULT_AUTO_ROTATE", "DEFAULT_AUTO_ROTATE_DELAY", "DEFAULT_AUTO_ROTATE_SPEED", "DEFAULT_FISHEYE", "FISHEYE_BASE_FOV_DEG", "FISHEYE_FOV_DEG", "USER_PRESET_REQUIRED_KEYS", "USER_PRESET_OPTIONAL_KEYS", "USER_PRESET_NUMBERS", "USER_PRESET_BOOLS", "USER_PRESET_OPTIONAL_NUMBERS", "USER_PRESET_OPTIONAL_BOOLS", "CapTopContent", "CapBottomContent", "CapTopGradientType", "CapBottomGradientType", "CapTopImageFit", "CapBottomImageFit", "Transition", "DEFAULT_TRANSITION", "DEFAULT_WINDOW_WOBBLE", "DEFAULT_WINDOW_DRAG_MOVE", "DEFAULT_CAP_TOP_CONTENT", "DEFAULT_CAP_BOTTOM_CONTENT", "DEFAULT_CAP_TOP_GRADIENT_TYPE", "DEFAULT_CAP_TOP_IMAGE_FIT", "DEFAULT_CAP_OPACITY", "DEFAULT_LOW_QUALITY", "InteriorObject", "ChristmasLightMode", "InteriorSource", "InteriorFrame", "InteriorAnchorX", "InteriorAnchorY", "InteriorOffsetXUnits", "InteriorOffsetYUnits", "InteriorImageFacing", "InteriorSide", "ModelExample", "DEFAULT_INTERIOR_SOURCE", "DEFAULT_MODEL_EXAMPLE", "EXAMPLE_PATHS", "DEFAULT_INTERIOR_OBJECT", "DEFAULT_INTERIOR_FRAME", "DEFAULT_INTERIOR_ANCHOR_X", "DEFAULT_INTERIOR_ANCHOR_Y", "DEFAULT_INTERIOR_OFFSET_UNITS", "OFFSET_UNITS", "DEFAULT_INTERIOR_IMAGE_FACING", "DEFAULT_INTERIOR_SIDE", "INTERIOR_COLOR_DEFAULT", "INTERIOR_FIT", "INTERIOR_PERCENT_LIMIT", "INTERIOR_PIXEL_LIMIT", "MODEL_SCALE_DEFAULT", "MODEL_SCALE_MIN", "MODEL_SCALE_MAX", "DEFAULT_MODEL_CLIP", "MODEL_CLIP_MAX", "DEFAULT_FLOOR", "FLOOR_DISTANCE_DEFAULT", "FLOOR_SIZE_DEFAULT", "FLOOR_IOR_DEFAULT", "FLOOR_OPACITY_DEFAULT", "FLOOR_COLOR_DEFAULT"];
    for (let i = 0; i < values.length; i++)
      verify(Constants[values[i]] !== undefined, values[i]);
    const fns = ["flag", "presetTable", "presetPick", "userPresetName", "parseUserPreset", "resolvePreset", "backgroundSpin", "snowOverlayAmount", "autoRotateDelay", "autoRotateSpeed", "globeRadius", "pick", "clamp01", "percent01", "hexColorOr", "localSource", "backgroundMode", "backgroundName", "usesEquirectMapping", "imageFit", "dimOpacity", "skyBoxExposure", "gradientStopPosition", "gradientRotationAngle", "gradientVisibleSpan", "gradientStopMargin", "gradientFollows", "capBackgroundPaint", "capBackgroundSource", "shape", "shapeName", "starPointDepth", "drawOnScreen", "faceOpacity", "faceFadeDuration", "distanceFactor", "sheetAzimuthLimit", "normalizeSheetAzimuth", "clampAzimuthRange", "sheetDesktopAt", "flatAzimuthRange", "azimuthRangeFor", "nudgeAzimuth", "stepElevation", "stepZoom", "holdSteps", "cylinderRadius", "finiteFaces", "standingFace", "nextFaceInDirection", "wrapFace", "bandedArrowAzimuth", "ringArrowAzimuth", "arrowAzimuth", "capOpacity", "capContent", "capGradientType", "capImageFit", "capImageSource", "capPaint", "capImageSlice", "capSideVisible", "interiorSource", "modelExample", "examplePath", "interiorObject", "interiorFrame", "interiorAnchorX", "interiorAnchorY", "interiorOffsetUnits", "interiorImageFacing", "interiorSide", "interiorColor", "lowQuality", "lowQualityEffective", "modelScale", "modelClip", "interiorLightAngle", "interiorOffsetPx", "interiorAnchorXOffset", "interiorAnchorYOffset", "interiorZ", "floorDistance", "floorSizePercent", "floorIor", "floorOpacity", "floorStrength", "floorColor", "floorEnabled", "floorReflectWindows", "floorReflectInterior", "backgroundImageSource", "videoSource", "modelSource", "interiorImageSource", "transition"];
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
