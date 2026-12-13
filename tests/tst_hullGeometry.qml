/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/hullGeometry.js" as Hull

TestCase {
  name: "HullGeometry"

  function test_clamp_boxes_drums_and_polygons() {
    const box = Hull.clampToWalls(20, -20, {halfX: 10, halfZ: 5}, 1);
    compare(box, {x: 9, z: -4});
    const drum = Hull.clampToWalls(30, 40, {cylinder: true, radius: 10}, 2);
    verify(Hull.insideWalls(drum.x, drum.z, {cylinder: true, radius: 10}, 2));
    const polygonWalls = {sides: 4, apothem: 10, azimuth0: 0};
    const polygon = Hull.clampToWalls(30, 30, polygonWalls, 1);
    verify(Hull.insideWalls(polygon.x, polygon.z, polygonWalls, 1));
  }

  function test_sampling_corners_bounds_and_front_angles() {
    const walls = {sides: 4, apothem: 10, azimuth0: 0};
    let calls = 0;
    const point = Hull.samplePoint(walls, () => ++calls === 1 ? 0.5 : 0.5, 0);
    verify(Hull.insideWalls(point.x, point.z, walls, 0));
    compare(Hull.polygonCorners(2, 10, 0, false, 0), []);
    compare(Hull.polygonCorners(4, 10, 0, false, 0).length, 4);
    compare(Hull.boundRadius({halfX: 3, halfZ: 7}), 7);
    compare(Hull.boundRadius({cylinder: true, radius: 8}), 8);
    fuzzyCompare(Hull.boundRadius(walls), 10 / Math.cos(Math.PI / 4), 1e-9);
    compare(Hull.frontFacing(0, 0), true);
    compare(Hull.frontFacing(88, 0), true);
    compare(Hull.frontFacing(89, 0), false);
    compare(Hull.frontFacing(90, 0), false);
    compare(Hull.frontFacing(180, 0), false);
  }

  function test_inside_rejects_outside_and_degenerate_walls() {
    const walls = {sides: 4, apothem: 10, azimuth0: 0};
    compare(Hull.insideWalls(0, 0, walls, 0), true);
    compare(Hull.insideWalls(20, 0, walls, 0), false);
    compare(Hull.insideWalls(0, 0, {sides: 2, apothem: 10}, 0), false);
    compare(Hull.clampToWalls(2, 3, null, 0), {x: 0, z: 0});
  }
}
