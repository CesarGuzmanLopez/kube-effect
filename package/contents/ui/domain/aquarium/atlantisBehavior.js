/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis fish behaviour (pure JS): seeded clip rotation, rest, surge and the
// rare proximity attack. Same seed + index, same schedule. An attack only swaps
// the clip name; the holder switches only on a returned NAME change.

const CLIP_MIN = 4;
const CLIP_MAX = 11;
const ATTACK_GAP_MIN = 15;
const ATTACK_GAP_MAX = 20;
const ATTACK_DURATION_MIN = 0.6;
const ATTACK_DURATION_MAX = 1;
const ATTACK_RANGE_BODIES = 1.5;
const ATTACK_CHANCE = 0.5;
// Rest: every 18-40 s a fish may drop to the sand for 4-8 s. The gap re-arms
// on every attempt, accepted or not, so attempts never pile up.
const REST_GAP_MIN = 18;
const REST_GAP_MAX = 40;
const REST_HOLD_MIN = 4;
const REST_HOLD_MAX = 8;
// Surge: a 0.6-1.2 s sprint at 1.6-2.2x cruise every 8-20 s, independent of
// the cube spin. The multiplier scales speed only: heading, separation and
// containment never read it.
const SURGE_GAP_MIN = 8;
const SURGE_GAP_MAX = 20;
const SURGE_HOLD_MIN = 0.6;
const SURGE_HOLD_MAX = 1.2;
const SURGE_SPEED_MIN = 1.6;
const SURGE_SPEED_MAX = 2.2;

// Seeded LCG with private state. seedFor mixes the aquarium seed with the fish
// index so one run's fish stay out of phase.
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

// Fresh rest schedule: gap until the next attempt, hold once down.
function initRest(rng) {
  return {
    next: REST_GAP_MIN + (REST_GAP_MAX - REST_GAP_MIN) * rng.next(),
    hold: REST_HOLD_MIN + (REST_HOLD_MAX - REST_HOLD_MIN) * rng.next()
  };
}

// Fresh surge schedule: gap, hold window and speed multiplier.
function initSurge(rng) {
  return {
    next: SURGE_GAP_MIN + (SURGE_GAP_MAX - SURGE_GAP_MIN) * rng.next(),
    hold: SURGE_HOLD_MIN + (SURGE_HOLD_MAX - SURGE_HOLD_MIN) * rng.next(),
    mult: SURGE_SPEED_MIN + (SURGE_SPEED_MAX - SURGE_SPEED_MIN) * rng.next()
  };
}

// Fresh state: resting clip = clips[0], timers and cooldown seeded.
// 'now' is the shared simulation clock in seconds.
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

// Due check: a missing schedule is never due.
function restDue(state, now) {
  const rest = state?.rest;
  if (rest === null || rest === undefined) {
    return false;
  }
  const t = Number.isFinite(now) ? now : 0;
  return t >= rest.next;
}

// Due check: a missing schedule is never due.
function surgeDue(state, now) {
  const surge = state?.surge;
  if (surge === null || surge === undefined) {
    return false;
  }
  const t = Number.isFinite(now) ? now : 0;
  return t >= surge.next;
}

// Consume the surge: re-arm gap, window and multiplier, whether or not the
// caller applies it this tick.
function surgeArmed(state, now, rng) {
  if (state === null || state === undefined) {
    return;
  }
  const t = Number.isFinite(now) ? now : 0;
  const draw = typeof rng?.next === "function" ? rng.next : null;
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

// Scheduled jump picker: the `in` timer is consumed ONCE per call, so an
// ineligible species cannot swallow the event. The caller passes the seeded
// draw and the eligible indexes.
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

// Consume the rest attempt: re-arm gap and hold. Runs even when the caller
// cannot rest, so attempts never queue up.
function restArmed(state, now, rng) {
  if (state === null || state === undefined) {
    return;
  }
  const t = Number.isFinite(now) ? now : 0;
  const draw = typeof rng?.next === "function" ? rng.next : null;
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

// Attack proximity uses the fish's full length (nose to tail), not the
// cross-section radius of the no-overlap pass: the window must stay wider
// than the 1.4-body collision minimum, else a strike never fires.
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
// nothing changes. An ongoing attack owns the clip: the schedule waits for
// tickAttackEnd.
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

// One-shot attack when the cooldown allows it. Answers the attack clip or ""
// (no clip, cooldown, lost coin flip).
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
    // Re-arm on a lost flip too, so an attempt never retries every tick.
    state.nextAttack = now + ATTACK_GAP_MIN + (ATTACK_GAP_MAX - ATTACK_GAP_MIN) * state.rng.next();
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
