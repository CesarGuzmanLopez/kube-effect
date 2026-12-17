import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/aquarium/atlantisSwim.js" as Swim
import "../package/contents/ui/domain/aquarium/atlantisVolume.js" as Volume

// Classic Boids: px/tick at 62.5 Hz, weighted behaviours, continuous wall
// repulsion, smooth turn limit. Pure JS, offscreen.
TestCase {
  name: "AtlantisSwim"

  function test_polygon_containment() {
    const walls = {
      sides: 4,
      apothem: 350,
      azimuth0: 0,
      yMin: -200,
      yMax: 100
    };
    const f = new Swim.Fish(0, 2, 350, 350, 0, 60);
    f.position = Qt.vector3d(340, 0, 340);
    f.velocity = Qt.vector3d(1, 0, 1);
    for (let i = 0; i < 40; i++) {
      Swim.step(f, [], walls, 0, 60, 1, 70);
    }
    compare(f.position.x <= 350, true);
    compare(f.position.z <= 350, true);
    const c = new Swim.Fish(1, 2, 557, 557, 0, 60);
    c.position = Qt.vector3d(0, 0, 550);
    c.velocity = Qt.vector3d(0, 0, 1);
    const cw = {
      cylinder: true,
      radius: 557,
      azimuth0: 0,
      yMin: -200,
      yMax: 100
    };
    for (let i = 0; i < 40; i++) {
      Swim.step(c, [], cw, 0, 60, 1, 70);
    }
    compare(Math.sqrt(c.position.x * c.position.x + c.position.z * c.position.z) <= 557, true);
  }

  function test_forty_fish_no_pair_below_slack() {
    Swim.setSeed(123);
    const body = 70;
    const minSep = Math.max(Swim.MIN_DISTANCE, body * 1.4);
    const walls = {
      sides: 6,
      apothem: 250,
      azimuth0: 0,
      yMin: -110,
      yMax: 110,
      surfaceY: 110,
      topY: 160,
      perception: 125
    };
    const fish = [];
    for (let i = 0; i < 40; i++) {
      const f = new Swim.Fish(i, 500 + i, 250, 250, 0, 60, i % 3);
      // Deliberately packed tighter than minSep: the hard pass has work to do.
      f.position = Qt.vector3d(((i % 8) - 3.5) * 55, ((Math.floor(i / 8) % 7) - 3) * 28, (Math.floor(i / 8) - 2.5) * 55);
      f.velocity = Qt.vector3d(1, 0, 0);
      fish.push(f);
    }
    const bodies = [];
    for (let i = 0; i < 40; i++) {
      bodies.push(body);
    }
    const dt = 1 / 62.5;
    for (let s = 0; s < 313; s++) {
      const grid = Swim.buildGrid(fish, 200);
      Swim.stepAll(fish, walls, 0, 60, 1, bodies, grid, dt);
      Swim.resolveOverlaps(fish, walls, bodies);
    }
    let minPair = 1e9;
    for (let i = 0; i < 40; i++) {
      for (let j = i + 1; j < 40; j++) {
        const a = fish[i].position;
        const b = fish[j].position;
        const dx = a.x - b.x;
        const dy = a.y - b.y;
        const dz = a.z - b.z;
        minPair = Math.min(minPair, Math.sqrt(dx * dx + dy * dy + dz * dz));
      }
    }
    compare(minPair >= 0.8 * minSep - 1e-6, true, "minPair=" + minPair.toFixed(2) + " minSep=" + minSep.toFixed(2));
  }

  function test_breach_parabola_and_reentry() {
    const f = new Swim.Fish(0, 5, 300, 300, 0, 60);
    f.position = Qt.vector3d(0, -100, 0);
    f.velocity = Qt.vector3d(0.6, 0, 0);
    let s = 12345;
    function draw() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 0x80000000;
    }
    const cruiseBefore = f.speed;
    Swim.startBreach(f, 50, 300, draw);
    const walls = {
      sides: 4,
      apothem: 350,
      azimuth0: 0,
      surfaceY: 50,
      topY: 400
    };
    let apex = -1e9;
    let tUp = 0;
    let tDown = 0;
    let out = false;
    for (let i = 0; i < 400; i++) {
      const before = f.position.y;
      const still = Swim.breachStep(f, 0.016, 50, 400, walls, 70);
      apex = Math.max(apex, f.position.y);
      if (f.position.y > 50) {
        out = true;
        if (f.position.y > before) {
          tUp += 0.016;
        } else {
          tDown += 0.016;
        }
      }
      compare(Math.abs(f.position.x) <= 350, true);
      compare(f.position.y <= 400, true);
      if (!still) {
        break;
      }
    }
    compare(out, true);
    compare(apex > 50 + 300 * 0.59, true);
    compare(apex < 50 + 300 * 1.01, true);
    compare(Math.abs(tUp - tDown) < 0.05, true);
    compare(f.breach, null);
    // Re-entry keeps the horizontal cruise and sets y-velocity to -0.35x
    // cruise; speed returns to the cruise, never the fall magnitude.
    const drop = cruiseBefore * 0.35;
    compare(Math.abs(f.velocity.y + drop) < 1e-6, true);
    compare(Math.abs(f.speed - cruiseBefore) < 1e-6, true);
    compare(f.velocity.x > 0, true);
    compare(f.pitch > 0, true); // nose down on the way in
    compare(f.regain > 0, true);
    // Repeated jumps must not creep: the arc inflates the speed, every
    // re-entry restores the same cruise.
    for (let jump = 0; jump < 4; jump++) {
      Swim.startBreach(f, 50, 300, draw);
      for (let i = 0; i < 400 && f.breach !== null; i++) {
        Swim.breachStep(f, 0.016, 50, 400, walls, 70);
      }
      compare(f.breach, null, "jump " + jump + " never re-entered");
      compare(Math.abs(f.speed - cruiseBefore) < 1e-6, true, "jump " + jump + " speed " + f.speed);
      compare(Math.abs(f.velocity.y + drop) < 1e-6, true, "jump " + jump + " drop");
    }
  }

  function test_breach_ends_when_it_never_clears_the_surface() {
    const walls = {
      sides: 4,
      apothem: 500,
      azimuth0: 0,
      surfaceY: 120,
      topY: 125,
      yMin: -400,
      yMax: 130
    };
    const f = new Swim.Fish(0, 5, 500, 500, 0, 60);
    f.position = Qt.vector3d(0, -100, 0);
    Swim.startBreach(f, 120, 200, function () {
      return 0.5;
    });
    let steps = 0;
    let ended = false;
    for (; steps < 900; steps++) {
      if (!Swim.breachStep(f, 0.016, 120, 125, walls, 60, 40, 10)) {
        ended = true;
        break;
      }
      // The lid stops the body: never above topY - half height.
      compare(f.position.y <= 115 + 1e-6, true);
    }
    compare(ended, true);
    compare(f.breach, null);
    compare(steps < 900, true);
  }

  function test_globe_breach_stays_inside_the_ball() {
    // R=200, level 80: the ball is the envelope, not just the lid. The jump
    // apex and every step stay inside hypot(x, y, z) <= R.
    const R = 200;
    const walls = Volume.volumeWalls({
      globeActive: true,
      globeRadius: R,
      wallHalfHeight: R,
      wallRadius: 999,
      cylinderActive: false,
      geometryCount: 4,
      faceAzimuth: function () {
        return 0;
      }
    }, 80, 0);
    compare(walls.globe, true);
    compare(walls.globeRadius, R);
    const half = 10;
    const f = new Swim.Fish(0, 5, walls.radius, walls.radius, 0, 80);
    f.position = Qt.vector3d(0, -60, 0);
    f.velocity = Qt.vector3d(0.5, 0, 0);
    const headroom = Math.max(10, walls.topY - walls.surfaceY - half);
    const usable = Math.max(10, Math.min(walls.surfaceY - walls.yMin, headroom));
    let s = 777;
    function draw() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 0x80000000;
    }
    Swim.startBreach(f, walls.surfaceY, usable, draw, walls);
    let apex = -1e9;
    let ended = false;
    for (let i = 0; i < 1500; i++) {
      const still = Swim.breachStep(f, 0.016, walls.surfaceY, walls.topY, walls, 70, 30, half);
      apex = Math.max(apex, f.position.y);
      const r = Math.hypot(f.position.x, f.position.y, f.position.z);
      verify(r <= R + 1e-3, "breach left the ball: r=" + r.toFixed(3) + " step=" + i);
      if (!still) {
        ended = true;
        break;
      }
    }
    verify(ended, "breach never re-entered");
    // The jump clears the surface and stays under the ball.
    verify(apex > walls.surfaceY + 10, "apex=" + apex.toFixed(2));
    verify(apex < R, "apex below the ball");
    compare(f.breach, null);
  }

  function test_clamp_position_radius_clears_faces() {
    const walls = { sides: 3, apothem: 300, azimuth0: 0, yMin: -100, yMax: 100 };
    const c = Swim.clampPosition(Qt.vector3d(500, 0, 0), walls, 0, 0, 60);
    for (let k = 0; k < 3; k++) {
      const az = k * 120 * Math.PI / 180;
      const d = c.x * Math.sin(az) + c.z * Math.cos(az);
      // vector3d stores float32: the projected point can land ~1e-5 short.
      compare(300 - d >= 60 - 1e-3, true);
    }
  }

  function test_clamp_position_half_height_limits() {
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -400, yMax: 300, surfaceY: 200, topY: 400 };
    const up = Swim.clampPosition(Qt.vector3d(0, 1000, 0), walls, 0, 0, undefined, 40);
    const down = Swim.clampPosition(Qt.vector3d(0, -1000, 0), walls, 0, 0, undefined, 40);
    compare(up.y, 160);
    compare(down.y, -360);
  }

  function test_facade_seed_fish_traits_and_rest_execution() {
    Swim.setSeed(1234);
    const first = [Swim.frandom(), Swim.frandom(), Swim.frandom()];
    Swim.setSeed(1234);
    compare(Swim.frandom(), first[0]);
    compare(Swim.frandom(), first[1]);
    compare(Swim.frandom(), first[2]);
    const fish = new Swim.Fish(2, 99, 100, 100, 0, 60, 1);
    for (const key of ["seek", "sep", "ali", "coh", "wall", "turn", "speed"])
      verify(fish.traits[key] >= 0.8 && fish.traits[key] <= 1.2);
    const proportions = Swim.fishProportions(2, 99);
    verify(proportions.height > 0 && proportions.width > 0 && proportions.length > 0);
    const walls = { sides: 4, apothem: 100, azimuth0: 0, yMin: -80, yMax: 80,
      surfaceY: 60, topY: 80 };
    const rest = { x: 0, y: -40, z: 0, hold: 1 };
    const before = fish.position.y;
    verify(Swim.restStep(fish, rest, walls, 5, 0.1));
    verify(fish.position.y < before);
    verify(Swim.restAllowed(0.2));
    verify(!Swim.restAllowed(0.21));
    verify(Swim.restDisturbed(0.61));
    // Box wall repulsion is per axis: one wall in its band never pushes the
    // other axis.
    const boxWalls = { halfX: 100, halfZ: 100 };
    const outZ = { x: 0, y: 0, z: 0 };
    Swim.wallRepulsion({ position: Qt.vector3d(0, 0, 90) }, boxWalls, 10, outZ, 10, 1);
    compare(outZ.x, 0);
    verify(outZ.z < 0);
    const outX = { x: 0, y: 0, z: 0 };
    Swim.wallRepulsion({ position: Qt.vector3d(-95, 0, 0) }, boxWalls, 10, outX, 10, 1);
    verify(outX.x > 0);
    compare(outX.z, 0);
    const outFar = { x: 0, y: 0, z: 0 };
    Swim.wallRepulsion({ position: Qt.vector3d(20, 0, 20) }, boxWalls, 10, outFar, 10, 1);
    compare(outFar.x, 0);
    compare(outFar.z, 0);
    // Rest hold clamps y with the half height; settling stores the clamped y.
    const heldFish = new Swim.Fish(3, 5, 100, 100, 0, 60);
    heldFish.position = Qt.vector3d(0, 1000, 0);
    const holdRest = { x: 0, y: -40, z: 0, hold: 1, phase: "hold", holdLeft: 1 };
    verify(Swim.restStep(heldFish, holdRest, walls, 5, 0.1));
    compare(heldFish.position.y, 55);
    const settleFish = new Swim.Fish(4, 6, 100, 100, 0, 60);
    settleFish.position = Qt.vector3d(0, 59, 0);
    const settleRest = { x: 0, y: 60, z: 0, hold: 1 };
    verify(Swim.restStep(settleFish, settleRest, walls, 5, 0.1));
    compare(settleRest.phase, "hold");
    compare(settleRest.sy, 55);
  }

  function test_breach_dt_cap_matches_step() {
    compare(Swim.SIM_DT_MAX, 0.2);
    const walls = { sides: 4, apothem: 400, azimuth0: 0, yMin: -300, yMax: 300, surfaceY: 50, topY: 400 };
    function breachFish() {
      const f = new Swim.Fish(0, 5, 400, 400, 0, 60);
      f.position = Qt.vector3d(0, -50, 0);
      f.velocity = Qt.vector3d(0.5, 0, 0);
      Swim.startBreach(f, 50, 200, function () {
        return 0.5;
      }, walls);
      return f;
    }
    const a = breachFish();
    const b = breachFish();
    const c = breachFish();
    // The breach shares the swim cap: 0.5 s advances exactly like 0.2 s and
    // further than a tighter 0.05 s.
    Swim.breachStep(a, Swim.SIM_DT_MAX, 50, 400, walls, 40);
    Swim.breachStep(b, 0.5, 50, 400, walls, 40);
    Swim.breachStep(c, 0.05, 50, 400, walls, 40);
    compare(a.position.y, b.position.y);
    verify(a.position.y > c.position.y);
  }

  function test_breach_step_guards_non_finite_bounds() {
    const walls = { sides: 4, apothem: 400, azimuth0: 0, yMin: -300, yMax: 300 };
    const f = new Swim.Fish(0, 5, 400, 400, 0, 60);
    f.position = Qt.vector3d(0, 0, 0);
    f.velocity = Qt.vector3d(0.5, 0, 0);
    Swim.startBreach(f, 50, 200, function () {
      return 0.5;
    });
    // No lid: the arc must not write NaN and still ends under the surface.
    let ended = false;
    for (let i = 0; i < 900 && !ended; i++) {
      ended = !Swim.breachStep(f, 0.016, 50, undefined, walls, 40);
      verify(Number.isFinite(f.position.y), "y non-finite at step " + i);
    }
    verify(ended, "breach never ended without a lid");
    compare(f.breach, null);
    // No surface either: no NaN ceiling, even if re-entry cannot be detected.
    const g = new Swim.Fish(0, 5, 400, 400, 0, 60);
    g.position = Qt.vector3d(0, 0, 0);
    g.velocity = Qt.vector3d(0.5, 0, 0);
    Swim.startBreach(g, 50, 200, function () {
      return 0.5;
    });
    for (let i = 0; i < 60; i++) {
      Swim.breachStep(g, 1 / 62.5, undefined, undefined, walls, 40);
      verify(Number.isFinite(g.position.y), "y non-finite at step " + i);
    }
  }

}
