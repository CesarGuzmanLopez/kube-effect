/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisBubbles.js" as Bubbles
import "../package/contents/ui/domain/common/geometry/hullGeometry.js" as Hull
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as Water
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "AtlantisBubbles"

  function solid(cylinder) {
    return {
      cylinderActive: cylinder,
      wallRadius: 100,
      geometryCount: 4,
      faceAzimuth: function () {
        return 0;
      }
    };
  }

  function test_footprint_modes_and_emission_inside() {
    const polygonWalls = Bubbles.footprintWalls(solid(false));
    compare(polygonWalls.sides, 4);
    const cylinderWalls = Bubbles.footprintWalls(solid(true));
    compare(cylinderWalls.cylinder, true);
    const values = [0.1, 0.2, 0.7];
    let i = 0;
    const corner = Bubbles.emissionPoint(polygonWalls, () => values[i++], 10);
    verify(Hull.insideWalls(corner.x, corner.z, polygonWalls, 14));
    let j = 0;
    const centre = Bubbles.emissionPoint(cylinderWalls, () => [0.9, 0.5, 0.5][j++], 10);
    verify(Hull.insideWalls(centre.x, centre.z, cylinderWalls, 14));
  }

  function test_respawn_is_contained_and_uses_injected_ranges() {
    const walls = Bubbles.footprintWalls(solid(false));
    const start = Bubbles.poolStartY(100, false, 0);
    const surface = -100 + 0.8 * 200;
    compare(start, -96);
    const values = [0.9, 0.2, 0.5, 0.25, 0.5, 0.75, 0.5, 0.5];
    let i = 0;
    const state = Bubbles.respawn({
      jet: true,
      top: 9
    }, start, surface, walls, 10, () => values[i++ % values.length]);
    verify(Hull.insideWalls(state.x, state.z, walls, 12));
    compare(state.y, start);
    verify(state.speed > 0);
    verify(state.delay >= 400 && state.delay <= 2600);
    compare(state.jet, false);
    compare(state.top, 0);
  }

  function test_globe_pool_starts_inside_the_ball() {
    const R = 200;
    const start = Bubbles.poolStartY(R, true, R);
    // The pool sits just above the band floor, never at -R (under the seabed).
    fuzzyCompare(start, Globe.globeBandY(R) + 4, 1e-12);
    verify(start > Globe.globeBandY(R), "above the seabed plane");
    // The start height is inside the sphere: the disc there is the sphere
    // circle and the point is within it.
    verify(Math.abs(start) <= Globe.sphereRadiusAt(R, start), "start inside the ball");
    verify(Math.hypot(0, start, 0) < R, "start inside the radius");
    // Flat solids keep the 4 px floor offset.
    compare(Bubbles.poolStartY(450, false, R), -446);
    // The top never drops below the floor + 8 (a low water level cannot
    // leave the column inverted).
    const low = Bubbles.poolTopY(start, -0.9 * R);
    fuzzyCompare(low, start + 8, 1e-12);
    const normal = Bubbles.poolTopY(start, 0.6 * R);
    fuzzyCompare(normal, 0.6 * R - 2, 1e-12);
  }

  function test_globe_bubbles_use_the_ball_and_star_the_polygon_wall() {
    const globe = Bubbles.footprintWalls({
      globeActive: true,
      globeRadius: 100
    });
    // No ceiling argument: the band circle at -R/2.
    fuzzyCompare(globe.radius, Math.sqrt(100 * 100 - 50 * 50), 1e-9);
    for (let x = -globe.radius; x <= globe.radius; x += 7)
      for (let z = -globe.radius; z <= globe.radius; z += 9)
        verify(Water.wallDistance(x, z, globe) <= globe.radius + 1e-9);

    // At the shipped default level (80 %: surface = 0.6R) the footprint
    // narrows to the sphere at the surface, so a top bubble stays in the ball.
    const detailed = Bubbles.footprintWalls({
      globeActive: true,
      globeRadius: 100
    }, 60);
    fuzzyCompare(detailed.radius, Math.sqrt(100 * 100 - 60 * 60), 1e-9);
    verify(detailed.radius < globe.radius);
    for (let x = -detailed.radius; x <= detailed.radius; x += 7)
      for (let z = -detailed.radius; z <= detailed.radius; z += 9)
        if (x * x + z * z <= detailed.radius * detailed.radius) {
          verify(Math.hypot(x, 60, z) <= 100 + 1e-6);
        }

    // Star: the same N-gon half-planes as Polygon, no disc.
    const star = Bubbles.footprintWalls({
      isStar: true,
      wallRadius: 42,
      geometryCount: 5,
      faceAzimuth: function () {
        return 12;
      }
    });
    compare(star.cylinder, undefined);
    compare(star.apothem, 42);
    compare(star.sides, 5);
    compare(star.azimuth0, 12);
  }
}
