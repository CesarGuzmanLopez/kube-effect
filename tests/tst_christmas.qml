import QtQuick
import QtTest 1.0
import "../package/contents/ui/christmasConstants.js" as Christmas
import "../package/contents/ui/christmasPlan.js" as Plan
import "../package/contents/ui/snowfall.js" as Snow
import "../package/contents/ui/lights.js" as Lights

// Christmas snow globe: seeded plan and the defensive resolvers. Pure JS, no
// scene: the plan answers plain numbers and the delegates only read them.
TestCase {
  name: "ChristmasPlan"

  function test_plan_is_deterministic() {
    const a = Plan.christmasPlan(7, 300, 400, 4, 5, true, true);
    const b = Plan.christmasPlan(7, 300, 400, 4, 5, true, true);
    compare(JSON.stringify(a), JSON.stringify(b));
    const c = Plan.christmasPlan(8, 300, 400, 4, 5, true, true);
    verify(JSON.stringify(a) !== JSON.stringify(c));
  }

  function test_counts_follow_the_knobs() {
    const p = Plan.christmasPlan(3, 300, 400, 6, 9, false, false);
    compare(p.pines.length, 5); // central tree included in "trees"
    compare(p.gifts.length, 9);
    compare(p.snowman, null);
    compare(p.santa, null);
    const q = Plan.christmasPlan(3, 300, 400, 1, 0, true, true);
    compare(q.pines.length, 0);
    compare(q.gifts.length, 0);
    verify(q.snowman !== null && q.santa !== null);
  }

  // Every piece stays inside the footprint and stands on the floor: the base
  // is the piece centre minus half its height, so it lands at -halfY.
  function test_pieces_inside_and_on_the_floor() {
    const inradius = 300;
    const halfY = 400;
    for (const seed of [0, 1, 42, 999]) {
      const p = Plan.christmasPlan(seed, inradius, halfY, 8, 10, true, true);
      const all = [p.central].concat(p.pines, p.gifts, p.snowman !== null ? [p.snowman] : [], p.santa !== null ? [p.santa] : []);
      for (const piece of all) {
        verify(Math.sqrt(piece.x * piece.x + piece.z * piece.z) < inradius, "fuera del sólido: " + piece.path);
        verify(piece.height > 0);
        compare(Math.abs(piece.y - piece.height / 2 + halfY) < 1e-6, true);
      }
    }
  }

  // The decorated tree carries its OWN star in the model, so the plan must not
  // add a second one (the scene showed two stars when it did).
  function test_no_extra_star_piece() {
    const p = Plan.christmasPlan(11, 300, 400, 4, 5, true, true);
    compare(p.star, undefined);
    compare(p.central.x, 0);
    compare(p.central.z, 0);
  }

  function test_flake_count_follows_density() {
    compare(Snow.flakeCount(0), 0);
    compare(Snow.flakeCount(100), Snow.MAX_FLAKES);
    compare(Snow.flakeCount(null), Snow.flakeCount(Snow.DEFAULT_DENSITY));
    compare(Snow.flakeCount(150), Snow.MAX_FLAKES);
  }

  // The pile IS the accumulation: a landed flake rests on the floor and the
  // caller reads the resting share as the settled cap.
  function test_flakes_land_and_rest() {
    const top = 400;
    const floor = -400;
    const st = Snow.makeState(5, 8, 300, top, floor);
    compare(st.length, 8);
    for (const f of st) {
      f.y = floor + 1;
      f.rest = false;
    }
    const r = Snow.step(st, 0.1, 0, 300, top, floor, Snow.lcg(9));
    compare(r.landed, 8);
    compare(r.resting, 8);
    for (const f of st) {
      compare(f.rest, true);
      verify(Math.abs(f.y - (floor + 2)) < 1e-6);
    }
  }

  // A fast spin (the shake) throws the resting pile back into the air.
  function test_shake_relaunches_the_pile() {
    const top = 400;
    const floor = -400;
    const st = Snow.makeState(6, 8, 300, top, floor);
    for (const f of st) {
      f.rest = true;
      f.restLeft = 99;
      f.y = floor + 2;
    }
    const calm = Snow.step(st, 0.05, 0.0, 300, top, floor, Snow.lcg(3));
    compare(calm.resting, 8);
    const shaken = Snow.step(st, 0.05, 1.0, 300, top, floor, Snow.lcg(3));
    compare(shaken.shaken, true);
    compare(shaken.resting, 0);
    for (const f of st) {
      compare(f.rest, false);
      verify(f.y > floor + 2);
    }
  }

  // Realistic flakes: a seeded size per crystal and a sideways wind that only
  // appears while the cube is being shaken.
  function test_flake_size_and_shake_wind() {
    const st = Snow.makeState(12, 20, 300, 400, -400);
    for (const f of st) {
      verify(f.size >= 16 && f.size <= 30);
    }
    // Calm: the horizontal position only sways around the seeded x.
    const calm = Snow.makeState(13, 4, 300, 400, -400);
    const before = calm.map(f => f.x);
    Snow.step(calm, 0.05, 0, 300, 400, -400, Snow.lcg(1));
    for (let i = 0; i < calm.length; ++i) {
      verify(Math.abs(calm[i].x - before[i]) < 1e-9);
    }
    // Shaken: every airborne flake drifts sideways.
    const windy = Snow.makeState(13, 4, 300, 400, -400);
    const x0 = windy.map(f => f.x);
    Snow.step(windy, 0.05, 1, 300, 400, -400, Snow.lcg(1));
    let moved = 0;
    for (let i = 0; i < windy.length; ++i) {
      if (windy[i].x > x0[i] + 1e-6) {
        moved += 1;
      }
    }
    verify(moved > 0);
  }

  // Light string: the blink patterns are pure and deterministic.
  function test_light_modes() {
    compare(Lights.lightMode("garbage"), Lights.MODE_DEFAULT);
    compare(Lights.lightMode(99), Lights.MODE_TWINKLE);
    compare(Lights.lightMode(-3), Lights.MODE_STEADY);
    // Steady: every bulb lit at any phase.
    for (const i of [0, 3, 11]) {
      compare(Lights.bulbLit(i, 12, 0.7, Lights.MODE_STEADY), true);
    }
    // Blink: the whole string shares the state and it toggles over a period.
    compare(Lights.bulbLit(0, 12, 0.2, Lights.MODE_BLINK), Lights.bulbLit(7, 12, 0.2, Lights.MODE_BLINK));
    verify(Lights.bulbLit(0, 12, 0.2, Lights.MODE_BLINK) !== Lights.bulbLit(0, 12, 0.2 + Lights.BLINK_PERIOD / 2, Lights.MODE_BLINK));
    // Chase: exactly two bulbs lit and the head advances with the phase.
    function litAt(phase) {
      let n = 0;
      for (let i = 0; i < 16; ++i) {
        if (Lights.bulbLit(i, 16, phase, Lights.MODE_CHASE)) {
          n += 1;
        }
      }
      return n;
    }
    compare(litAt(0.0), 3);
    compare(litAt(1.0), 3);
    // One step later the head has moved and bulb 0 goes dim.
    compare(Lights.bulbLit(0, 16, 0.0, Lights.MODE_CHASE), true);
    verify(Lights.bulbLit(0, 16, 0.0, Lights.MODE_CHASE) !== Lights.bulbLit(0, 16, Lights.CHASE_STEP * 6, Lights.MODE_CHASE));
    // Twinkle: deterministic for the same phase, and it does not light all.
    compare(Lights.bulbLit(3, 16, 2.5, Lights.MODE_TWINKLE), Lights.bulbLit(3, 16, 2.5, Lights.MODE_TWINKLE));
    let on = 0;
    for (let i = 0; i < 16; ++i) {
      if (Lights.bulbLit(i, 16, 2.5, Lights.MODE_TWINKLE)) {
        on += 1;
      }
    }
    verify(on > 0 && on < 16);
  }

  function test_resolvers_clamp_and_default() {
    compare(Christmas.christmasTrees(4), 4);
    compare(Christmas.christmasTrees(99), Christmas.CHRISTMAS_TREES_MAX);
    compare(Christmas.christmasTrees(-5), 0);
    compare(Christmas.christmasTrees("garbage"), Christmas.DEFAULT_CHRISTMAS_TREES);
    compare(Christmas.christmasTrees(null), Christmas.DEFAULT_CHRISTMAS_TREES);
    compare(Christmas.christmasGifts(2.6), 3);
    compare(Christmas.christmasSnow(150), 100);
    compare(Christmas.christmasSnow(undefined), Christmas.DEFAULT_CHRISTMAS_SNOW);
    compare(Christmas.christmasSnowman(false), false);
    compare(Christmas.christmasSnowman("garbage"), Christmas.DEFAULT_CHRISTMAS_SNOWMAN);
    compare(Christmas.christmasSanta("true"), true);
    compare(Christmas.christmasSanta(undefined), Christmas.DEFAULT_CHRISTMAS_SANTA);
    compare(Christmas.christmasLights(0), false);
    compare(Christmas.christmasGround(null), Christmas.DEFAULT_CHRISTMAS_GROUND);
    compare(Christmas.christmasSeed(999999), 999999);
    compare(Christmas.christmasSeed(2000000), 999999);
    compare(Christmas.christmasSeed("x"), Christmas.DEFAULT_CHRISTMAS_SEED);
  }
}
