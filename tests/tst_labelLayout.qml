/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/labelLayout.js" as LabelLayout

TestCase {
  name: "LabelLayout"

  function test_default_top_is_identical_to_legacy() {
    const out = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, 0);
    // Legacy formula: height clamp(108, 18, 72) = 72; width
    // max(144, min(1056, 576)) = 576; y = 540 - 36 - 37.8 = 466.2.
    compare(out.height, 72);
    compare(out.width, 576);
    fuzzyCompare(out.y, 466.2, 1e-9);
    fuzzyCompare(out.depthOffset, 2.4, 1e-9);
    compare(out.fontPixelSize, 43);
    compare(out.position, 0);
    // Undefined/garbage arguments behave like the defaults (no NaN).
    const same = LabelLayout.labelLayout({ width: 1920, height: 1080 }, undefined, 99);
    compare(same.height, out.height);
    compare(same.width, out.width);
    fuzzyCompare(same.y, out.y, 1e-9);
    compare(same.fontPixelSize, out.fontPixelSize);
    compare(same.position, 0);
  }

  function test_positions_center_and_bottom() {
    const top = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, 0);
    const center = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, 1);
    const bottom = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, 2);
    compare(center.y, 0);
    fuzzyCompare(bottom.y, -top.y, 1e-9);
    compare(center.height, top.height);
    compare(bottom.width, top.width);
    // Invalid position falls back to Top.
    fuzzyCompare(LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, -1).y, top.y, 1e-9);
    fuzzyCompare(LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, "1").y, top.y, 1e-9);
  }

  function test_size_scales_with_limits_and_face() {
    const base = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 100, 0);
    const half = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 50, 0);
    fuzzyCompare(half.height, base.height * 0.5, 1e-9);
    compare(half.fontPixelSize, 22);
    const big = LabelLayout.labelLayout({ width: 1920, height: 1080 }, 300, 0);
    fuzzyCompare(big.height, base.height * 3, 1e-9);
    // Width caps at 55 % of the face.
    fuzzyCompare(big.width, 1920 * 0.55, 1e-9);
    compare(big.fontPixelSize, 130);
    // Garbage/clamped size percent.
    compare(LabelLayout.labelLayout({ width: 1920, height: 1080 }, 1, 0).height, half.height);
    compare(LabelLayout.labelLayout({ width: 1920, height: 1080 }, 999, 0).height, big.height);
    compare(LabelLayout.labelLayout({ width: 1920, height: 1080 }, NaN, 0).height, base.height);
    // Small face: height never exceeds half the face, font stays readable.
    const small = LabelLayout.labelLayout({ width: 300, height: 80 }, 300, 2);
    verify(small.height <= 40 + 1e-9);
    verify(small.fontPixelSize >= 10);
    verify(Number.isFinite(small.width) && Number.isFinite(small.y));
    const tiny = LabelLayout.labelLayout({ width: 100, height: 100 }, 50, 0);
    verify(tiny.fontPixelSize >= 10);
    // Sizes and positions reuse camera.js constants/resolvers.
    compare(LabelLayout.SIZE_MIN, 50);
    compare(LabelLayout.SIZE_MAX, 300);
    compare(LabelLayout.SIZE_DEFAULT, 100);
    compare(LabelLayout.clampSizePercent(150.9), 150);
    compare(LabelLayout.clampPosition(2), LabelLayout.POSITION_BOTTOM);
    compare(LabelLayout.clampPosition("1"), LabelLayout.POSITION_TOP);
    // Degenerate inputs never yield NaN or Infinity.
    for (const size of [undefined, null, {}, { width: NaN, height: -5 }, { width: "x", height: "y" }]) {
      const out = LabelLayout.labelLayout(size, "bad", undefined);
      verify(Number.isFinite(out.width), "width");
      verify(Number.isFinite(out.height), "height");
      verify(Number.isFinite(out.y), "y");
      verify(Number.isFinite(out.depthOffset), "depthOffset");
      verify(Number.isFinite(out.fontPixelSize), "font");
      verify(out.fontPixelSize >= 10, "min font");
    }
  }

  function test_opacity_factor_clamps() {
    compare(LabelLayout.opacityFactor(100), 1);
    compare(LabelLayout.opacityFactor(0), 0);
    compare(LabelLayout.opacityFactor(50), 0.5);
    compare(LabelLayout.opacityFactor(150), 1);
    compare(LabelLayout.opacityFactor(-5), 0);
    compare(LabelLayout.opacityFactor(undefined), 1);
    compare(LabelLayout.opacityFactor(NaN), 1);
  }
}
