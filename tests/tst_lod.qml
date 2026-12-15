/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/lod.js" as Lod

TestCase {
  name: "Lod"

  function test_level_stays_zero_at_rest_default() {
    compare(Lod.lodLevelFor(4, false, false), 0);
    compare(Lod.lodLevelFor(1, false, false), 0);
    compare(Lod.grabScaleFor(0.5, 0), 0.5);
    compare(Lod.grabScaleFor(0.5, 1), 0.4);
    compare(Lod.grabScaleFor(0.5, 2), 0.25);
    compare(Lod.grabScaleFor(0.25, 2), 0.125);
  }

  function test_level_adds_for_moving_lowQuality_and_far() {
    compare(Lod.lodLevelFor(4, true, false), 1);
    compare(Lod.lodLevelFor(4, false, true), 1);
    compare(Lod.lodLevelFor(7, false, false), 1);
    compare(Lod.lodLevelFor(7, true, true), 2);
    // Garbage never yields NaN or a level outside 0..2.
    compare(Lod.lodLevelFor(NaN, "x", true), 1);
    compare(Lod.grabScaleFor(NaN, NaN), 1);
    compare(Lod.grabScaleFor(-3, 9), 0.125);
  }

  function test_snow_count_scales_with_area_and_low_quality() {
    compare(Lod.snowCountFor(120, 1920, 1080, false), 120);
    compare(Lod.snowCountFor(120, 1920, 1080, true), 60);
    const small = Lod.snowCountFor(120, 640, 360, false);
    verify(small >= 1 && small < 120);
    compare(Lod.snowCountFor(0, 1920, 1080, false), 0);
    compare(Lod.snowCountFor(9999, 1920, 1080, false), 400);
    compare(Lod.snowCountFor(120, 0, 0, false), 120);
    verify(Number.isFinite(Lod.snowCountFor("bad", NaN, -5, true)));
    // Degenerate dimensions still answer a usable count.
    verify(Lod.snowCountFor(120, -5, NaN, false) >= 1);
  }

  function test_labels_hide_far_and_fade_alpha() {
    compare(Lod.labelVisibleFor(true, 4, false), true);
    compare(Lod.labelVisibleFor(false, 4, false), false);
    compare(Lod.labelVisibleFor(true, 9, false), false);
    compare(Lod.labelVisibleFor(true, 7, true), false);
    compare(Lod.labelVisibleFor(true, 7, false), true);
    compare(Lod.labelAlphaFor(1, 4, false), 1);
    compare(Lod.labelAlphaFor(1, 8, false), 0);
    verify(Lod.labelAlphaFor(1, 6.5, false) > 0 && Lod.labelAlphaFor(1, 6.5, false) < 1);
    verify(Lod.labelAlphaFor(1, 6.5, true) < Lod.labelAlphaFor(1, 6.5, false));
    fuzzyCompare(Lod.labelAlphaFor(NaN, "x", true), 0.8, 1e-9);
  }

  function test_layer_faces_integrate_budget_distance_and_low_quality() {
    compare(Lod.layerFacesFor(0, 4, 1, 2, false), [0, 1, 3]);
    compare(Lod.layerFacesFor(0, 4, 0, 2, false), [0, 1, 2, 3]);
    compare(Lod.layerFacesFor(-1, 4, 1, 2, false), []);
    compare(Lod.layerFacesFor(0, 4, 1, 6, false), []);
    compare(Lod.layerFacesFor(0, 4, 1, 1, true), [0, 1, 3]);
    compare(Lod.layerFacesFor(0, 4, 3, 1, true), [0, 1, 3]);
    compare(Lod.layerFacesFor(0, 0, 1, 1, false), []);
    verify(Array.isArray(Lod.layerFacesFor(NaN, 3, NaN, NaN, false)));
  }

  function test_wobble_lod_turns_off_far_and_low_quality() {
    // Default rest ratio 1 keeps wobble on when requested.
    compare(Lod.wobbleActiveFor(false, 1, false), false);
    compare(Lod.wobbleActiveFor(true, 1, false), true);
    compare(Lod.wobbleActiveFor(true, 4, false), true);
    compare(Lod.wobbleActiveFor(true, 6, false), false);
    compare(Lod.wobbleActiveFor(true, 1, true), false);
    compare(Lod.wobbleActiveFor("true", 1, false), false);
    compare(Lod.wobbleActiveFor(true, NaN, false), true);
    compare(Lod.wobbleActiveFor(true, NaN, true), false);
  }

  function test_water_quality_respects_requested_and_distance() {
    compare(Lod.waterQualityFor(1, 0, false), 0);
    compare(Lod.waterQualityFor(1, 2, true), 2);
    compare(Lod.waterQualityFor(1, 1, false), 1);
    compare(Lod.waterQualityFor(7, 1, false), 0);
    compare(Lod.waterQualityFor(3, 1, true), 0);
    compare(Lod.waterQualityFor(1, 1, true), 1);
    compare(Lod.waterQualityFor(NaN, 99, false), 2);
    compare(Lod.waterQualityFor(NaN, "junk", false), 1);
  }
}
