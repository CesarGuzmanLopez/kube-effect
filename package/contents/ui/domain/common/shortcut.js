/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure gate for KWin's auto-repeating global shortcut (ShortcutHandler).
// KWin's QAction has autoRepeat enabled and does not expose isAutoRepeat:
// holding Meta+C triggers onActivated again at the keyboard repeat delay
// (~600 ms), which would call toggle() and close the cube right after opening.
// One physical press accepts one activation; the hold ends on a key release
// reaching the view or on the fallback timer when no release arrives (view
// still incubating or already hidden).
const FALLBACK_MS = 1500;
const MIN_TOGGLE_GAP_MS = 300;

// Qt::Key_C (the default shortcut's trigger) and the Meta/Super modifiers:
// releasing one of these ends the shortcut. Other modifier releases (Shift in
// Meta+Shift+C) do not.
const KEY_C = 0x43;
const KEY_META = 0x01000022;
const KEY_SUPER_L = 0x01000053;
const KEY_SUPER_R = 0x01000054;

function createGate() {
  return { held: false, lastToggleMs: 0 };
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

// First activation of a physical press accepts the toggle; auto-repeats
// while the key is held are rejected. Returns true only when to toggle.
function press(gate, now) {
  if (gate.held === true) {
    return false;
  }
  gate.held = true;
  return allowToggle(gate, now);
}

function release(gate) {
  gate.held = false;
}

function isHeld(gate) {
  return gate.held === true;
}

function isReleaseKey(key) {
  return key === KEY_C || key === KEY_META || key === KEY_SUPER_L || key === KEY_SUPER_R;
}
