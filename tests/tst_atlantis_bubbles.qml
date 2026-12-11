/* SPDX-License-Identifier: CC0-1.0 */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisBubbles.js" as Bubbles
import "../package/contents/ui/domain/common/geometry/hullGeometry.js" as Hull

TestCase {
  name: "AtlantisBubbles"

  function solid(cylinder) {
    return {cylinderActive: cylinder, cylinderRadius: 100, geometryCount: 4,
      faceDistance: 100, faceAzimuth: function () { return 0; }};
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
    const values = [0.9, 0.2, 0.5, 0.25, 0.5, 0.75, 0.5, 0.5];
    let i = 0;
    const state = Bubbles.respawn({jet: true, top: 9}, 100, 80, walls, 10,
      () => values[i++ % values.length]);
    verify(Hull.insideWalls(state.x, state.z, walls, 12));
    compare(state.y, -96);
    verify(state.speed > 0);
    verify(state.delay >= 400 && state.delay <= 2600);
    compare(state.jet, false);
    compare(state.top, 0);
  }
}
