/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/fisheye.js" as FisheyeMath
import "../package/contents/ui/domain/common/constants/camera.js" as CameraConstants

TestCase {
  name: "FisheyeMath"

  function test_off_is_exact_identity() {
    compare(FisheyeMath.fisheyeFov(false, 60), 60);
    compare(FisheyeMath.fisheyeFov(undefined, 60), 60);
    compare(FisheyeMath.fisheyeRadiusScale(false, 60, 78), 1);
    compare(FisheyeMath.fisheyeRadiusScale(null, 60, 78), 1);
    compare(CameraConstants.DEFAULT_FISHEYE, false);
    compare(CameraConstants.FISHEYE_BASE_FOV_DEG, 60);
    compare(CameraConstants.FISHEYE_FOV_DEG, 78);
  }

  function test_on_widens_fov_and_preserves_projected_framing() {
    const base = 60;
    const wide = FisheyeMath.fisheyeFov(true, base);
    compare(wide, CameraConstants.FISHEYE_FOV_DEG);
    verify(wide > base);
    const scale = FisheyeMath.fisheyeRadiusScale(true, base, wide);
    verify(scale > 0 && scale < 1);
    // The projection denominator stays constant: radiusScale * tan(wide/2)
    // equals tan(base/2), so framing stays the same while perspective widens.
    const product = scale * Math.tan(wide * Math.PI / 360);
    const expected = Math.tan(base * Math.PI / 360);
    fuzzyCompare(product, expected, 1e-9);
  }

  function test_never_widens_below_target_and_stays_finite() {
    // A base FOV already wider than the target keeps the base.
    compare(FisheyeMath.fisheyeFov(true, 90), 90);
    compare(FisheyeMath.fisheyeRadiusScale(true, 90, 78), 1);
    // Garbage inputs fall back to the 60 deg base and stay finite.
    const fov = FisheyeMath.fisheyeFov(true, "garbage");
    compare(fov, CameraConstants.FISHEYE_FOV_DEG);
    const badScale = FisheyeMath.fisheyeRadiusScale(true, NaN, undefined);
    verify(Number.isFinite(badScale) && badScale > 0 && badScale <= 1);
    verify(Number.isFinite(FisheyeMath.fisheyeFov(true, 0)));
    verify(Number.isFinite(FisheyeMath.fisheyeFov(true, 999)));
  }
}
