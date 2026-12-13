/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall

TestCase {
  name: "WallGeometry"

  function test_wall_radius_and_half_height() {
    // Polygon and Star share the apothem wall (Star passes its crease radius).
    compare(Wall.wallRadius(false, false, 300, 400, 500), 500);
    compare(Wall.wallRadius(false, true, 300, 400, 500), 400);
    compare(Wall.wallRadius(true, true, 300, 400, 500), 300);
    compare(Wall.wallHalfHeight(true, 300, 900), 300);
    compare(Wall.wallHalfHeight(false, 300, 900), 450);
    // Degenerate input answers 0, never NaN.
    compare(Wall.wallRadius(false, false, 0, 0, NaN), 0);
    compare(Wall.wallHalfHeight(false, 0, undefined), 0);
  }

  function test_volume_closed_truth_table() {
    // Polygon: the 1-2 desktop sheet is open, 3+ faces enclose.
    for (let n = 0; n <= 2; ++n)
      compare(Wall.volumeClosed(false, false, n), false, "polygon " + n);
    for (let n = 3; n <= 8; ++n)
      compare(Wall.volumeClosed(false, false, n), true, "polygon " + n);
    // Star shares the count rule: 1-2 desktop star (part of the three-slot
    // ring) is open, 3+ closes. Folded (3,4,5,7,9...) needs 3 faces; the
    // point branch (6,8,10...) closes on its 2N lid.
    compare(Wall.volumeClosed(false, false, 2), false);
    for (const n of [3, 4, 5, 6, 7, 8, 10])
      compare(Wall.volumeClosed(false, false, n), true, "star " + n);
    // A mounted drum or sphere encloses at any desktop count.
    compare(Wall.volumeClosed(true, false, 0), true);
    compare(Wall.volumeClosed(true, false, 2), true);
    compare(Wall.volumeClosed(false, true, 1), true);
    compare(Wall.volumeClosed(false, true, 2), true);
    // Garbage answers the open state, never a phantom interior.
    compare(Wall.volumeClosed(undefined, undefined, undefined), false);
    compare(Wall.volumeClosed(false, false, NaN), false);
  }

  function test_tank_wall_stays_inside_every_shape_solid() {
    // Polygon: the apothem IS the wall.
    compare(Wall.wallRadius(false, false, 0, 0, 400), 400);
    // Cylinder: the drum radius.
    compare(Wall.wallRadius(false, true, 0, 300, 999), 300);
    // Globe: the ball, both as radius and half height.
    compare(Wall.wallRadius(true, true, 250, 300, 999), 250);
    compare(Wall.wallHalfHeight(true, 250, 900), 250);
    // Star: the tank keeps the tangency margin, so it never reaches the
    // panel wall (71 < 73).
    verify(Wall.starTankRadius(73) < 73);
    compare(Wall.wallRadius(false, false, 0, 0, Wall.starTankRadius(73)), 71);
  }

  function test_solid_wall_reads_the_active_mesh_not_the_intent() {
    // Globe with its lune mesh: the ball is the wall.
    const globe = Wall.solidWall({
      globeActive: true,
      cylinderActive: false,
      globeRadius: 250,
      cylinderRadius: 300,
      faceDistance: 400,
      faceHeight: 900
    });
    compare(globe.radius, 250);
    compare(globe.halfHeight, 250);
    // A globe whose mesh failed falls back to the flat polygon values
    // (apothem, half a face), never the ball.
    const flat = Wall.solidWall({
      globeActive: false,
      cylinderActive: false,
      globeRadius: 250,
      cylinderRadius: 300,
      faceDistance: 400,
      faceHeight: 900
    });
    compare(flat.radius, 400);
    compare(flat.halfHeight, 450);
    // Drum wins over the flat apothem while its arc mesh exists.
    const drum = Wall.solidWall({
      globeActive: false,
      cylinderActive: true,
      globeRadius: 250,
      cylinderRadius: 300,
      faceDistance: 400,
      faceHeight: 900
    });
    compare(drum.radius, 300);
    compare(drum.halfHeight, 450);
    // Garbage answers 0, never NaN.
    const empty = Wall.solidWall(null);
    compare(empty.radius, 0);
    compare(empty.halfHeight, 0);
  }

  function test_star_and_globe_branches() {
    // Star: the tank keeps a fixed margin off the tangent core.
    compare(Wall.starTankRadius(100), 98);
    compare(Wall.starTankRadius(1), 0);
    compare(Wall.starTankRadius(NaN), 0);
    // Star feeds its core through the same wall function as Polygon.
    compare(Wall.wallRadius(false, false, 0, 0, Wall.starTankRadius(73)), 71);
    // Globe: the ball is both the radius and the half height.
    compare(Wall.wallRadius(true, false, 250, 400, 500), 250);
    compare(Wall.wallHalfHeight(true, 250, 900), 250);
  }
}
