/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers

const finiteOr = Helpers.finiteOr;

// Screen edge action (append-last enum in main.xml): what a reserved edge or
// corner does. None keeps the edge unmanaged.
const EdgeAction = {
  None: 0,
  ToggleCube: 1,
  PreviousDesktop: 2,
  NextDesktop: 3
};

// Which screen edge the EdgeAction listens on (append-last enum).
const EdgeSide = {
  Top: 0,
  Bottom: 1,
  Left: 2,
  Right: 3
};

const DEFAULT_DRAG_INERTIA = true;
const DEFAULT_WHEEL_ROTATE = false;
const DEFAULT_EDGE_ACTION = EdgeAction.None;
const DEFAULT_EDGE_SIDE = EdgeSide.Left;
const DEFAULT_GESTURES_ON = false;
// WallMode (Bool, factory off): 2D grid/wall layout; reuses CubeFaceDisplacement
// as the grid cell gap. Resolved in ScreenCube through Constants.flag.
const DEFAULT_WALL_MODE = false;
// MultiScreen (Bool, factory off): draw and sync the cube/overview on every
// output; takes priority over CursorScreenOnly.
const DEFAULT_MULTI_SCREEN = false;

// Unknown/garbage -> None (schema default); only real integers pass.
function edgeAction(value) {
  if (Number.isInteger(value) && value >= EdgeAction.None && value <= EdgeAction.NextDesktop) {
    return value;
  }
  return DEFAULT_EDGE_ACTION;
}

// Unknown/garbage -> Left (schema default); only real integers pass.
function edgeSide(value) {
  if (Number.isInteger(value) && value >= EdgeSide.Top && value <= EdgeSide.Right) {
    return value;
  }
  return DEFAULT_EDGE_SIDE;
}

// Cyclic desktop index for edge flips and swipes: 0-based, wraps around both
// ends. An empty/garbage count answers -1 (caller ignores the step); a
// garbage current starts at 0 and a garbage delta keeps it.
function neighborDesktopIndex(current, count, delta) {
  const total = finiteOr(count);
  if (total === null) {
    return -1;
  }
  const size = Math.floor(total);
  if (size <= 0) {
    return -1;
  }
  const rawCurrent = finiteOr(current);
  const base = rawCurrent === null ? 0 : Math.floor(rawCurrent);
  const rawDelta = finiteOr(delta);
  const step = rawDelta === null ? 0 : Math.trunc(rawDelta);
  return ((base + step) % size + size) % size;
}
