/* SPDX-License-Identifier: CC0-1.0 */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisVolume.js" as Volume

TestCase {
  name: "AtlantisVolume"

  function solid(cylinder) {
    return {faceSize: {width: 1600, height: 900}, cylinderActive: cylinder,
      cylinderRadius: 300, geometryCount: 6, faceDistance: 350,
      faceAzimuth: function (index) { return index * 60; }};
  }

  function test_polygon_and_cylinder_walls_keep_water_band() {
    const polygon = Volume.volumeWalls(solid(false), 80, 5);
    compare(polygon.sides, 6);
    compare(polygon.apothem, 350);
    compare(polygon.azimuth0, 0);
    verify(polygon.yMin < polygon.surfaceY);
    verify(polygon.yMax >= polygon.yMin);
    verify(polygon.yMax <= polygon.surfaceY);
    const cylinder = Volume.volumeWalls(solid(true), 20, 0);
    compare(cylinder.cylinder, true);
    compare(cylinder.radius, 300);
    verify(cylinder.yMin < cylinder.yMax);
    verify(cylinder.yMax <= cylinder.surfaceY);
  }

  function test_inradius_fallback_and_body_budget() {
    compare(Volume.inradiusFrom({cylinder: true, radius: 90}, 50), 90);
    compare(Volume.inradiusFrom({cylinder: true, radius: 0}, 50), 50);
    compare(Volume.inradiusFrom({apothem: NaN}, 50), 50);
    compare(Volume.budget(900, 9), 81);
  }
}
