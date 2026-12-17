/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisBehavior.js" as Behavior

TestCase {
  name: "AtlantisBehavior"

  function test_init_rest_and_surge_rearm() {
    const state = Behavior.init(7, 0, ["Swim", "Idle"], 10);
    verify(state.current === "Swim");
    verify(state.clipIn >= Behavior.CLIP_MIN && state.clipIn <= Behavior.CLIP_MAX);
    state.rest.next = 20;
    compare(Behavior.restDue(state, 19), false);
    compare(Behavior.restDue(state, 20), true);
    Behavior.restArmed(state, 20, { next: () => 0 });
    verify(state.rest.next > 20);
    state.surge.next = 30;
    compare(Behavior.surgeDue(state, 29), false);
    compare(Behavior.surgeDue(state, 30), true);
    Behavior.surgeArmed(state, 30, { next: () => 1 });
    verify(state.surge.next > 30);
    compare(Behavior.restDue({}, 0), false);
  }

  function test_pick_eligible_consumes_in_timer_before_selection() {
    const state = { in: 2 };
    compare(Behavior.pickEligible(state, [4, 8], 100, 1, () => 0), -1);
    compare(state.in, 1);
    compare(Behavior.pickEligible(state, [4, 8], 100, 1, () => 0), 4);
    verify(state.in > 0);
    compare(Behavior.pickEligible(null, [1], 30, 1, () => 0), -1);
  }

  function test_attack_range_and_clip_lifetime() {
    // The window must stay wider than the 1.4-body collision minimum, else
    // the hard pass separates every pair before a strike can fire.
    verify(Behavior.ATTACK_RANGE_BODIES > 1.4);
    compare(Behavior.inAttackRange(14.9, 10, 8), true);
    compare(Behavior.inAttackRange(15, 10, 8), false);
    const state = Behavior.init(1, 0, ["Swim"], 0);
    state.nextAttack = 0;
    state.rng = { next: () => 0 };
    compare(Behavior.tryAttack(state, "Attack", 0), "Attack");
    verify(Behavior.isAttacking(state, 0.1));
    compare(Behavior.tryAttack(state, "Attack", 0.1), "");
    compare(Behavior.tickAttackEnd(state, state.attackUntil - 0.01), false);
    compare(Behavior.tickAttackEnd(state, state.attackUntil), true);
    compare(Behavior.isAttacking(state, state.attackUntil), false);
    // A lost coin flip re-arms the gap instead of retrying every tick.
    const missed = Behavior.init(2, 0, ["Swim"], 0);
    missed.nextAttack = 0;
    missed.rng = {
      next: () => 0.9
    };
    compare(Behavior.tryAttack(missed, "Attack", 5), "");
    verify(missed.nextAttack > 5);
  }
}
