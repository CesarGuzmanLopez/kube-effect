// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/aquarium/atlantisSwim.js" as Swim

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
      Swim.stepAll(fish, walls, 0, 60, 1, bodies, grid, dt, radii, halfHeights);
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
      Swim.stepAll(fish, walls, 0, 60, 1, bodies, grid, dt, radii, halfHeights);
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

  // PER FISH, not per school: every fish must cross the whole tank on its own.
  // A personal wander target redrawn on the far side every few seconds makes
  // each fish visit all four quadrants, swim well past three tank radii and
  // never park. A school that shares one orbit passes the aggregate checks
  // above while individual fish stay in their own sector, which is what this
  // case rules out.
  function test_every_fish_traverses_the_whole_tank() {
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
    const n = fish.length;
    const quadrant = [], path = [], lastX = [], lastY = [], lastZ = [];
    const pinX = [], pinZ = [], pinRun = [], worstRun = [];
    for (let i = 0; i < n; i++) {
      quadrant.push([0, 0, 0, 0]);
      path.push(0);
      lastX.push(fish[i].position.x);
      lastY.push(fish[i].position.y);
      lastZ.push(fish[i].position.z);
      pinX.push(fish[i].position.x);
      pinZ.push(fish[i].position.z);
      pinRun.push(0);
      worstRun.push(0);
    }
    const PIN_RADIUS = 16;
    // 62 samples at 6.25 Hz = 9.92 s: a fish inside the disc for 63 samples
    // (10.08 s) breaks the 10 s parking rule.
    const PIN_SAMPLES = 62;
    const dt = 1 / 62.5;
    let samples = 0;
    for (let tick = 0; tick < 60 * 62.5; tick++) {
      const grid = Swim.buildGrid(fish, 2.5 * radius);
      Swim.stepAll(fish, walls, 0, 60, 1, bodies, grid, dt, radii, halfHeights);
      Swim.resolveOverlaps(fish, walls, bodies, radii, halfHeights);
      for (let i = 0; i < n; i++) {
        const p = fish[i].position;
        const dx = p.x - lastX[i];
        const dy = p.y - lastY[i];
        const dz = p.z - lastZ[i];
        path[i] += Math.sqrt(dx * dx + dy * dy + dz * dz);
        lastX[i] = p.x;
        lastY[i] = p.y;
        lastZ[i] = p.z;
      }
      if (tick % 10 !== 0)
        continue;
      samples++;
      for (let i = 0; i < n; i++) {
        const p = fish[i].position;
        quadrant[i][(p.x >= 0 ? 1 : 0) + (p.z >= 0 ? 2 : 0)]++;
        const dx = p.x - pinX[i];
        const dz = p.z - pinZ[i];
        if (dx * dx + dz * dz > PIN_RADIUS * PIN_RADIUS) {
          pinX[i] = p.x;
          pinZ[i] = p.z;
          pinRun[i] = 0;
        } else {
          pinRun[i]++;
          worstRun[i] = Math.max(worstRun[i], pinRun[i]);
        }
      }
    }
    for (let i = 0; i < n; i++) {
      for (let q = 0; q < 4; q++)
        verify(quadrant[i][q] > samples * 0.02,
               "fish " + i + " visited quadrant " + q + " only " + quadrant[i][q] + " of " + samples + " samples");
      verify(path[i] > 3 * apothem,
             "fish " + i + " swam " + path[i].toFixed(0) + " px, below " + (3 * apothem).toFixed(0));
      verify(worstRun[i] <= PIN_SAMPLES,
             "fish " + i + " stayed inside a " + PIN_RADIUS + " px disc for " + worstRun[i] + " samples");
    }
  }

  // Synchronisation gate: a school must not turn as one body. Per tick, the
  // share of fish whose yaw moved more than 2 degrees in the SAME direction
  // must stay below 70 % for at least 98 % of the ticks, and no tick may end
  // with every fish sharing the exact heading (the Vicsek noise and the
  // per-fish turn traits make that impossible by construction).
  function test_school_does_not_turn_in_lockstep() {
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
    const n = fish.length;
    const beforeYaw = [];
    let ticks = 0;
    let lockTicks = 0;
    let identicalTicks = 0;
    const dt = 1 / 62.5;
    const LIMIT = 2 * Math.PI / 180;
    for (let tick = 0; tick < 60 * 62.5; tick++) {
      for (let i = 0; i < n; i++)
        beforeYaw[i] = fish[i].yaw;
      const grid = Swim.buildGrid(fish, 2.5 * radius);
      Swim.stepAll(fish, walls, 0, 60, 1, bodies, grid, dt, radii, halfHeights);
      Swim.resolveOverlaps(fish, walls, bodies, radii, halfHeights);
      let pos = 0;
      let neg = 0;
      let refDelta = 0;
      let sameDelta = true;
      let sameYaw = true;
      for (let i = 0; i < n; i++) {
        let d = fish[i].yaw - beforeYaw[i];
        while (d > Math.PI) d -= 2 * Math.PI;
        while (d < -Math.PI) d += 2 * Math.PI;
        if (d > LIMIT) pos++;
        else if (d < -LIMIT) neg++;
        if (i === 0) {
          refDelta = d;
        } else {
          if (d !== refDelta) sameDelta = false;
          if (fish[i].yaw !== fish[0].yaw) sameYaw = false;
        }
      }
      const frac = Math.max(pos, neg) / n;
      if (frac >= 0.7) lockTicks++;
      if (sameDelta || sameYaw) identicalTicks++;
      ticks++;
    }
    verify(lockTicks <= ticks * 0.02,
           lockTicks + " of " + ticks + " ticks had more than 70 % of the school turning the same way");
    compare(identicalTicks, 0, "every fish shared one heading on " + identicalTicks + " ticks");
  }
}


