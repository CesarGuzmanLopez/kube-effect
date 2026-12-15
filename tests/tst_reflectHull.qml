/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/floor.js" as FloorMod

TestCase {
  name: "ReflectHull"

  function test_material_factors_follow_ior_with_clamps() {
    compare(FloorMod.DEFAULT_REFLECT_HULL, false);
    const air = FloorMod.reflectHullMetalness(1);
    const mid = FloorMod.reflectHullMetalness(1.5);
    const diamond = FloorMod.reflectHullMetalness(3);
    compare(air, 0);
    verify(mid > 0 && mid < diamond);
    verify(diamond <= 0.85 && diamond >= 0);
    const roughAir = FloorMod.reflectHullRoughness(1);
    const roughDiamond = FloorMod.reflectHullRoughness(3);
    verify(roughAir > roughDiamond);
    verify(roughAir <= 0.45 && roughAir >= 0.08);
    verify(roughDiamond <= 0.45 && roughDiamond >= 0.08);
    // Garbage stays finite and clamped.
    verify(FloorMod.reflectHullMetalness(NaN) >= 0);
    verify(FloorMod.reflectHullRoughness("junk") <= 0.45);
  }
}
