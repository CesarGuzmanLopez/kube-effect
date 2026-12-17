/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisVolume.js" as Volume
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as Water
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "AtlantisVolume"

  function solid(cylinder) {
    return {
      cylinderActive: cylinder,
      wallRadius: cylinder ? 300 : 350,
      wallHalfHeight: 450,
      geometryCount: 6,
      isStar: false,
      faceAzimuth: function (index) {
        return index * 60;
      }
    };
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
    compare(Volume.inradiusFrom({
      cylinder: true,
      radius: 90
    }, 50), 90);
    compare(Volume.inradiusFrom({
      cylinder: true,
      radius: 0
    }, 50), 50);
    compare(Volume.inradiusFrom({
      apothem: NaN
    }, 50), 50);
    compare(Volume.budget(900, 9), 81);
  }

  function test_tank_disc_never_leaves_the_wall_of_any_shape() {
    const polygon = Volume.volumeWalls(solid(false), 80, 0);
    compare(polygon.apothem, 350);
    const cylinder = Volume.volumeWalls(solid(true), 80, 0);
    compare(cylinder.radius, 300);
    const globeSolid = {
      globeActive: true,
      globeRadius: 200,
      wallHalfHeight: 200,
      wallRadius: 999,
      cylinderActive: false,
      faceAzimuth: function () {
        return 0;
      }
    };
    for (let level = 10; level <= 100; level += 10) {
      const globe = Volume.volumeWalls(globeSolid, level, 0);
      verify(globe.radius <= 200 + 1e-9, "level " + level);
      // The band disc is clamped by the sphere at both edges.
      verify(globe.radius <= Globe.sphereRadiusAt(200, globe.yMax) + 1e-9, "ceiling " + level);
      verify(globe.radius <= Globe.sphereRadiusAt(200, globe.yMin) + 1e-9, "floor " + level);
      for (let x = -globe.radius; x <= globe.radius; x += 41)
        for (let z = -globe.radius; z <= globe.radius; z += 43)
          if (x * x + z * z <= globe.radius * globe.radius)
            verify(Math.hypot(x, globe.yMax, z) <= 200 + 1e-6, "point level " + level);
    }
    // Star: the tank radius is the wall the solid resolved (tangent core less
    // the margin), so it can never sit outside it.
    const starCore = 73;
    const starWall = Wall.starTankRadius(starCore);
    const star = Volume.volumeWalls({
      isGlobe: false,
      isStar: true,
      wallHalfHeight: 120,
      wallRadius: starWall,
      cylinderActive: false,
      geometryCount: 5,
      faceAzimuth: function () {
        return 30;
      }
    }, 80, 0);
    compare(star.apothem, starWall);
    verify(star.apothem < starCore);
  }

  function test_globe_intent_without_mesh_keeps_the_flat_walls() {
    // globeActive false: flat polygon walls (apothem, half height, no ball
    // envelope).
    const walls = Volume.volumeWalls({
      globeActive: false,
      globeRadius: 200,
      wallHalfHeight: 450,
      wallRadius: 350,
      cylinderActive: false,
      geometryCount: 6,
      faceAzimuth: function (index) {
        return index * 60;
      }
    }, 80, 0);
    compare(walls.globe, false);
    compare(walls.globeRadius, 0);
    compare(walls.apothem, 350);
    compare(walls.sides, 6);
    fuzzyCompare(walls.surfaceY, -450 + 0.8 * 900, 1e-9);
    compare(walls.topY, 444);
  }

  function test_globe_ball_and_star_polygon_walls() {
    const globeSolid = {
      globeActive: true,
      isStar: false,
      globeRadius: 200,
      wallHalfHeight: 200,
      wallRadius: 999,
      cylinderActive: false,
      faceAzimuth: function () {
        return 0;
      }
    };
    const globe = Volume.volumeWalls(globeSolid, 80, 0);
    // The sphere envelope is published for the breach clamp.
    compare(globe.globe, true);
    compare(globe.globeRadius, 200);
    fuzzyCompare(globe.yMin, -100, 1e-9);
    // Level 80: the disc is the min of the sphere circles at both band edges,
    // so the box corner at yMax stays inside the ball.
    const ceiling = Math.sqrt(40000 - globe.yMax * globe.yMax);
    fuzzyCompare(globe.radius, Math.min(Math.sqrt(200 * 200 - 100 * 100), ceiling), 1e-9);
    for (let x = -globe.radius; x <= globe.radius; x += 17)
      for (let z = -globe.radius; z <= globe.radius; z += 19) {
        verify(Water.wallDistance(x, z, globe) <= globe.radius + 1e-9);
        // Inside the disc, the sphere contains the point at both edges.
        if (x * x + z * z <= globe.radius * globe.radius) {
          verify(Math.hypot(x, globe.yMax, z) <= 200 + 1e-6);
          verify(Math.hypot(x, globe.yMin, z) <= 200 + 1e-6);
        }
      }
    // Higher levels tighten the disc: the sphere closes over the surface.
    const high = Volume.volumeWalls(globeSolid, 100, 0);
    verify(high.radius < globe.radius);

    // The star shares Polygon's apothem walls: same half-planes, same band.
    const starSolid = {
      isGlobe: false,
      isStar: true,
      wallHalfHeight: 120,
      wallRadius: 73,
      cylinderActive: false,
      geometryCount: 5,
      faceAzimuth: function () {
        return 30;
      }
    };
    const star = Volume.volumeWalls(starSolid, 80, 0);
    compare(star.cylinder, undefined);
    compare(star.apothem, 73);
    compare(star.sides, 5);
    compare(star.azimuth0, 30);
    const polygon = Volume.volumeWalls({
      isGlobe: false,
      isStar: false,
      wallHalfHeight: 120,
      wallRadius: 73,
      cylinderActive: false,
      geometryCount: 5,
      faceAzimuth: function () {
        return 30;
      }
    }, 80, 0);
    compare(star.apothem, polygon.apothem);
    compare(star.sides, polygon.sides);
    compare(star.yMin, polygon.yMin);
    compare(star.yMax, polygon.yMax);
  }

  function test_non_finite_water_level_answers_the_schema_default() {
    const fallback = Volume.volumeWalls(solid(false), 80, 0);
    const walls = Volume.volumeWalls(solid(false), NaN, 0);
    fuzzyCompare(walls.surfaceY, fallback.surfaceY, 1e-9);
    verify(Number.isFinite(walls.yMax));
    verify(walls.yMin < walls.yMax);
  }
}
