/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis fish behaviour: clip rotation and the rare proximity attack. Pure
// JS (no KWin, no scene), so the schedule is deterministic and unit-testable.
//
// A fish keeps ONE swim clip until its seeded timer (4-11 s) expires, then it
// picks another clip from its species list. The clip clock itself keeps
// running between changes: a holder only rebuilds when the NAME changes, never
// on every tick (rebuilding per tick would restart the animation forever).
//
// Attack: when two fish are closer than ATTACK_RANGE_BODIES body lengths, the
// faster one may play its one-shot attack clip for 0.6-1 s and then return to
// its scheduled swim clip. A fish attacks at most once per ATTACK_GAP (15-20
// s); species without an attack clip (or with "") never do. The attack only
// changes the CLIP: the swim integrator and the hard non-overlap pass are
// untouched, so the event cannot break the no-overlap guarantee.
//
// The state object is plain data (rng is a closure with its own numeric
// state): the same seed + index always yields the same schedule.

const CLIP_MIN = 4.0;
const CLIP_MAX = 11.0;
const ATTACK_GAP_MIN = 15.0;
const ATTACK_GAP_MAX = 20.0;
const ATTACK_DURATION_MIN = 0.6;
const ATTACK_DURATION_MAX = 1.0;
const ATTACK_RANGE_BODIES = 1.2;
const ATTACK_CHANCE = 0.5;
// Rest schedule: every 18-40 s a fish may drop to the sand for 4-8 s. The
// gap is re-armed on every attempt (accepted or not), so a busy frame cannot
// make rest attempts pile up.
const REST_GAP_MIN = 18.0;
const REST_GAP_MAX = 40.0;
const REST_HOLD_MIN = 4.0;
const REST_HOLD_MAX = 8.0;
// Surge: independent of the cube, a fish sprints for a short seeded window
// every 8-20 s (0.6-1.2 s) at 1.6-2.2x its cruise, then settles back. The
// multiplier scales the speed only: heading, separation and containment never
// read it.
const SURGE_GAP_MIN = 8.0;
const SURGE_GAP_MAX = 20.0;
const SURGE_HOLD_MIN = 0.6;
const SURGE_HOLD_MAX = 1.2;
const SURGE_SPEED_MIN = 1.6;
const SURGE_SPEED_MAX = 2.2;

// Seeded LCG per fish. 'seed' is the aquarium seed, 'index' keeps species of
// the same run out of phase.
function makeRng(seed) {
  let s = (Math.floor(seed) & 0x7fffffff) || 1;
  return {
    next: function () {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 0x80000000;
    }
  };
}

function seedFor(seed, index) {
  const s = Number.isFinite(seed) ? Math.floor(seed) : 0;
  const i = Number.isFinite(index) ? Math.floor(index) : 0;
  return (s * 7919 + i * 131 + 17) & 0x7fffffff;
}

// Fresh rest schedule: seconds until the next attempt and how long the fish
// stays down once it arrives.
function initRest(rng) {
  return {
    next: REST_GAP_MIN + (REST_GAP_MAX - REST_GAP_MIN) * rng.next(),
    hold: REST_HOLD_MIN + (REST_HOLD_MAX - REST_HOLD_MIN) * rng.next()
  };
}

// Fresh surge schedule: seconds until the next sprint and the window the
// multiplier holds once it arrives.
function initSurge(rng) {
  return {
    next: SURGE_GAP_MIN + (SURGE_GAP_MAX - SURGE_GAP_MIN) * rng.next(),
    hold: SURGE_HOLD_MIN + (SURGE_HOLD_MAX - SURGE_HOLD_MIN) * rng.next(),
    mult: SURGE_SPEED_MIN + (SURGE_SPEED_MAX - SURGE_SPEED_MIN) * rng.next()
  };
}

// Fresh schedule: resting clip = clips[0], timer and attack cooldown seeded.
// 'now' is the simulation clock (seconds) shared with the caller.
function init(seed, index, clips, now) {
  const rng = makeRng(seedFor(seed, index));
  const list = Array.isArray(clips) ? clips : [];
  const t = Number.isFinite(now) ? now : 0;
  return {
    rng: rng,
    current: list.length > 0 ? list[0] : "",
    clipIn: CLIP_MIN + (CLIP_MAX - CLIP_MIN) * rng.next(),
    nextAttack: t + ATTACK_GAP_MIN + (ATTACK_GAP_MAX - ATTACK_GAP_MIN) * rng.next(),
    attackUntil: 0,
    rest: initRest(rng),
    surge: initSurge(rng)
  };
}

// Is the next rest attempt due? A missing schedule is never due.
function restDue(state, now) {
  if (state === null || state === undefined || state.rest === null || state.rest === undefined) {
    return false;
  }
  const t = Number.isFinite(now) ? now : 0;
  return t >= state.rest.next;
}

// Consume the attempt: arm the next gap and draw the next hold. Runs even when
// the caller could not start the rest, so attempts never queue up.
// Is the next surge due? A missing schedule is never due.
function surgeDue(state, now) {
  if (state === null || state === undefined || state.surge === null || state.surge === undefined) {
    return false;
  }
  const t = Number.isFinite(now) ? now : 0;
  return t >= state.surge.next;
}

// Consume the surge: arm the next gap and draw the window and multiplier.
// Runs whether or not the caller applies it this tick, so attempts never queue.
function surgeArmed(state, now, rng) {
  if (state === null || state === undefined) {
    return;
  }
  const t = Number.isFinite(now) ? now : 0;
  const draw = rng !== null && rng !== undefined && typeof rng.next === "function" ? rng.next : null;
  if (state.surge === null || state.surge === undefined) {
    state.surge = { next: t, hold: SURGE_HOLD_MIN, mult: SURGE_SPEED_MIN };
  }
  const gap = draw === null ? 0.5 : draw();
  const hold = draw === null ? 0.5 : draw();
  const mult = draw === null ? 0.5 : draw();
  state.surge.next = t + SURGE_GAP_MIN + (SURGE_GAP_MAX - SURGE_GAP_MIN) * gap;
  state.surge.hold = SURGE_HOLD_MIN + (SURGE_HOLD_MAX - SURGE_HOLD_MIN) * hold;
  state.surge.mult = SURGE_SPEED_MIN + (SURGE_SPEED_MAX - SURGE_SPEED_MIN) * mult;
}

// Scheduled jump picker: the scheduler's `in` timer is consumed ONCE per
// call. When it fires, one of the ELIGIBLE indexes is drawn and the timer
// re-arms; an ineligible species can no longer swallow the event (retrying
// around a timer that already re-armed left attempts 2-4 dead). Pure: the
// caller passes the seeded draw and the list of eligible indexes.
function pickEligible(state, eligible, rate, dt, draw) {
  if (state === null || state === undefined) {
    return -1;
  }
  const r = Number.isFinite(rate) ? Math.max(0, Math.min(100, rate)) : 30;
  if (r <= 0) {
    return -1;
  }
  const h = Number.isFinite(dt) ? Math.max(0, dt) : 0;
  const current = Number.isFinite(state.in) ? state.in : 0;
  state.in = current - h;
  if (state.in > 0) {
    return -1;
  }
  state.in = (60 - 0.4 * r) * (0.5 + 0.5 * draw());
  if (!Array.isArray(eligible) || eligible.length === 0) {
    return -1;
  }
  return eligible[Math.floor(draw() * eligible.length) % eligible.length];
}

function restArmed(state, now, rng) {
  if (state === null || state === undefined) {
    return;
  }
  const t = Number.isFinite(now) ? now : 0;
  const draw = rng !== null && rng !== undefined && typeof rng.next === "function" ? rng.next : null;
  if (state.rest === null || state.rest === undefined) {
    state.rest = { next: t, hold: REST_HOLD_MIN };
  }
  const next = draw === null ? 0.5 : draw();
  const hold = draw === null ? 0.5 : draw();
  state.rest.next = t + REST_GAP_MIN + (REST_GAP_MAX - REST_GAP_MIN) * next;
  state.rest.hold = REST_HOLD_MIN + (REST_HOLD_MAX - REST_HOLD_MIN) * hold;
}

function isAttacking(state, now) {
  return state !== null && state !== undefined && state.attackUntil > now;
}

// Proximity test for the attack event: 'bodies' are the fish's full length
// (nose to tail), not the cross-section radius the hard no-overlap pass uses.
// Using the cross-section here would make the 1.2-body window NARROWER than
// the collision minimum, so a strike could never fire in a clean school.
function inAttackRange(distance, lengthA, lengthB) {
  const a = Number.isFinite(lengthA) ? lengthA : 0;
  const b = Number.isFinite(lengthB) ? lengthB : 0;
  const d = Number.isFinite(distance) ? distance : Infinity;
  return d < ATTACK_RANGE_BODIES * Math.max(a, b, 1e-6);
}

// Different clip from the same list (a one-clip species keeps it).
function pickNext(clips, current, rng) {
  if (!Array.isArray(clips) || clips.length === 0) {
    return "";
  }
  if (clips.length === 1) {
    return clips[0];
  }
  const others = clips.filter(function (c) {
    return c !== current;
  });
  if (others.length === 0) {
    return current;
  }
  const i = Math.min(others.length - 1, Math.floor(rng.next() * others.length));
  return others[i];
}

// Advance the swim schedule one tick. Answers the NEW clip name, or "" when
// nothing changes (the common case). An ongoing attack owns the clip: the
// schedule waits for tickAttackEnd.
function tick(state, clips, dt, now) {
  if (state === null || state === undefined) {
    return "";
  }
  if (isAttacking(state, now)) {
    return "";
  }
  const h = Number.isFinite(dt) ? dt : 0;
  state.clipIn -= h;
  if (state.clipIn > 0) {
    return "";
  }
  const next = pickNext(clips, state.current, state.rng);
  if (next === "" || next === state.current) {
    state.clipIn = CLIP_MIN + (CLIP_MAX - CLIP_MIN) * state.rng.next();
    return "";
  }
  state.current = next;
  state.clipIn = CLIP_MIN + (CLIP_MAX - CLIP_MIN) * state.rng.next();
  return next;
}

// One-shot attack when the cooldown allows it. Answers the attack clip name
// or "" (not eligible / no attack clip / lost the coin flip).
function tryAttack(state, attackClip, now) {
  if (state === null || state === undefined) {
    return "";
  }
  if (typeof attackClip !== "string" || attackClip.length === 0) {
    return "";
  }
  if (isAttacking(state, now) || now < state.nextAttack) {
    return "";
  }
  if (state.rng.next() >= ATTACK_CHANCE) {
    return "";
  }
  state.attackUntil = now + ATTACK_DURATION_MIN + (ATTACK_DURATION_MAX - ATTACK_DURATION_MIN) * state.rng.next();
  state.nextAttack = state.attackUntil + ATTACK_GAP_MIN + (ATTACK_GAP_MAX - ATTACK_GAP_MIN) * state.rng.next();
  return attackClip;
}

// End the attack when its window closed. Answers true once (the caller
// restores state.current) and re-arms a fresh swim interval.
function tickAttackEnd(state, now) {
  if (state === null || state === undefined || state.attackUntil <= 0) {
    return false;
  }
  if (now < state.attackUntil) {
    return false;
  }
  state.attackUntil = 0;
  state.clipIn = CLIP_MIN + (CLIP_MAX - CLIP_MIN) * state.rng.next();
  return true;
}
