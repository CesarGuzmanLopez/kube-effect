/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/interior/interiorPlacement.js" as Placement

TestCase {
  name: "InteriorPlacement"

  function test_contain_fit_respects_max_width_and_aspect() {
    compare(Placement.imageFitSize(100, 40, 200, 100), {width: 80, height: 40});
    compare(Placement.imageFitSize(100, 1000, 100, 200), {width: 50, height: 100});
    compare(Placement.imageFitSize(60, 1000, 0, 0), {width: 60, height: 60});
    compare(Placement.imageFitSize(0, 40, 100, 100), {width: 0, height: 0});
  }

  function test_obj_half_selects_preset_image_model_and_null() {
    compare(Placement.objHalf(true, 80, true, 50, 30), 40);
    compare(Placement.objHalf(false, 80, true, 50, 30), 25);
    compare(Placement.objHalf(false, 80, false, 50, 30), 15);
    compare(Placement.objHalf(false, 80, false, 50, null), 0);
  }
}
