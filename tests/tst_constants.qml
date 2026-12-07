import QtTest 1.3
import "../package/contents/ui/constants.js" as C

TestCase {
  name: "ConstantsResolvers"
  function test_background_and_gradient_resolvers() {
    compare(C.backgroundMode(null), C.Background.Image);
    compare(C.backgroundMode("1"), C.Background.Image);
    // Color (0) is valid: it must not fall back to the panorama.
    compare(C.backgroundMode(C.Background.Color), C.Background.Color);
    compare(C.backgroundMode(C.Background.Gradient), C.Background.Gradient);
    compare(C.backgroundMode(C.Background.Video), C.Background.Video);
    compare(C.backgroundName(null), "Unknown");
    compare(C.shape(null), 0);
    compare(C.shapeName("1"), "Unknown");
    verify(C.usesEquirectMapping(null, false));
    compare(C.imageFit(null), 0);
    compare(C.imageFit(99), 0);
    compare(C.dimOpacity(true, null), 0.4);
    compare(C.dimOpacity(false, 100), 0);
    compare(C.skyBoxExposure(true, true, null), 0.6);
    compare(C.skyBoxExposure(true, false, 0), 1);
    compare(C.gradientStopPosition(null), 0.5);
    compare(C.gradientStopPosition(150), 1);
    compare(C.gradientRotationAngle(0, 40), 0);
    compare(C.gradientRotationAngle(1, null), 0);
    compare(C.gradientRotationAngle(1, 25), 25);
    compare(C.gradientRotationAngle(2, 25), -25);
    compare(C.gradientVisibleSpan(10, 20, null, true), 10);
    compare(C.gradientVisibleSpan(null, 20, 0, true), 0);
    compare(C.gradientStopMargin(0, 20, 0, true), 0);
    verify(C.gradientFollows(1));
    verify(!C.gradientFollows(0));
  }
  // Multi-monitor gate: the cube opens only on the output captured at
  // activation; an empty capture (no screenAt) draws everywhere, and with the
  // flag off every output draws.
  function test_draw_on_screen() {
    compare(C.drawOnScreen(false, "HDMI-1", "DP-1"), true);
    compare(C.drawOnScreen(true, "HDMI-1", "HDMI-1"), true);
    compare(C.drawOnScreen(true, "HDMI-1", "DP-1"), false);
    compare(C.drawOnScreen(true, "", "DP-1"), true);
    compare(C.drawOnScreen(true, null, "DP-1"), true);
    compare(C.drawOnScreen(true, "HDMI-1", ""), false);
  }

  function test_face_distance_and_azimuth_resolvers() {
    // Installation defaults: 0.75 at rest (25 % transparent, the static
    // desktop shows the interior through it) and 0.5 while turning.
    compare(C.faceOpacity(null, null, false), 0.75);
    compare(C.faceOpacity(null, null, true), 0.5);
    compare(C.faceOpacity(-4, 4, false), 0.1);
    compare(C.faceFadeDuration(null), 120);
    compare(C.faceFadeDuration(2000), 1000);
    compare(C.distanceFactor(null), 1.75);
    compare(C.distanceFactor(-1), 0.5);
    compare(C.distanceFactor(99), 5);
    compare(C.sheetAzimuthLimit(1), 80);
    compare(C.sheetAzimuthLimit(null), 360);
    compare(C.normalizeSheetAzimuth(null), 0);
    compare(C.normalizeSheetAzimuth(540), 180);
    compare(C.clampAzimuthRange(288, null, null), 288);
    compare(C.clampAzimuthRange(288, -80, 80), -72);
    compare(C.sheetDesktopAt(0, 2), 0);
    compare(C.sheetDesktopAt(180, 2), 1);
    compare(C.sheetDesktopAt(0, 3), -1);
    compare(C.flatAzimuthRange(1), [-80, 80]);
    compare(C.flatAzimuthRange(2), [null, null]);
    compare(C.azimuthRangeFor(1, 4, true), [null, null]);
    compare(C.azimuthRangeFor(0, 1, false), [-80, 80]);
  }
  function test_arrow_keys_and_cap_resolvers() {
    compare(C.cylinderRadius(null, 10, 2), 0);
    compare(C.cylinderRadius(4, 10, -2), 4 * 10 / (2 * Math.PI));
    compare(C.cylinderRadius(4, 10, null), 4 * 10 / (2 * Math.PI));
    compare(C.arrowAzimuth(0, 1, 90, null, null, [0, 90, 180]), 90);
    compare(C.arrowAzimuth(0, 1, 90, null, null, [0, 180]), 180);
    compare(C.arrowAzimuth(10, 1, null, null, null, [0, 90]), 10);
    compare(C.capOpacity(null), 0.8);
    compare(C.capOpacity(150), 1);
    compare(C.capContent(null), 0);
    compare(C.capGradientType(99), 0);
    compare(C.capImageFit("1"), 0);
    compare(C.capImageSource(null), "");
  }
  function test_enum_resolvers_pass_every_valid_value() {
    compare(C.capContent(0), 0);
    compare(C.capContent(1), 1);
    compare(C.capContent(2), 2);
    compare(C.capContent(3), 0);
    compare(C.capContent(99), 0);
    compare(C.capContent(null), 0);
    compare(C.imageFit(0), 0);
    compare(C.imageFit(1), 1);
    compare(C.imageFit(2), 2);
    compare(C.imageFit(99), 0);
    compare(C.imageFit(null), 0);
    compare(C.capGradientType(0), 0);
    compare(C.capGradientType(1), 1);
    compare(C.capGradientType(2), 2);
    compare(C.capGradientType(99), 0);
    compare(C.capGradientType(null), 0);
    compare(C.capImageFit(0), 0);
    compare(C.capImageFit(1), 1);
    compare(C.capImageFit(2), 2);
    compare(C.capImageFit(99), 0);
    compare(C.capImageFit(null), 0);
    compare(C.interiorSource(0), 0);
    compare(C.interiorSource(1), 1);
    compare(C.interiorSource(2), 2);
    compare(C.interiorSource(3), 3);
    compare(C.interiorSource(99), 4);
    compare(C.interiorSource(null), 4);
    compare(C.interiorObject(0), 0);
    compare(C.interiorObject(1), 1);
    compare(C.interiorObject(2), 0);
    compare(C.interiorObject(5), 0);
    compare(C.interiorObject(6), 0);
    compare(C.interiorObject(99), 0);
    compare(C.interiorObject(null), 0);
    compare(C.interiorFrame(0), 0);
    compare(C.interiorFrame(1), 1);
    compare(C.interiorFrame(2), 2);
    compare(C.interiorFrame(99), 0);
    compare(C.interiorFrame(null), 0);
    compare(C.interiorAnchorX(0), 0);
    compare(C.interiorAnchorX(1), 1);
    compare(C.interiorAnchorX(2), 2);
    compare(C.interiorAnchorX(99), 0);
    compare(C.interiorAnchorX(null), 0);
    compare(C.interiorAnchorY(0), 0);
    compare(C.interiorAnchorY(1), 1);
    compare(C.interiorAnchorY(2), 2);
    compare(C.interiorAnchorY(99), 0);
    compare(C.interiorAnchorY(null), 0);
    compare(C.interiorOffsetUnits(0), 0);
    compare(C.interiorOffsetUnits(1), 1);
    compare(C.interiorOffsetUnits(99), 0);
    compare(C.interiorOffsetUnits(null), 0);
    compare(C.interiorImageFacing(0), 0);
    compare(C.interiorImageFacing(1), 1);
    compare(C.interiorImageFacing(99), 0);
    compare(C.interiorImageFacing(null), 0);
    compare(C.interiorSide(0), 0);
    compare(C.interiorSide(1), 1);
    compare(C.interiorSide(2), 2);
    compare(C.interiorSide(99), 0);
    compare(C.interiorSide(null), 0);
  }
  function test_interior_resolvers() {
    compare(C.interiorSource(null), 4);
    compare(C.interiorObject(null), 0);
    compare(C.interiorFrame(null), 0);
    compare(C.interiorAnchorX(null), 0);
    compare(C.interiorAnchorY(null), 0);
    compare(C.interiorOffsetUnits(null), 0);
    compare(C.interiorImageFacing(null), 0);
    compare(C.interiorSide(null), 0);
    compare(C.interiorColor(null), "#7fd4ff");
    compare(C.interiorColor("#abc"), "#aabbcc");
    compare(C.interiorColor("#80AABBCC"), "#aabbcc");
    compare(C.interiorColor("garbage"), "#7fd4ff");
    compare(C.modelScale(null), 0.8);
    compare(C.modelScale(0), 0.05);
    compare(C.modelScale(99), 50);
    compare(C.modelClip(null), 0);
    compare(C.modelClip(""), 0);
    compare(C.modelClip("7"), 7);
    compare(C.modelClip(2.6), 3);
    compare(C.modelClip(-1), 0);
    compare(C.modelClip(0), 0);
    compare(C.modelClip(99), 99);
    compare(C.modelClip(1e9), 99);
    compare(C.interiorLightAngle(null, 12, -90, 90), 12);
    compare(C.interiorLightAngle(200, 12, -90, 90), 90);
    compare(C.interiorOffsetPx(null, 1, 100), 0);
    compare(C.interiorOffsetPx(200, 1, 100), 200);
    compare(C.interiorOffsetPx(-600, 1, 100), -500);
    compare(C.interiorOffsetPx(50, 0, 200), 100);
    compare(C.interiorAnchorXOffset(1, 100, 20), -80);
    compare(C.interiorAnchorXOffset(null, 100, 20), 0);
    compare(C.interiorAnchorYOffset(2, 100, 20), 80);
    compare(C.interiorZ(0, true, 10, null, 2), -4);
    compare(C.interiorZ(2, false, 10, 3, 4), 17);
  }
  function test_floor_and_source_resolvers() {
    compare(C.floorDistance(null), 120);
    compare(C.floorDistance(-1), 0);
    compare(C.floorDistance(999), 500);
    compare(C.floorSizePercent(null), 150);
    compare(C.floorIor(null), 1.5);
    compare(C.floorIor(9), 3);
    compare(C.floorOpacity(null), 0);
    compare(C.floorStrength(null), 0);
    compare(C.floorStrength(3), 1);
    compare(C.floorColor(null), "#101418");
    compare(C.backgroundImageSource(null), "");
    compare(C.floorReflectWindows(null), true);
    compare(C.floorReflectWindows(false), false);
    compare(C.floorReflectWindows(true), true);
    compare(C.floorReflectWindows("garbage"), true);
    compare(C.floorReflectInterior(null), true);
    compare(C.floorReflectInterior(false), false);
    compare(C.floorReflectInterior(true), true);
    compare(C.floorReflectInterior(0), true);
    compare(C.videoSource("image://foo"), "");
    compare(C.videoSource("/tmp/clip.webm"), "/tmp/clip.webm");
    compare(C.modelSource("https://example.invalid/a.glb"), "");
    compare(C.interiorImageSource("/tmp/a.png"), "/tmp/a.png");
    compare(C.localSource("../a", ["file"]), "");
    compare(C.localSource("relative", ["file"]), "");
    compare(C.localSource("file:///tmp/a", ["file"]), "file:///tmp/a");
  }
  function test_nan_undefined_and_empty_values_use_safe_contracts() {
    var nan = 0 / 0;
    compare(C.backgroundMode(nan), C.Background.Image);
    compare(C.shape(undefined), 0);
    compare(C.imageFit(""), 0);
    compare(C.gradientStopPosition(nan), 0.5);
    compare(C.distanceFactor(undefined), 1.75);
    compare(C.modelScale(""), 0.8);
    compare(C.modelClip(nan), 0);
    compare(C.modelClip(undefined), 0);
    compare(C.capOpacity(nan), 0.8);
    compare(C.floorDistance(""), 120);
    compare(C.interiorSource(nan), 4);
    compare(C.interiorObject(""), 0);
    compare(C.interiorLightAngle(undefined, 7, -90, 90), 7);
    compare(C.interiorOffsetPx(nan, 0, 100), 0);
    compare(C.floorIor(nan), 1.5);
    compare(C.floorOpacity(undefined), 0);
    compare(C.floorReflectWindows(nan), true);
    compare(C.floorReflectInterior(undefined), true);
    compare(C.floorReflectInterior(""), true);
    compare(C.backgroundImageSource(""), "");
    compare(C.videoSource(undefined), "");
    compare(C.interiorColor(""), "#7fd4ff");
    compare(C.capImageSource(nan), "");
  }
}
