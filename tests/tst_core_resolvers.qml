/* SPDX-License-Identifier: CC0-1.0 */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "CoreResolvers"

  function test_background_shape_opacity_and_distance() {
    compare(Constants.backgroundMode(99), Constants.Background.Image);
    compare(Constants.backgroundMode(Constants.Background.Color), Constants.Background.Color);
    compare(Constants.shape(99), Constants.Shape.Polygon);
    compare(Constants.faceOpacity(-2, 0.8, false), 0.1);
    compare(Constants.faceOpacity(4, 2, false), 1);
    compare(Constants.faceOpacity(null, 0.4, true), 0.4);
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
    compare(Constants.azimuthRangeFor(Constants.Shape.Polygon, 1, false), [-80, 80]);
  }

  function test_interior_caps_and_floor_are_clamped() {
    compare(Constants.interiorOffsetPx(200, Constants.InteriorOffsetXUnits.Percent, 50), 50);
    compare(Constants.interiorOffsetPx(-200, Constants.InteriorOffsetXUnits.Percent, 50), -50);
    compare(Constants.interiorOffsetPx(999, Constants.InteriorOffsetXUnits.Pixels, 50), 500);
    compare(Constants.interiorOffsetPx(null, Constants.InteriorOffsetXUnits.Pixels, 50), 0);
    compare(Constants.capOpacity(50), 0.5);
    compare(Constants.capOpacity(undefined), 0.8);
    compare(Constants.floorIor(99), 3);
    compare(Constants.floorIor(undefined), 1.5);
    compare(Constants.floorStrength(1), 0);
    compare(Constants.floorStrength(3), 1);
  }

  function test_source_guards_reject_traversal_and_remote() {
    compare(Constants.interiorImageSource("/tmp/%2e%2e/etc/passwd"), "");
    compare(Constants.interiorImageSource("../etc/passwd"), "");
    compare(Constants.interiorImageSource("/tmp/a.png"), "/tmp/a.png");
    compare(Constants.interiorImageSource("https://x/y.png"), "");
    compare(Constants.modelSource("https://x/y.glb"), "");
  }

  function test_facade_exports_all() {
    compare(Constants.pick(1, [0, 1], 0), 1);
    const values = ["isFiniteNumber", "finiteOr", "Background", "BackgroundImageLayout", "BackgroundImageFit", "DEFAULT_IMAGE_FIT", "DEFAULT_DIM_AMOUNT", "DEFAULT_GRADIENT_STOP", "BackgroundGradientType", "BackgroundGradientRotation", "DEFAULT_PANORAMA_PATH", "Shape", "DEFAULT_CUBE_FACE_DISPLACEMENT", "DEFAULT_FACE_OPACITY", "DEFAULT_FACE_ROTATION_OPACITY", "MIN_FACE_OPACITY", "DISTANCE_FACTOR_DEFAULT", "DISTANCE_FACTOR_MIN", "DISTANCE_FACTOR_MAX", "SHEET_AZIMUTH_LIMIT_DEG", "CYLINDER_SEGMENTS", "CapTopContent", "CapBottomContent", "CapTopGradientType", "CapBottomGradientType", "CapTopImageFit", "CapBottomImageFit", "DEFAULT_CAP_TOP_CONTENT", "DEFAULT_CAP_TOP_GRADIENT_TYPE", "DEFAULT_CAP_TOP_IMAGE_FIT", "DEFAULT_CAP_OPACITY", "DEFAULT_LOW_QUALITY", "InteriorObject", "ChristmasLightMode", "InteriorSource", "InteriorFrame", "InteriorAnchorX", "InteriorAnchorY", "InteriorOffsetXUnits", "InteriorOffsetYUnits", "InteriorImageFacing", "InteriorSide", "ModelExample", "DEFAULT_INTERIOR_SOURCE", "DEFAULT_MODEL_EXAMPLE", "EXAMPLE_PATHS", "DEFAULT_INTERIOR_OBJECT", "DEFAULT_INTERIOR_FRAME", "DEFAULT_INTERIOR_ANCHOR_X", "DEFAULT_INTERIOR_ANCHOR_Y", "DEFAULT_INTERIOR_OFFSET_UNITS", "OFFSET_UNITS", "DEFAULT_INTERIOR_IMAGE_FACING", "DEFAULT_INTERIOR_SIDE", "INTERIOR_COLOR_DEFAULT", "INTERIOR_FIT", "INTERIOR_PERCENT_LIMIT", "INTERIOR_PIXEL_LIMIT", "MODEL_SCALE_DEFAULT", "MODEL_SCALE_MIN", "MODEL_SCALE_MAX", "DEFAULT_MODEL_CLIP", "MODEL_CLIP_MAX", "DEFAULT_FLOOR", "FLOOR_DISTANCE_DEFAULT", "FLOOR_SIZE_DEFAULT", "FLOOR_IOR_DEFAULT", "FLOOR_OPACITY_DEFAULT", "FLOOR_COLOR_DEFAULT"];
    for (let i = 0; i < values.length; i++)
      verify(Constants[values[i]] !== undefined, values[i]);
    const fns = ["pick", "clamp01", "percent01", "hexColorOr", "localSource", "backgroundMode", "backgroundName", "usesEquirectMapping", "imageFit", "dimOpacity", "skyBoxExposure", "gradientStopPosition", "gradientRotationAngle", "gradientVisibleSpan", "gradientStopMargin", "gradientFollows", "shape", "shapeName", "drawOnScreen", "faceOpacity", "faceFadeDuration", "distanceFactor", "sheetAzimuthLimit", "normalizeSheetAzimuth", "clampAzimuthRange", "sheetDesktopAt", "flatAzimuthRange", "azimuthRangeFor", "cylinderRadius", "finiteFaces", "standingFace", "nextFaceInDirection", "wrapFace", "bandedArrowAzimuth", "ringArrowAzimuth", "arrowAzimuth", "capOpacity", "capContent", "capGradientType", "capImageFit", "capImageSource", "interiorSource", "modelExample", "examplePath", "interiorObject", "interiorFrame", "interiorAnchorX", "interiorAnchorY", "interiorOffsetUnits", "interiorImageFacing", "interiorSide", "interiorColor", "modelScale", "modelClip", "interiorLightAngle", "interiorOffsetPx", "interiorAnchorXOffset", "interiorAnchorYOffset", "interiorZ", "floorDistance", "floorSizePercent", "floorIor", "floorOpacity", "floorStrength", "floorColor", "floorEnabled", "floorReflectWindows", "floorReflectInterior", "backgroundImageSource", "videoSource", "modelSource", "interiorImageSource"];
    for (let i = 0; i < fns.length; i++) {
      compare(typeof Constants[fns[i]], "function", fns[i]);
      let threw = false;
      try { Constants[fns[i]]([], [], [], []); } catch (e) { threw = true; }
      verify(!threw, fns[i]);
    }
  }
}
