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
    const radius = 0.5 * Math.sqrt(side * side + budget * budget);
    const halfHeight = budget * 0.5;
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

  // The school must SWIM, not hover: over a minute every quadrant of the tank
  // has to be visited and no fish may sit inside a 16 px disc for more than
  // 10 s. A fish pressed against the containment circle used to keep its
  // outward heading (the clamp cancelled its motion while the wall term read
  // the per-face distance, which is far looser at the diagonals than the
  // inscribed circle), so it read as frozen against the glass.
  function test_school_explores_the_whole_tank() {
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
    const radius = 0.5 * Math.sqrt(side * side + budget * budget);
    const halfHeight = budget * 0.5;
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
    const quadrant = [0, 0, 0, 0];
    let samples = 0;
    // Per fish: the last sample position that counted as "elsewhere" and how
    // many consecutive samples it has stayed inside PIN_RADIUS of it.
    const pinX = [], pinZ = [], pinRun = [];
    for (let i = 0; i < fish.length; i++) {
      pinX.push(fish[i].position.x);
      pinZ.push(fish[i].position.z);
      pinRun.push(0);
    }
    // One sample every 10 ticks (6.25 Hz): fine enough for a 10 s parking
    // window and cheap enough to keep the soak short.
    const PIN_RADIUS = 16;
    const PIN_SAMPLES = 62;
    let worstRun = 0;
    const dt = 1 / 62.5;
    for (let tick = 0; tick < 60 * 62.5; tick++) {
      const grid = Swim.buildGrid(fish, 2.5 * radius);
      for (let i = 0; i < fish.length; i++)
        Swim.step(fish[i], fish, walls, 0, 60, 1, radius, grid, dt,
                  radii[i], halfHeights[i]);
      Swim.resolveOverlaps(fish, walls, bodies, radii, halfHeights);
      if (tick % 10 !== 0)
        continue;
      samples++;
      for (let i = 0; i < fish.length; i++) {
        const p = fish[i].position;
        quadrant[(p.x >= 0 ? 1 : 0) + (p.z >= 0 ? 2 : 0)]++;
        const dx = p.x - pinX[i];
        const dz = p.z - pinZ[i];
        if (dx * dx + dz * dz > PIN_RADIUS * PIN_RADIUS) {
          pinX[i] = p.x;
          pinZ[i] = p.z;
          pinRun[i] = 0;
        } else {
          pinRun[i]++;
          worstRun = Math.max(worstRun, pinRun[i]);
        }
      }
    }
    for (let q = 0; q < 4; q++)
      verify(quadrant[q] > samples * 0.02,
             "quadrant " + q + " visited only " + quadrant[q] + " of " + samples + " samples");
    verify(worstRun < PIN_SAMPLES,
           "a fish stayed inside a " + PIN_RADIUS + " px disc for " + worstRun + " samples");
  }
}

