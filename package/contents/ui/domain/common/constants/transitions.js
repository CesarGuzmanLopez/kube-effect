/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Open/close transition selector (append-last enum in main.xml):
// None keeps the previous behavior, Glide slides/scales/fades, Fold pitches
// the faces outwards, Burn dissolves them with a procedural shader, Slide
// enters/leaves laterally and Zoom scales the whole solid in/out.
const Transition = {
  None: 0,
  Glide: 1,
  Fold: 2,
  Burn: 3,
  Slide: 4,
  Zoom: 5
};

const DEFAULT_TRANSITION = Transition.Glide;

// WindowWobble / WindowDragMove (Bool, factory off). Both require
// WindowLayering; the scene resolves them through Constants.flag.
const DEFAULT_WINDOW_WOBBLE = false;
const DEFAULT_WINDOW_DRAG_MOVE = false;

// Unknown/garbage -> Glide (schema default); only real integers pass.
function transition(value) {
  if (Number.isInteger(value) && value >= Transition.None && value <= Transition.Zoom) {
    return value;
  }
  return DEFAULT_TRANSITION;
}
