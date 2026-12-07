import QtQuick
import QtTest 1.0
import "../package/contents/ui/christmasConstants.js" as Christmas
import "../package/contents/ui/christmasPlan.js" as Plan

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
