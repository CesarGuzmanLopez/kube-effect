import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisBehavior.js" as Behavior

// Atlantis fish behaviour: seeded clip rotation and the rare proximity attack.
// Pure JS, no KWin, no scene. Run with qmltestrunner.
TestCase {
  name: "AtlantisBehavior"

  function test_init_deterministic() {
    const a = Behavior.init(42, 3, ["Swimming_Normal", "Swimming_Fast"], 0);
    const b = Behavior.init(42, 3, ["Swimming_Normal", "Swimming_Fast"], 0);
    compare(a.current, b.current);
    compare(a.clipIn, b.clipIn);
    compare(a.nextAttack, b.nextAttack);
    compare(a.current, "Swimming_Normal");
    compare(a.clipIn >= Behavior.CLIP_MIN && a.clipIn <= Behavior.CLIP_MAX, true);
    compare(a.nextAttack >= Behavior.ATTACK_GAP_MIN && a.nextAttack <= Behavior.ATTACK_GAP_MAX, true);
  }

  function test_init_distinct_per_index() {
    const a = Behavior.init(7, 0, ["Swim", "Idle"], 0);
    const b = Behavior.init(7, 1, ["Swim", "Idle"], 0);
    compare(a.clipIn !== b.clipIn || a.nextAttack !== b.nextAttack, true);
  }

  // The clip only changes when the seeded timer expires, never per tick.
  function test_tick_only_changes_on_interval() {
    const state = Behavior.init(11, 2, ["Swimming_Normal", "Swimming_Fast"], 0);
    const first = state.current;
    let changed = 0;
    let now = 0;
    for (let i = 0; i < 120; i++) {
      now += 0.016;
      const c = Behavior.tick(state, ["Swimming_Normal", "Swimming_Fast"], 0.016, now);
      if (c !== "") {
        changed++;
      }
    }
    // ~2 s of ticks: the 4-11 s timer cannot have fired yet.
    compare(changed, 0);
    compare(state.current, first);
    // Run past the first interval: exactly one change, a different clip.
    for (let i = 0; i < 1000; i++) {
      now += 0.016;
      const c = Behavior.tick(state, ["Swimming_Normal", "Swimming_Fast"], 0.016, now);
      if (c !== "") {
        changed++;
        compare(c, state.current);
        compare(c === first, false);
        break;
      }
    }
    compare(changed, 1);
  }

  // A one-clip species keeps its clip forever.
  function test_single_clip_never_changes() {
    const state = Behavior.init(3, 4, ["Swim"], 0);
    let now = 0;
    let changed = 0;
    for (let i = 0; i < 2000; i++) {
      now += 0.016;
      if (Behavior.tick(state, ["Swim"], 0.016, now) !== "") {
        changed++;
      }
    }
    compare(changed, 0);
    compare(state.current, "Swim");
  }

  // pickNext never repeats the current clip while the list has alternatives.
  function test_pick_next_differs() {
    const clips = ["Swimming_Normal", "Swimming_Fast"];
    const rng = Behavior.makeRng(9);
    for (let i = 0; i < 20; i++) {
      const next = Behavior.pickNext(clips, "Swimming_Normal", rng);
      compare(next, "Swimming_Fast");
      compare(Behavior.pickNext(clips, "Swimming_Fast", rng), "Swimming_Normal");
    }
  }

  // Attack: cooldown blocks a second strike, the duration is bounded and the
  // schedule returns to the swim clip on tickAttackEnd. A fake rng forces the
  // coin flip so the test never depends on the seeded draw.
  function test_attack_cooldown_and_end() {
    const state = Behavior.init(5, 1, ["Swimming_Normal", "Swimming_Fast"], 0);
    state.nextAttack = 0;
    state.rng = {
      next: function () {
        return 0; // always win the coin flip, fixed durations
      }
    };
    const clip = Behavior.tryAttack(state, "Attack", 10);
    compare(clip, "Attack");
    compare(Behavior.isAttacking(state, 10), true);
    const until = state.attackUntil;
    compare(until > 10, true);
    compare(until <= 10 + Behavior.ATTACK_DURATION_MAX + 1e-9, true);
    compare(until >= 10 + Behavior.ATTACK_DURATION_MIN - 1e-9, true);
    // While attacking, the swim rotation is paused.
    compare(Behavior.tick(state, ["Swimming_Normal", "Swimming_Fast"], 5, 10.1), "");
    // Cooldown: another strike right after this one is impossible.
    compare(Behavior.tryAttack(state, "Attack", until - 0.1), "");
    compare(Behavior.tickAttackEnd(state, until), true);
    compare(Behavior.isAttacking(state, until), false);
    compare(state.current, "Swimming_Normal");
    // The next attack waits the full gap while the end re-armed a swim timer.
    compare(state.clipIn >= Behavior.CLIP_MIN && state.clipIn <= Behavior.CLIP_MAX, true);
    compare(Behavior.tryAttack(state, "Attack", until + 1), "");
    compare(Behavior.tryAttack(state, "Attack", state.nextAttack + 1e-6), "Attack");
  }

  // The attack window uses the fish LENGTH, not the collision cross-section.
  function test_attack_range_uses_length() {
    compare(Behavior.ATTACK_RANGE_BODIES, 1.2);
    const len = 200;
    compare(Behavior.inAttackRange(0.5 * len, len, len), true);
    compare(Behavior.inAttackRange(1.19 * len, len, len), true);
    compare(Behavior.inAttackRange(1.21 * len, len, len), false);
    // The longer fish of the pair widens the window.
    compare(Behavior.inAttackRange(1.1 * len, len, 1.5 * len), true);
    compare(Behavior.inAttackRange(Number.NaN, len, len), false);
  }

  // Species without an attack clip never strike; an empty name is a no-op.
  function test_attack_without_clip() {
    const state = Behavior.init(1, 0, ["Swim", "Idle"], 0);
    state.nextAttack = 0;
    compare(Behavior.tryAttack(state, "", 100), "");
    compare(Behavior.isAttacking(state, 100), false);
  }

  // Rest schedule: seeded, bounded and deterministic per fish.
  function test_rest_schedule_bounds() {
    for (let seed = 0; seed < 8; seed++) {
      const state = Behavior.init(seed, seed * 3 + 1, ["Swim"], 0);
      compare(state.rest.next >= Behavior.REST_GAP_MIN && state.rest.next <= Behavior.REST_GAP_MAX, true, "seed=" + seed + " next=" + state.rest.next);
      compare(state.rest.hold >= Behavior.REST_HOLD_MIN && state.rest.hold <= Behavior.REST_HOLD_MAX, true, "seed=" + seed + " hold=" + state.rest.hold);
    }
    const a = Behavior.init(42, 3, ["Swim"], 0);
    const b = Behavior.init(42, 3, ["Swim"], 0);
    compare(a.rest.next, b.rest.next);
    compare(a.rest.hold, b.rest.hold);
  }

  // Due only at/after the armed instant.
  function test_rest_due() {
    const state = Behavior.init(42, 2, ["Swim"], 0);
    const next = state.rest.next;
    compare(next > 0, true);
    compare(Behavior.restDue(state, next - 0.001), false);
    compare(Behavior.restDue(state, next), true);
    compare(Behavior.restDue(state, next + 5), true);
    // Defensive: no schedule, never due.
    compare(Behavior.restDue({}, 1e9), false);
    compare(Behavior.restDue(null, 1e9), false);
  }

  // Re-arming consumes the attempt and draws a fresh gap and hold.
  function test_rest_armed() {
    const state = Behavior.init(9, 1, ["Swim"], 0);
    Behavior.restArmed(state, 100, state.rng);
    compare(state.rest.next >= 100 + Behavior.REST_GAP_MIN - 1e-9, true);
    compare(state.rest.next <= 100 + Behavior.REST_GAP_MAX + 1e-9, true);
    compare(state.rest.hold >= Behavior.REST_HOLD_MIN && state.rest.hold <= Behavior.REST_HOLD_MAX, true);
    compare(Behavior.restDue(state, 117), false);
    compare(Behavior.restDue(state, 141), true);
    const first = state.rest.next;
    Behavior.restArmed(state, 100, state.rng);
    // Two consecutive draws differ (the LCG never repeats back to back).
    compare(state.rest.next !== first, true);
    compare(state.rest.next >= 100 + Behavior.REST_GAP_MIN - 1e-9, true);
    compare(state.rest.next <= 100 + Behavior.REST_GAP_MAX + 1e-9, true);
  }
}
