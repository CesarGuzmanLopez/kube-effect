/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "CoreResolversCaps"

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
    const top = Constants.capImageSource("file:///images/top.png");
    const bottom = Constants.capImageSource("file:///images/bottom.png");
    compare(top, "file:///images/top.png");
    compare(bottom, "file:///images/bottom.png");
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
}
