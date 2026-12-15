/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure key mapping for the scene's generic Keys.onPressed/onReleased handler.
// Letters and digits have no per-key Keys signals (only the documented ones
// do), so the event.key integer is classified here and qmltestrunner can test
// the table without instantiating QML.
const Action = {
  None: "",
  Escape: "escape",
  Left: "left",
  Right: "right",
  Expo: "expo",
  TabNext: "tabNext",
  TabPrev: "tabPrev",
  Home: "home",
  End: "end",
  Select: "select",
  Scale: "scale",
  Held: "held",
  Digit: "digit"
};

// Expo grid keyboard actions (arrows/hjkl, Tab cycle, Home/End, Enter, E,
// Esc, digits). Kept separate from the cube table so rotating keys never leak
// into the grid while expo is open.
const ExpoAction = {
  None: "",
  Exit: "exit",
  CloseExpo: "closeExpo",
  Left: "left",
  Right: "right",
  Up: "up",
  Down: "down",
  Next: "next",
  Prev: "prev",
  First: "first",
  Last: "last",
  Activate: "activate",
  Digit: "digit"
};

// WallMode keyboard actions (arrows/hjkl move the selected cell, W/S zoom,
// Tab cycles in reading order, Home/End focus extremes, Enter switches, E
// opens expo, Esc closes, digits jump directly). Kept separate because the
// physical Up/Down keys move cells here while W/S stay the zoom keys.
const WallAction = {
  None: "",
  Escape: "escape",
  Expo: "expo",
  Left: "left",
  Right: "right",
  Up: "up",
  Down: "down",
  ZoomIn: "zoomIn",
  ZoomOut: "zoomOut",
  Next: "next",
  Prev: "prev",
  First: "first",
  Last: "last",
  Select: "select",
  Digit: "digit"
};

// Scale (window overview) keyboard actions: arrows/hjkl move the selection,
// Tab/Shift+Tab cycle, Home/End jump, Enter/Return/Space activate the selected
// window and Esc/O close the overview. Kept separate from the cube table.
const ScaleAction = {
  None: "",
  Close: "close",
  Toggle: "toggle",
  Left: "left",
  Right: "right",
  Up: "up",
  Down: "down",
  Next: "next",
  Prev: "prev",
  First: "first",
  Last: "last",
  Activate: "activate"
};

// Qt::Key values (stable across Qt 6): only the keys this effect handles.
const KEY_ESCAPE = 0x01000000;
const KEY_TAB = 0x01000001;
const KEY_BACKTAB = 0x01000002;
const KEY_RETURN = 0x01000004;
const KEY_ENTER = 0x01000005;
const KEY_HOME = 0x01000010;
const KEY_END = 0x01000011;
const KEY_LEFT = 0x01000012;
const KEY_UP = 0x01000013;
const KEY_RIGHT = 0x01000014;
const KEY_DOWN = 0x01000015;
const KEY_SPACE = 0x20;
const KEY_0 = 0x30;
const KEY_9 = 0x39;
const KEY_A = 0x41;
const KEY_D = 0x44;
const KEY_E = 0x45;
const KEY_H = 0x48;
const KEY_J = 0x4a;
const KEY_K = 0x4b;
const KEY_L = 0x4c;
const KEY_O = 0x4f;
const KEY_S = 0x53;
const KEY_W = 0x57;

// Held axes: h/l turn, j/k tilt, w/s alias Up/Down (the controller owns the
// hold clock and ignores auto-repeat). 0 = not a held key.
function heldKey(key) {
  switch (key) {
  case KEY_W:
    return KEY_UP;
  case KEY_S:
    return KEY_DOWN;
  case KEY_H:
  case KEY_L:
  case KEY_K:
  case KEY_J:
  case KEY_UP:
  case KEY_DOWN:
    return key;
  default:
    return 0;
  }
}

// Keys that had dedicated handlers before the generic table: they ignore
// Ctrl/Alt/Meta modifiers like they always did.
function allowsModifiedKey(key) {
  return key === KEY_ESCAPE || key === KEY_LEFT || key === KEY_RIGHT || key === KEY_RETURN || key === KEY_ENTER || key === KEY_SPACE;
}

// 1..9 on the top row (and a simple keypad, which Qt reports as Key_1..Key_9);
// 0 = not a desktop digit.
function digitFor(key) {
  if (key >= 0x31 && key <= KEY_9) {
    return key - KEY_0;
  }
  return 0;
}

// One action per press while the Scale window overview is open. Arrows, H/J/K/L
// and A/D move the selection on the grid, Tab/Backtab cycle, Home/End focus
// the first/last window, Enter/Return/Space activate it and Escape/O close
// the overview (leaving the previous cube/expo/wall state intact).
function scaleActionFor(key, shift, autoRepeat) {
  switch (key) {
  case KEY_ESCAPE:
    return ScaleAction.Close;
  case KEY_O:
    return ScaleAction.Toggle;
  case KEY_LEFT:
  case KEY_A:
  case KEY_H:
    return ScaleAction.Left;
  case KEY_RIGHT:
  case KEY_D:
  case KEY_L:
    return ScaleAction.Right;
  case KEY_UP:
  case KEY_K:
    return ScaleAction.Up;
  case KEY_DOWN:
  case KEY_J:
    return ScaleAction.Down;
  case KEY_TAB:
    return shift ? ScaleAction.Prev : ScaleAction.Next;
  case KEY_BACKTAB:
    return ScaleAction.Prev;
  case KEY_HOME:
    return ScaleAction.First;
  case KEY_END:
    return ScaleAction.Last;
  case KEY_RETURN:
  case KEY_ENTER:
  case KEY_SPACE:
    return autoRepeat ? ScaleAction.None : ScaleAction.Activate;
  default:
    return ScaleAction.None;
  }
}

// One action per press in the 2D wall layout (WallMode). Arrows, H/J/K/L and
// A/D move the selected cell; W/S are the held zoom axes; Tab/Backtab cycle
// the reading order; Home/End focus the first/last cell; Enter/Return/Space
// switch to the focused desktop; digits jump directly.
function wallActionFor(key, shift, autoRepeat) {
  switch (key) {
  case KEY_ESCAPE:
    return WallAction.Escape;
  case KEY_E:
    return WallAction.Expo;
  case KEY_LEFT:
  case KEY_A:
  case KEY_H:
    return WallAction.Left;
  case KEY_RIGHT:
  case KEY_D:
  case KEY_L:
    return WallAction.Right;
  case KEY_UP:
  case KEY_K:
    return WallAction.Up;
  case KEY_DOWN:
  case KEY_J:
    return WallAction.Down;
  case KEY_W:
    return WallAction.ZoomIn;
  case KEY_S:
    return WallAction.ZoomOut;
  case KEY_TAB:
    return shift ? WallAction.Prev : WallAction.Next;
  case KEY_BACKTAB:
    return WallAction.Prev;
  case KEY_HOME:
    return WallAction.First;
  case KEY_END:
    return WallAction.Last;
  case KEY_RETURN:
  case KEY_ENTER:
  case KEY_SPACE:
    return autoRepeat ? WallAction.None : WallAction.Select;
  default:
    break;
  }
  if (digitFor(key) > 0) {
    return autoRepeat ? WallAction.None : WallAction.Digit;
  }
  return WallAction.None;
}

// One action per press. Modifier filtering (Ctrl/Alt/Meta) belongs to the
// caller; shift only matters for Tab -> previous face. Auto-repeat is ignored
// for discrete actions and held keys (the controller's tick drives holds),
// while turning (arrows and A/D) and E keep repeating like before.
function actionFor(key, shift, autoRepeat) {
  switch (key) {
  case KEY_ESCAPE:
    return Action.Escape;
  case KEY_LEFT:
  case KEY_A:
    return Action.Left;
  case KEY_RIGHT:
  case KEY_D:
    return Action.Right;
  case KEY_E:
    return Action.Expo;
  case KEY_O:
    return Action.Scale;
  case KEY_TAB:
    return shift ? Action.TabPrev : Action.TabNext;
  case KEY_BACKTAB:
    return Action.TabPrev;
  case KEY_HOME:
    return Action.Home;
  case KEY_END:
    return Action.End;
  case KEY_RETURN:
  case KEY_ENTER:
  case KEY_SPACE:
    return autoRepeat ? Action.None : Action.Select;
  default:
    break;
  }
  if (heldKey(key) !== 0) {
    return autoRepeat ? Action.None : Action.Held;
  }
  if (digitFor(key) > 0) {
    return autoRepeat ? Action.None : Action.Digit;
  }
  return Action.None;
}

// One action per press while the Expo grid is open. Arrows/hjkl/a/d move the
// focus in the grid (repeating is allowed), Tab/Backtab cycle, Home/End jump
// to the first/last face, Enter/Return/Space activate the focused face and
// close, E/Esc leave expo, and 1..9 still jump to a desktop directly.
function expoActionFor(key, shift, autoRepeat) {
  switch (key) {
  case KEY_ESCAPE:
    return ExpoAction.Exit;
  case KEY_E:
    return ExpoAction.CloseExpo;
  case KEY_LEFT:
  case KEY_A:
  case KEY_H:
    return ExpoAction.Left;
  case KEY_RIGHT:
  case KEY_D:
  case KEY_L:
    return ExpoAction.Right;
  case KEY_UP:
  case KEY_K:
    return ExpoAction.Up;
  case KEY_DOWN:
  case KEY_J:
    return ExpoAction.Down;
  case KEY_TAB:
    return shift ? ExpoAction.Prev : ExpoAction.Next;
  case KEY_BACKTAB:
    return ExpoAction.Prev;
  case KEY_HOME:
    return ExpoAction.First;
  case KEY_END:
    return ExpoAction.Last;
  case KEY_RETURN:
  case KEY_ENTER:
  case KEY_SPACE:
    return autoRepeat ? ExpoAction.None : ExpoAction.Activate;
  default:
    break;
  }
  if (digitFor(key) > 0) {
    return autoRepeat ? ExpoAction.None : ExpoAction.Digit;
  }
  return ExpoAction.None;
}
