/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure gate for KWin's auto-repeating global shortcut (ShortcutHandler).
// KWin's QAction has autoRepeat enabled and does not expose isAutoRepeat:
// holding Meta+C triggers onActivated again at the keyboard repeat delay
// (~600 ms), which would call toggle() and close the cube right after opening.
// One physical press accepts one activation. A key release delivered to the
// view does not re-arm the gate: a scene stall (~600-1200 ms) can queue the
// release before KGlobalAccel's late Repeated arrives. The gate stays shut
// until the fallback timer (1500 ms after the last activation) or a new press
// past the repeat window.
const FALLBACK_MS = 1500;
const REPEAT_WINDOW_MS = 1200;
const MIN_TOGGLE_GAP_MS = 300;

// Qt::Key_C (the default shortcut's trigger) and the Meta/Super modifiers:
// releasing one of these ends the shortcut. Other modifier releases (Shift in
// Meta+Shift+C) do not.
const KEY_C = 0x43;
const KEY_META = 0x01000022;
const KEY_SUPER_L = 0x01000053;
const KEY_SUPER_R = 0x01000054;

function createGate() {
  return { held: false, released: false, lastToggleMs: 0, lastActivationMs: 0 };
}

// Minimum spacing between accepted toggles, whatever triggered them
// (shortcut, edge action or swipe). The clock only advances when accepted.
function allowToggle(gate, now) {
  if (gate.lastToggleMs > 0 && now - gate.lastToggleMs < MIN_TOGGLE_GAP_MS) {
    return false;
  }
  gate.lastToggleMs = now;
  return true;
}

// First activation of a physical press accepts the toggle. Repeats are
// rejected while the key is down, and even after a release until the repeat
// window has passed (the release can be queued before a late Repeated).
function press(gate, now) {
  if (gate.held === true && (gate.released !== true || now - gate.lastActivationMs < REPEAT_WINDOW_MS)) {
    return false;
  }
  gate.held = true;
  gate.released = false;
  gate.lastActivationMs = now;
  return allowToggle(gate, now);
}

// Marks the physical key as released. Does not re-arm: the fallback timer
// expires the hold once the repeat window has passed.
function release(gate) {
  gate.released = true;
}

// Fallback timer entry point, 1500 ms after the last activation.
function expire(gate) {
  gate.held = false;
  gate.released = false;
}

function isHeld(gate) {
  return gate.held === true;
}

function isReleased(gate) {
  return gate.released === true;
}

function isReleaseKey(key) {
  return key === KEY_C || key === KEY_META || key === KEY_SUPER_L || key === KEY_SUPER_R;
}
