import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisSwim.js" as Swim

// Classic Boids (the original feel): px/tick at 62.5 Hz, three soft forces,
// continuous wall repulsion, smooth turn limit. Pure JS, offscreen.
TestCase {
  name: "AtlantisSwim"

  function test_set_seed_deterministic() {
    Swim.setSeed(42);
    const a = Swim.frandom();
    Swim.setSeed(42);
    const b = Swim.frandom();
    compare(a, b);
  }

  function test_fish_speed_seeded_in_range() {
    const f = new Swim.Fish(0, 1, 100, 100, 0, 60);
    compare(f.speed >= Swim.MIN_SPEED && f.speed <= Swim.MAX_SPEED, true);
  }

  function test_step_returns_state() {
    const f = new Swim.Fish(0, 1, 100, 100, 0, 60);
    const s = Swim.step(f, [], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(typeof s.position, "object");
    compare(typeof s.yaw, "number");
    compare(typeof s.pitch, "number");
    compare(typeof s.speed, "number");
  }

  function test_step_keeps_fish_inside_walls() {
    const f = new Swim.Fish(0, 1, 100, 100, 0, 60);
    const s = Swim.step(f, [], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(Math.abs(s.position.x) <= 90, true);
    compare(Math.abs(s.position.z) <= 90, true);
  }

  function test_separation_repels_close_fish() {
    Swim.setSeed(7);
    const a = new Swim.Fish(0, 7, 100, 100, 0, 60);
    a.position = Qt.vector3d(0, 0, 0);
    a.velocity = Qt.vector3d(0, 0, 0);
    const b = new Swim.Fish(1, 7, 100, 100, 0, 60);
    b.position = Qt.vector3d(0.01, 0, 0);
    b.velocity = Qt.vector3d(0, 0, 0);
    const s = Swim.step(a, [b], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(s.position.x < 0, true);
  }

  function test_alignment_matches_neighbor() {
    Swim.setSeed(3);
    const a = new Swim.Fish(0, 3, 100, 100, 0, 60);
    a.position = Qt.vector3d(0, 0, 0);
    a.velocity = Qt.vector3d(0, 0, 0);
    const b = new Swim.Fish(1, 3, 100, 100, 0, 60);
    b.position = Qt.vector3d(60, 0, 0);
    b.velocity = Qt.vector3d(2, 0, 0);
    const s = Swim.step(a, [b], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(s.velocity.x > 0, true);
  }

  function test_cohesion_moves_toward_neighbor() {
    Swim.setSeed(5);
    const a = new Swim.Fish(0, 5, 100, 100, 0, 60);
    a.position = Qt.vector3d(0, 0, 0);
    a.velocity = Qt.vector3d(0, 0, 0);
    const b = new Swim.Fish(1, 5, 100, 100, 0, 60);
    b.position = Qt.vector3d(60, 0, 0);
    b.velocity = Qt.vector3d(0, 0, 0);
    const s = Swim.step(a, [b], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(s.position.x > 0, true);
  }

  function test_wall_repulsion_pushes_inward() {
    Swim.setSeed(1);
    const f = new Swim.Fish(0, 1, 100, 100, 0, 60);
    f.position = Qt.vector3d(85, 0, 0);
    f.velocity = Qt.vector3d(1, 0, 0);
    const origVx = f.velocity.x;
    const s = Swim.step(f, [], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1);
    compare(s.velocity.x < origVx, true);
  }

  // Polygon / drum containment: soft repulsion + safety projection.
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

  function test_speed_multiplier_scales() {
    const f = new Swim.Fish(0, 1, 100, 100, 0, 60);
    f.velocity = Qt.vector3d(1, 0, 0);
    const s1 = Swim.step(f, [], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 1.0);
    const f2 = new Swim.Fish(0, 1, 100, 100, 0, 60);
    f2.speed = f.speed;
    f2.position = Qt.vector3d(s1.position.x, s1.position.y, s1.position.z);
    f2.velocity = Qt.vector3d(1, 0, 0);
    const s2 = Swim.step(f2, [], {
      halfX: 100,
      halfZ: 100
    }, 0, 60, 2.0);
    compare(s2.speed > s1.speed, true);
  }

  // The knob is a real scale: the same fish covers ~2x the distance at
  // multiplier 2, with no clamp saturation at either end.
  function test_speed_multiplier_scales_distance() {
    const walls = {
      halfX: 2000,
      halfZ: 2000,
      yMin: -1000,
      yMax: 1000
    };
    const a = new Swim.Fish(0, 11, 400, 400, 0, 60);
    const b = new Swim.Fish(0, 11, 400, 400, 0, 60);
    // Same seeded swim state in both (the constructor draws from the shared
    // RNG, so two constructions are NOT identical), and a doubled initial
    // velocity: with a linear multiplier the whole trajectory doubles.
    b.speed = a.speed;
    b.speedPeriod = a.speedPeriod;
    b.speedPhase = a.speedPhase;
    b.wph = a.wph.slice();
    b.wf = a.wf.slice();
    b.yaw = a.yaw;
    b.pitch = a.pitch;
    b.clock = a.clock;
    a.position = Qt.vector3d(0, 0, 0);
    b.position = Qt.vector3d(0, 0, 0);
    a.velocity = Qt.vector3d(1, 0, 0);
    b.velocity = Qt.vector3d(2, 0, 0);
    for (let i = 0; i < 60; i++) {
      Swim.step(a, [], walls, 0, 60, 1, 70, null, 0.016);
      Swim.step(b, [], walls, 0, 60, 2, 70, null, 0.016);
    }
    const da = Math.sqrt(a.position.x * a.position.x + a.position.y * a.position.y + a.position.z * a.position.z);
    const db = Math.sqrt(b.position.x * b.position.x + b.position.y * b.position.y + b.position.z * b.position.z);
    compare(da > 10, true);
    compare(Math.abs(db - 2 * da) < 1e-3 * 2 * da, true);
  }

  // Orientation: nose along velocity for every forward axis (no reverse).
  function test_heading_to_yaw() {
    function worldForward(axis, phi) {
      const th = Swim.headingToYawDeg(phi, axis) * Math.PI / 180;
      const c = Math.cos(th), s = Math.sin(th);
      if (axis === "Xp")
        return [c, -s];
      if (axis === "Xm")
        return [-c, s];
      if (axis === "Zm")
        return [-s, -c];
      return [s, c];
    }
    for (const axis of ["Xp", "Xm", "Zp", "Zm"]) {
      for (let phi = 0; phi < 360; phi += 30) {
        const f = worldForward(axis, phi);
        const v = [Math.cos(phi * Math.PI / 180), Math.sin(phi * Math.PI / 180)];
        const dot = f[0] * v[0] + f[1] * v[1];
        compare(dot > 0.99, true);
      }
    }
  }

  // A fish pinned at the band edge must not keep a constant nose-up pitch.
  function test_pitch_settles_when_pinned() {
    const f = new Swim.Fish(0, 4, 300, 300, 0, 60, 1);
    const walls = {
      halfX: 300,
      halfZ: 300,
      yMin: -100,
      yMax: 100
    };
    f.position = Qt.vector3d(0, 100, 0);
    f.velocity = Qt.vector3d(1, 0.5, 0);
    for (let i = 0; i < 120; i++) {
      Swim.step(f, [], walls, 0, 60, 1, 70);
    }
    compare(Math.abs(f.pitch) < 8 * Math.PI / 180, true);
  }

  // Two fish born in the same spot never share the same space: the hard
  // pass pushes them apart to the body-scaled minimum and re-contains them.
  function test_resolve_overlaps_separates() {
    const f0 = new Swim.Fish(0, 1, 300, 300, 0, 60, 1);
    const f1 = new Swim.Fish(1, 2, 300, 300, 0, 60, 1);
    f0.position = Qt.vector3d(10, 0, 0);
    f1.position = Qt.vector3d(10, 0, 0);
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -100, yMax: 100, surfaceY: 100, topY: 200, perception: 150 };
    const fixed = Swim.resolveOverlaps([f0, f1], walls, [70, 70]);
    compare(fixed > 0, true);
    const d = f1.position.minus(f0.position);
    compare(Math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z) >= 97, true);
  }

  // Already-separated fish are left untouched.
  function test_resolve_overlaps_keeps_far_pairs() {
    const f0 = new Swim.Fish(0, 3, 300, 300, 0, 60, 1);
    const f1 = new Swim.Fish(1, 4, 300, 300, 0, 60, 1);
    f0.position = Qt.vector3d(-200, 0, 0);
    f1.position = Qt.vector3d(200, 0, 0);
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -100, yMax: 100, surfaceY: 100, topY: 200, perception: 150 };
    compare(Swim.resolveOverlaps([f0, f1], walls, [70, 70]), 0);
    compare(f0.position.x, -200);
    compare(f1.position.x, 200);
  }

  // 40 fish in a just-enough volume: after 5 simulated seconds the hard pass
  // must keep every pair above 0.8 * the body-scaled minimum (20 % slack; the
  // pass itself aims at the full minSep).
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
      for (let i = 0; i < 40; i++) {
        Swim.step(fish[i], fish, walls, 0, 60, 1, body, grid, dt);
      }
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

  function test_max_fish_is_40() {
    compare(Swim.MAX_FISH, 40);
  }

  function test_proportions_deterministic() {
    const a = Swim.fishProportions(3, 42);
    const b = Swim.fishProportions(3, 42);
    compare(a.height, b.height);
    compare(a.width, b.width);
    compare(a.length, b.length);
  }

  function test_proportions_ranges() {
    for (let i = 0; i < 40; i++) {
      const p = Swim.fishProportions(i, 7);
      compare(p.height >= 0.7 && p.height <= 1.3, true);
      compare(p.width >= 0.6 && p.width <= 1.4, true);
      compare(p.length >= 0.8 && p.length <= 1.2, true);
    }
  }

  // Grid == scan: the behaviours are order-independent sums and the grid path
  // no longer sorts its neighbour list, so the results differ by float
  // summation order only (1e-6 tolerance, not exact equality).
  function test_grid_matches_full_scan() {
    function school() {
      Swim.setSeed(11);
      const arr = [];
      for (let i = 0; i < 12; i++) {
        arr.push(new Swim.Fish(i, 11 + i, 300, 300, 0, 60));
      }
      return arr;
    }
    const A = school();
    const B = school();
    const walls = {
      halfX: 300,
      halfZ: 300
    };
    for (let i = 0; i < 12; i++) {
      const grid = Swim.buildGrid(A, 200);
      const sa = Swim.step(A[i], A, walls, 0, 60, 1, 40, grid);
      const sb = Swim.step(B[i], B, walls, 0, 60, 1, 40);
      compare(Math.abs(sa.position.x - sb.position.x) < 1e-6, true);
      compare(Math.abs(sa.position.y - sb.position.y) < 1e-6, true);
      compare(Math.abs(sa.position.z - sb.position.z) < 1e-6, true);
      compare(Math.abs(sa.yaw - sb.yaw) < 1e-6, true);
    }
  }

  // The neighbour list is order-free and reuses one scratch array: assert the
  // SET, not the order, and the scratch identity.
  function test_grid_neighbors_direct() {
    Swim.setSeed(21);
    const a = new Swim.Fish(0, 1, 100, 100, 0, 60);
    const b = new Swim.Fish(1, 2, 100, 100, 0, 60);
    const c = new Swim.Fish(2, 3, 100, 100, 0, 60);
    const far = new Swim.Fish(3, 4, 100, 100, 0, 60);
    a.position = Qt.vector3d(0, 0, 0);
    b.position = Qt.vector3d(50, 0, 0);
    c.position = Qt.vector3d(0, 0, 50);
    far.position = Qt.vector3d(500, 0, 0);
    const grid = Swim.buildGrid([a, b, c, far], 100);
    const got = Swim.gridNeighbors(grid, Qt.vector3d(0, 0, 0), 60);
    const seen = [];
    for (let i = 0; i < got.length; i++) {
      seen.push(got[i].index);
    }
    seen.sort((x, y) => x - y);
    compare(seen.join(","), "0,1,2");
    // Scratch list: the same array comes back re-filled (consume before reuse).
    verify(Swim.gridNeighbors(grid, Qt.vector3d(0, 0, 0), 60) === got);
  }

  function test_bank_angle() {
    // Sign follows the turn; tiny rates stay level.
    compare(Swim.bankAngle(30), 7.5);
    compare(Swim.bankAngle(-30), -7.5);
    compare(Swim.bankAngle(10), 0);
    compare(Swim.bankAngle(-10), 0);
    compare(Swim.bankAngle(0), 0);
    // The clamp holds at +-18 deg.
    compare(Swim.bankAngle(1000), 18);
    compare(Swim.bankAngle(-1000), -18);
    compare(Swim.bankAngle(NaN), 0);
  }

  // The stride clock passes 66-132 ms: the integrator must move the same
  // px/s as the 16 ms tick (the old 50 ms clamp silently slowed it).
  function test_step_stride_dt_keeps_px_s() {
    const walls = {
      halfX: 10000,
      halfZ: 10000,
      yMin: -2000,
      yMax: 2000,
      surfaceY: 2000
    };

    function distancePerSecond(dt) {
      Swim.setSeed(3);
      const f = new Swim.Fish(0, 3, 10000, 10000, 0, 60);
      f.position = Qt.vector3d(0, 0, 0);
      f.speed = 1;
      f.velocity = Qt.vector3d(1, 0, 0);
      f.yaw = 0;
      f.pitch = 0;
      // No wander, no anchor, no neighbours: the desired direction equals the
      // current velocity, so the displacement is exactly speed x elapsed.
      f.wf = [0, 0, 0];
      f.wph = [0, 0, 0];
      f.anchor = null;
      const before = f.position.x;
      Swim.step(f, [], walls, 0, 60, 1, 40, null, dt);
      return (f.position.x - before) / dt;
    }
    const base = distancePerSecond(1 / 62.5);
    verify(Math.abs(distancePerSecond(0.066) - base) < 1e-6);
    verify(Math.abs(distancePerSecond(0.132) - base) < 1e-6);
    // The reference speed is the 62.5 Hz tick: cruise 1 x 62.5 px/s.
    verify(Math.abs(base - 62.5) < 1e-6);
  }

  // Breach (optional, off by default): parabola, apex, reentry, walls.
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
      topY: 244
    };
    let apex = -1e9;
    let tUp = 0;
    let tDown = 0;
    let out = false;
    for (let i = 0; i < 400; i++) {
      const before = f.position.y;
      const still = Swim.breachStep(f, 0.016, 50, 244, walls, 70);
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
      compare(f.position.y <= 244, true);
      if (!still) {
        break;
      }
    }
    compare(out, true);
    compare(apex > 50 + 300 * 0.09, true);
    compare(apex < 50 + 300 * 0.21, true);
    compare(Math.abs(tUp - tDown) < 0.05, true);
    compare(f.breach, null);
    // Re-entry: a shallow diagonal on the heading it came in with (a third of
    // the cruise down), never the fall's own speed, plus the keep-your-line
    // window.
    const drop = cruiseBefore * 0.35;
    compare(Math.abs(f.velocity.y + drop) < 1e-6, true);
    compare(Math.abs(f.speed - Math.sqrt(cruiseBefore * cruiseBefore + drop * drop)) < 1e-6, true);
    compare(f.velocity.x > 0, true);
    compare(f.pitch > 0, true); // nose down on the way in
    compare(f.regain > 0, true);
  }

  // Alignment is LOCAL: a distant neighbour must not pull the heading (the old
  // whole-pool average made every fish share one rumbo and turn together).
  function test_alignment_only_near_neighbours() {
    Swim.setSeed(9);
    const a = new Swim.Fish(0, 9, 100, 100, 0, 60);
    a.position = Qt.vector3d(0, 0, 0);
    a.velocity = Qt.vector3d(0, 0, 0);
    const far = new Swim.Fish(1, 9, 100, 100, 0, 60);
    far.position = Qt.vector3d(5000, 0, 0);
    far.velocity = Qt.vector3d(2, 0, 0);
    const away = {
      x: 0,
      y: 0,
      z: 0
    };
    Swim.alignment(a, [far], away, 140);
    compare(away.x, 0);
    compare(away.z, 0);
    const near = new Swim.Fish(2, 9, 100, 100, 0, 60);
    near.position = Qt.vector3d(40, 0, 0);
    near.velocity = Qt.vector3d(2, 0, 0);
    const close = {
      x: 0,
      y: 0,
      z: 0
    };
    Swim.alignment(a, [near], close, 140);
    compare(close.x > 0, true);
  }

  function test_breach_scheduler_seeded_and_sparse() {
    function run(seed) {
      let s = seed;
      function draw() {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        return s / 0x80000000;
      }
      const st = {
        in: 0.01
      };
      const pick = Swim.breachSchedulerTick(st, 0.016, 30, 5, draw);
      const again = Swim.breachSchedulerTick(st, 0.016, 30, 5, draw);
      return {
        pick: pick,
        again: again,
        gap: st.in
      };
    }
    const a = run(77);
    const b = run(77);
    compare(a.pick, b.pick);
    compare(a.pick >= 0 && a.pick < 5, true);
    compare(a.again, -1);
    const st = {
      in: 0.01
    };
    compare(Swim.breachSchedulerTick(st, 0.016, 0, 5, function () {
      return 0.5;
    }), -1);
  }

  function test_splash_pick_idle_only() {
    const states = [
      {
        delay: 0
      },
      {
        delay: 5
      },
      {
        delay: 0
      },
      {
        delay: 3
      }
    ];
    const p = Swim.splashPick(states, 3);
    compare(p.length, 2);
    compare(p[0], 1);
    compare(p[1], 3);
  }

  // Poisson spawn: min pair distance, centre exclusion, spread over footprint.
  function test_spawn_poisson() {
    let s = 99;
    function draw() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 0x80000000;
    }
    const walls = {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    };
    const pts = Swim.spawnPoisson(walls, 10, 70, draw);
    compare(pts.length, 10);
    for (let i = 0; i < pts.length; i++) {
      const rad = Math.sqrt(pts[i].x * pts[i].x + pts[i].z * pts[i].z);
      compare(rad >= 0.25 * 350 - 1e-6, true);
      for (let j = i + 1; j < pts.length; j++) {
        const d = Math.sqrt((pts[i].x - pts[j].x) * (pts[i].x - pts[j].x) + (pts[i].z - pts[j].z) * (pts[i].z - pts[j].z));
        compare(d >= 0.9 * 70 - 1e-6, true);
      }
    }
  }

  // Renormalisation: a fish with cancelled forces still cruises (no parking).
  function test_renorm_never_parks() {
    const f = new Swim.Fish(0, 3, 300, 300, 0, 60, 1);
    f.position = Qt.vector3d(0, 0, 0);
    f.velocity = Qt.vector3d(0, 0, 0);
    const walls = {
      halfX: 300,
      halfZ: 300,
      yMin: -100,
      yMax: 100
    };
    const s = Swim.step(f, [], walls, 0, 60, 1, 70, null, 0.016);
    compare(s.speed >= Swim.MIN_SPEED, true);
    const v = Math.sqrt(f.velocity.x * f.velocity.x + f.velocity.y * f.velocity.y + f.velocity.z * f.velocity.z);
    compare(v >= Swim.MIN_SPEED - 1e-6, true);
  }

  // Containment uses the body's horizontal radius: a big fish stays its own
  // radius away from every face, so the head and the tail stay inside.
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

  // The vertical clamp keeps the body inside the column: the floor raises y
  // and the water surface lowers it by the fish's half height.
  function test_clamp_position_half_height_limits() {
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -400, yMax: 300, surfaceY: 200, topY: 400 };
    const up = Swim.clampPosition(Qt.vector3d(0, 1000, 0), walls, 0, 0, undefined, 40);
    const down = Swim.clampPosition(Qt.vector3d(0, -1000, 0), walls, 0, 0, undefined, 40);
    compare(up.y, 160);
    compare(down.y, -360);
  }

  // Rest: a fish 200 px above the spot drops there in ~2 s at the descent
  // speed (a third of the cruise), holds still and then hands control back.
  function test_rest_descent_hold_and_release() {
    const walls = { sides: 4, apothem: 500, azimuth0: 0, yMin: -400, yMax: 400, surfaceY: 400, topY: 500 };
    const f = new Swim.Fish(0, 5, 500, 500, 0, 60, 1);
    // A fast cruise keeps the 200 px drop near two seconds: the descent covers
    // 0.35 * cruise * 62.5 px per second.
    f.speed = 200 / (Swim.REST_SPEED_SHARE * 62.5 * 2);
    f.position = Qt.vector3d(0, -60 + 200, 0);
    f.yaw = 1.234;
    const rest = { x: 0, y: -60, z: 0, phase: "descend", start: 0, hold: 4, holdLeft: 4, until: 0 };
    const dt = 1 / 62.5;
    const cap = f.speed * Swim.REST_SPEED_SHARE + 1e-3;
    let t = 0;
    let guard = 0;
    while (rest.phase !== "hold" && guard < 5000) {
      const px = f.position.x;
      const py = f.position.y;
      const pz = f.position.z;
      compare(Swim.restStep(f, rest, walls, 10, dt), true);
      const mx = f.position.x - px;
      const my = f.position.y - py;
      const mz = f.position.z - pz;
      const moved = Math.sqrt(mx * mx + my * my + mz * mz);
      compare(moved <= cap, true, "moved=" + moved + " t=" + t);
      t += dt;
      guard++;
    }
    compare(rest.phase, "hold");
    compare(Math.abs(f.position.y - rest.y) <= Swim.REST_ARRIVE + 1e-3, true);
    compare(t >= 1.8 && t <= 2.1, true, "descent t=" + t);
    // Holding zeroes the motion and levels the nose; the heading is kept.
    compare(f.velocity.x, 0);
    compare(f.velocity.y, 0);
    compare(f.velocity.z, 0);
    compare(f.pitch, 0);
    compare(f.yaw, 1.234);
    // The hold owns the fish for its full duration, then releases it.
    const held = f.position;
    let holdT = 0;
    let alive = true;
    while (alive && holdT < 20) {
      alive = Swim.restStep(f, rest, walls, 10, dt);
      if (alive) {
        holdT += dt;
      }
    }
    compare(alive, false);
    compare(holdT >= 4 - 2 * dt && holdT <= 4 + 2 * dt, true, "hold=" + holdT);
    compare(Math.abs(f.position.x - held.x) < 1e-3, true);
    compare(Math.abs(f.position.y - held.y) < 1e-3, true);
    compare(Math.abs(f.position.z - held.z) < 1e-3, true);
  }

  // The descent noses down: a drop below the fish gives a positive (nose-down)
  // pitch, the same sign the pose writer consumes.
  function test_rest_descent_noses_down() {
    const walls = { sides: 4, apothem: 500, azimuth0: 0, yMin: -400, yMax: 400, surfaceY: 400, topY: 500 };
    const f = new Swim.Fish(0, 5, 500, 500, 0, 60, 1);
    f.position = Qt.vector3d(0, 100, 0);
    const rest = { x: 0, y: -100, z: 0, phase: "descend", start: 0, hold: 4, holdLeft: 4, until: 0 };
    compare(Swim.restStep(f, rest, walls, 10, 1 / 62.5), true);
    compare(f.pitch > 0, true);
    compare(f.position.y < 100, true);
  }

  // A spot outside the drum is unreachable: the fish settles on the face and
  // never crosses the wall on the way down.
  function test_rest_stays_inside_walls() {
    const walls = { cylinder: true, radius: 300, azimuth0: 0, yMin: -100, yMax: 100, surfaceY: 100, topY: 150 };
    const f = new Swim.Fish(0, 6, 300, 300, 0, 60, 1);
    f.speed = 10;
    f.position = Qt.vector3d(0, 0, 0);
    const rest = { x: 10000, y: 0, z: 10000, phase: "descend", start: 0, hold: 4, holdLeft: 4, until: 0 };
    let held = false;
    for (let i = 0; i < 600; i++) {
      Swim.restStep(f, rest, walls, 10, 1 / 62.5);
      const rho = Math.sqrt(f.position.x * f.position.x + f.position.z * f.position.z);
      compare(rho <= 300 - 6 + 1e-2, true, "rho=" + rho);
      if (rest.phase === "hold") {
        held = true;
        break;
      }
    }
    compare(held, true);
  }

  // A spot the overlap pass will not let a big body hold settles after three
  // stalled ticks instead of descending forever.
  function test_rest_settles_when_blocked() {
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -100, yMax: 100, surfaceY: 100, topY: 150 };
    const f = new Swim.Fish(0, 8, 300, 300, 0, 60, 1);
    f.position = Qt.vector3d(0, 0, 0);
    const rest = { x: 280, y: 0, z: 0, phase: "descend", start: 0, hold: 4, holdLeft: 4, until: 0 };
    let settled = false;
    for (let i = 0; i < 50; i++) {
      // The hard pass clamps a big body inside the face after every tick.
      f.position = Qt.vector3d(200, f.position.y, 0);
      const alive = Swim.restStep(f, rest, walls, 10, 1 / 62.5);
      if (rest.phase === "hold") {
        settled = true;
        break;
      }
      compare(alive, true);
    }
    compare(settled, true);
    compare(rest.stall >= 3, true);
  }

  // A garbage spot is refused and never poisons the position.
  function test_rest_rejects_garbage() {
    const walls = { sides: 4, apothem: 300, azimuth0: 0, yMin: -100, yMax: 100, surfaceY: 100, topY: 150 };
    const f = new Swim.Fish(0, 2, 300, 300, 0, 60, 1);
    f.position = Qt.vector3d(10, 20, 30);
    compare(Swim.restStep(f, { x: NaN, y: 0, z: 0, phase: "descend" }, walls, 10, 1 / 62.5), false);
    compare(f.position.x, 10);
    compare(f.position.y, 20);
    compare(f.position.z, 30);
    compare(Swim.restStep(f, null, walls, 10, 1 / 62.5), false);
    compare(f.position.x, 10);
  }

  // Tangential steering keeps speed while turning parallel near a wall.
  function test_tangential_steering_keeps_speed() {
    const f = new Swim.Fish(0, 5, 350, 350, 0, 60, 1);
    f.position = Qt.vector3d(330, 0, 0);
    f.velocity = Qt.vector3d(1.2, 0, 0.3);
    const before = Math.sqrt(f.velocity.x * f.velocity.x + f.velocity.z * f.velocity.z);
    const st = Swim.tangentialSteer(f, {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    });
    compare(st.x !== 0 || st.z !== 0, true);
    const vx = f.velocity.x + st.x;
    const vz = f.velocity.z + st.z;
    const after = Math.sqrt(vx * vx + vz * vz);
    compare(Math.abs(after - before) < 0.2 * before, true);
  }
}
