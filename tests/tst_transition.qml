/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/transitions.js" as TransitionEnum
import "../package/contents/ui/domain/common/transition.js" as TransitionMath

TestCase {
  name: "TransitionMath"

  function test_easing_endpoints_and_monotonicity() {
    compare(TransitionMath.easeOutCubic(0), 0);
    compare(TransitionMath.easeOutCubic(1), 1);
    verify(TransitionMath.easeOutCubic(0.5) > 0.5);
    let last = -1;
    for (let i = 0; i <= 10; ++i) {
      const v = TransitionMath.easeOutCubic(i / 10);
      verify(v >= last);
      last = v;
    }
    compare(TransitionMath.easeOutCubic(-5), 0);
    compare(TransitionMath.easeOutCubic(5), 1);
    verify(Number.isFinite(TransitionMath.easeOutCubic(NaN)));
  }

  function test_glide_is_identity_at_one_and_hidden_at_zero() {
    const hidden = TransitionMath.glidePose(0, 1600, 900);
    compare(hidden.x, 0);
    verify(hidden.y < 0);
    verify(hidden.scale < 1);
    compare(hidden.opacity, 0);
    const open = TransitionMath.glidePose(1, 1600, 900);
    compare(open.x, 0);
    compare(open.y, 0);
    compare(open.scale, 1);
    compare(open.opacity, 1);
    const mid = TransitionMath.glidePose(0.5, 1600, 900);
    verify(mid.opacity > 0 && mid.opacity < 1);
    verify(mid.scale > hidden.scale && mid.scale < 1);
    // Garbage viewport keeps finite numbers; garbage progress falls back to 0.
    const bad = TransitionMath.glidePose(NaN, "x", null);
    verify(Number.isFinite(bad.x) && Number.isFinite(bad.y) && Number.isFinite(bad.scale));
    compare(bad.opacity, 0);
  }

  function test_slide_is_identity_at_one_and_hidden_at_zero() {
    const hidden = TransitionMath.slidePose(0, 1600, 900);
    compare(hidden.x, -1600);
    compare(hidden.y, 900 * 0.08);
    compare(hidden.opacity, 0);
    compare(hidden.scale, 0.94);
    const open = TransitionMath.slidePose(1, 1600, 900);
    compare(open.x, 0);
    compare(open.y, 0);
    compare(open.scale, 1);
    compare(open.opacity, 1);
    const mid = TransitionMath.slidePose(0.5, 1600, 900);
    verify(mid.x < 0 && mid.x > hidden.x);
    verify(mid.opacity > 0 && mid.opacity < 1);
    verify(mid.scale > hidden.scale && mid.scale < 1);
    // Garbage progress/viewport stays finite and safe.
    const bad = TransitionMath.slidePose(NaN, "x", null);
    verify(Number.isFinite(bad.x) && Number.isFinite(bad.y));
    verify(Number.isFinite(bad.scale) && Number.isFinite(bad.opacity));
    compare(bad.x, 0);
    compare(bad.opacity, 0);
  }

  function test_zoom_scales_from_point_two_to_one() {
    const hidden = TransitionMath.zoomPose(0);
    compare(hidden.scale, 0.2);
    compare(hidden.opacity, 0);
    const open = TransitionMath.zoomPose(1);
    compare(open.scale, 1);
    compare(open.opacity, 1);
    const mid = TransitionMath.zoomPose(0.5);
    verify(mid.scale > 0.2 && mid.scale < 1);
    verify(mid.opacity > 0 && mid.opacity < 1);
    const bad = TransitionMath.zoomPose(undefined);
    verify(Number.isFinite(bad.scale) && Number.isFinite(bad.opacity));
    compare(bad.scale, 0.2);
    compare(bad.opacity, 0);
  }

  function test_fold_is_identity_at_one_and_keeps_yaw() {
    const open = TransitionMath.foldFacePose(1, 4, 1, 900);
    compare(open.pitchDeg, 0);
    compare(open.offsetZ, 0);
    compare(open.yawDeg, 0);
    for (let i = 0; i < 8; ++i) {
      const p = TransitionMath.foldFacePose(i, 8, 0, 900);
      compare(p.yawDeg, 0);
      verify(Math.abs(p.pitchDeg) > 0 && Math.abs(p.pitchDeg) <= TransitionMath.FOLD_MAX_DEG);
      verify(p.offsetZ > 0 && p.offsetZ <= 900 * TransitionMath.FOLD_OUTSET_RATIO + 1e-9);
    }
    const mid = TransitionMath.foldFacePose(0, 4, 0.5, 600);
    verify(mid.pitchDeg > 0 && mid.pitchDeg < TransitionMath.FOLD_MAX_DEG);
    verify(TransitionMath.foldAvailable(0, 4));
    verify(!TransitionMath.foldAvailable(-1, 4));
    verify(!TransitionMath.foldAvailable(4, 4));
    verify(!TransitionMath.foldAvailable(0, 0));
    // Garbage input still answers finite values.
    const bad = TransitionMath.foldFacePose(NaN, "x", null, "y");
    verify(Number.isFinite(bad.pitchDeg) && Number.isFinite(bad.offsetZ) && Number.isFinite(bad.yawDeg));
  }

  function test_transition_opacity_and_prop_visibility() {
    const T = TransitionEnum.Transition;
    // Glide, Slide and Zoom fade the whole solid; Fold, Burn and None keep it
    // opaque.
    compare(TransitionMath.transitionOpacityFor(T.Glide, 0), 0);
    compare(TransitionMath.transitionOpacityFor(T.Glide, 1), 1);
    const midOpacity = TransitionMath.transitionOpacityFor(T.Glide, 0.5);
    verify(midOpacity > 0 && midOpacity < 1);
    compare(TransitionMath.transitionOpacityFor(T.Slide, 0), 0);
    compare(TransitionMath.transitionOpacityFor(T.Slide, 1), 1);
    const midSlideOpacity = TransitionMath.transitionOpacityFor(T.Slide, 0.5);
    verify(midSlideOpacity > 0 && midSlideOpacity < 1);
    compare(TransitionMath.transitionOpacityFor(T.Zoom, 0), 0);
    compare(TransitionMath.transitionOpacityFor(T.Zoom, 1), 1);
    const midZoomOpacity = TransitionMath.transitionOpacityFor(T.Zoom, 0.5);
    verify(midZoomOpacity > 0 && midZoomOpacity < 1);
    compare(TransitionMath.transitionOpacityFor(T.Fold, 0), 1);
    compare(TransitionMath.transitionOpacityFor(T.Burn, 0), 1);
    compare(TransitionMath.transitionOpacityFor(T.None, 0), 1);

    // None/Glide/Slide/Zoom keep caps/floor/mirror/interior; Fold/Burn hide
    // them below progress 0.999.
    compare(TransitionMath.propsHidden(T.None, 0, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Glide, 0, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Slide, 0, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Zoom, 0, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Fold, 0, 0, 0, false), true);
    compare(TransitionMath.propsHidden(T.Fold, 0.5, 0, 0, false), true);
    compare(TransitionMath.propsHidden(T.Fold, 1, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Burn, 0, 0, 0, false), true);
    compare(TransitionMath.propsHidden(T.Burn, 0.999, 0, 0, false), false);
    compare(TransitionMath.propsHidden(T.Burn, 1, 0, 0, false), false);
    // Unfold and Expo hide props whatever the transition mode is.
    compare(TransitionMath.propsHidden(T.None, 1, 0.002, 0, false), true);
    compare(TransitionMath.propsHidden(T.None, 1, 1, 0, false), true);
    compare(TransitionMath.propsHidden(T.None, 1, 0, 0, true), true);
    compare(TransitionMath.propsHidden(T.None, 1, 0, 0.002, false), true);

    // Layers ride faces in Fold, step out in Burn/Unfold/Expo.
    compare(TransitionMath.layersHidden(T.Fold, 0, 0, 0, false), false);
    compare(TransitionMath.layersHidden(T.Slide, 0, 0, 0, false), false);
    compare(TransitionMath.layersHidden(T.Zoom, 0, 0, 0, false), false);
    compare(TransitionMath.layersHidden(T.Burn, 0, 0, 0, false), true);
    compare(TransitionMath.layersHidden(T.Burn, 1, 0, 0, false), false);
    compare(TransitionMath.layersHidden(T.None, 1, 0.002, 0, false), true);
    compare(TransitionMath.layersHidden(T.None, 1, 0, 0, true), true);
    compare(TransitionMath.layersHidden(T.None, 1, 0, 0.002, false), true);

    // Unfold/Expo flatten curved meshes to the planar grid.
    compare(TransitionMath.gridFlat(0, 0, false), false);
    compare(TransitionMath.gridFlat(0.002, 0, false), true);
    compare(TransitionMath.gridFlat(0, 0.002, false), true);
    compare(TransitionMath.gridFlat(0, 0, true), true);
    // Garbage still answers real booleans.
    compare(typeof TransitionMath.propsHidden(undefined, null, NaN, undefined, 0), "boolean");
    compare(typeof TransitionMath.layersHidden(undefined, null, NaN, undefined, 0), "boolean");
    compare(typeof TransitionMath.gridFlat(undefined, NaN, 0), "boolean");
  }
}
