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

  // Grid == scan, exactly (index-ordered accumulation).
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
      compare(Math.abs(sa.position.x - sb.position.x) < 1e-9, true);
      compare(Math.abs(sa.position.y - sb.position.y) < 1e-9, true);
      compare(Math.abs(sa.position.z - sb.position.z) < 1e-9, true);
      compare(Math.abs(sa.yaw - sb.yaw) < 1e-9, true);
    }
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
