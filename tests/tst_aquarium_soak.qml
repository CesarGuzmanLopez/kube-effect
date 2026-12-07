// SPDX-License-Identifier: CC0-1.0
import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisSwim.js" as Swim

TestCase {
  name: "AquariumSoak"

  function test_factory_school_stays_inside_and_always_has_a_position() {
    Swim.setSeed(20261207);
    const faceSize = { width: 1600, height: 900 };
    const halfY = faceSize.height / 2;
    const surfaceY = -halfY + 0.80 * 2 * halfY;
    const yMin = -halfY + Math.max(10, halfY * 0.08);
    const yMax = Math.max(yMin + 10, Math.min(
      surfaceY - Math.max(8, halfY * 0.05),
      surfaceY - Math.max(4, (surfaceY + halfY) * 0.06)
    ));
    const apothem = 0.5 * faceSize.width / Math.tan(Math.PI / 4);
    const budget = faceSize.height * 9 / 100;
    const side = budget * 2.4;
    const radius = side * Math.sqrt(2) / 2;
    const halfHeight = radius;
    const topY = halfY - 6;
    const walls = { sides: 4, apothem: apothem, azimuth0: 0,
      yMin: yMin, yMax: yMax, surfaceY: surfaceY, topY: topY,
      perception: 2.5 * radius };
    const fish = [];
    for (let i = 0; i < 7; i++)
      fish.push(new Swim.Fish(i, 9000 + i, apothem, apothem, yMin, surfaceY, i % 3));
    const bodies = [], radii = [], halfHeights = [];
    for (let i = 0; i < fish.length; i++) {
      bodies.push(radius);
      radii.push(radius);
      halfHeights.push(halfHeight);
    }
    const dt = 1 / 62.5;
    for (let tick = 0; tick < 60 * 62.5; tick++) {
      const grid = Swim.buildGrid(fish, 2.5 * radius);
      for (let i = 0; i < fish.length; i++)
        Swim.step(fish[i], fish, walls, 0, 60, 1, radius, grid, dt,
                  radii[i], halfHeights[i]);
      Swim.resolveOverlaps(fish, walls, bodies, radii, halfHeights);
      for (let i = 0; i < fish.length; i++) {
        const p = fish[i].position;
        verify(Number.isFinite(p.x) && Number.isFinite(p.y) && Number.isFinite(p.z),
               "fish " + i + " position");
        verify(Math.sqrt(p.x * p.x + p.z * p.z) <= apothem - radius + 1e-3,
               "fish " + i + " radius");
        verify(p.y - halfHeight >= yMin - 1e-3, "fish " + i + " floor");
        verify(p.y - halfHeight <= topY + 1e-3, "fish " + i + " ceiling");
      }
    }
  }
}

