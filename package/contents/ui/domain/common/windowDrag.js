/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure helpers for dragging a window onto another face, with or without
// WindowLayering (no QML imports). A hit is the KWin pick result shape:
// { objectHit, uvPosition } where the hit Model exposes window/desktop
// (LayerQuad, its covers and SlabWall always set desktop; layered hits also
// set window; CubeFace hits carry desktop and the pick UV point).

function isEnabled(dragMoveOn, screenGate, activated) {
  return dragMoveOn === true && screenGate === true && activated === true;
}

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

function objectOf(hit) {
  if (hit === null || hit === undefined) {
    return null;
  }
  const object = hit.objectHit;
  return object !== null && object !== undefined ? object : null;
}

// The window object of a layered hit, or null for a face/empty hit.
function hitWindow(hit) {
  const object = objectOf(hit);
  if (object === null) {
    return null;
  }
  const win = object.window === undefined ? hit.window : object.window;
  return win !== null && win !== undefined ? win : null;
}

// Internal id string of the layered hit's window, or "" (never "undefined").
function hitWindowId(hit) {
  const win = hitWindow(hit);
  if (win === null) {
    return "";
  }
  const id = win.internalId;
  if (typeof id === "string") {
    return id;
  }
  return id !== null && id !== undefined ? String(id) : "";
}

// Desktop object under the cursor (face or layer hit), or null.
function hitDesktop(hit) {
  const object = objectOf(hit);
  if (object === null) {
    return null;
  }
  const desktop = object.desktop === undefined ? hit.desktop : object.desktop;
  return desktop !== null && desktop !== undefined ? desktop : null;
}

function desktopNumber(desktop) {
  if (desktop === null || desktop === undefined) {
    return -1;
  }
  const number = Number(desktop.x11DesktopNumber);
  return Number.isFinite(number) ? number : -1;
}

function sameDesktop(a, b) {
  const first = desktopNumber(a);
  return first >= 0 && first === desktopNumber(b);
}

// True only when both desktops are valid and different (same-face drop is a
// no-op, so the window is not sent away from itself).
function canMoveWindow(sourceDesktop, targetDesktop) {
  const source = desktopNumber(sourceDesktop);
  const target = desktopNumber(targetDesktop);
  return source >= 0 && target >= 0 && source !== target;
}

// Drop target from a pick result, or null when there is no face/desktop under
// the cursor. sourceDesktop is checked so a same-face drop answers null.
function dropTarget(hit, sourceDesktop) {
  const target = hitDesktop(hit);
  if (target === null || !canMoveWindow(sourceDesktop, target)) {
    return null;
  }
  return target;
}

// Drop decision when the drag handler goes inactive. A canceled gesture must
// never drop, even when onCanceled arrives before activeChanged(false).
function shouldApplyDrop(active, canceled) {
  return active === true && canceled !== true;
}

// Pick UV as {u, v}: Qt.vector2d exposes x/y, the docs call them the
// normalized local x/y of the hit relative to the face bounds. Null for bad
// values.
function hitUv(hit) {
  if (hit === null || hit === undefined) {
    return null;
  }
  const uv = hit.uvPosition;
  if (uv === null || uv === undefined) {
    return null;
  }
  const u = Number(uv.x === undefined ? uv.u : uv.x);
  const v = Number(uv.y === undefined ? uv.v : uv.y);
  if (!Number.isFinite(u) || !Number.isFinite(v)) {
    return null;
  }
  return {
    u: u,
    v: v
  };
}

// Face texture UV -> compositor desktop point (global px). The face grab is
// upright on the #Rectangle / curved mesh: U grows with desktop X, V=1 is the
// top edge (Y flipped, same convention as WindowLayers.rowCenterY). Invalid
// rect/UV answers null so callers never produce NaN.
function faceUvToDesktopPoint(uv, screenGeometry) {
  if (uv === null || uv === undefined || screenGeometry === null || screenGeometry === undefined) {
    return null;
  }
  const rawU = Number(uv.x === undefined ? uv.u : uv.x);
  const rawV = Number(uv.y === undefined ? uv.v : uv.y);
  const originX = Number(screenGeometry.x);
  const originY = Number(screenGeometry.y);
  const width = Number(screenGeometry.width);
  const height = Number(screenGeometry.height);
  if (!Number.isFinite(rawU) || !Number.isFinite(rawV) || !Number.isFinite(originX) || !Number.isFinite(originY) || !Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0) {
    return null;
  }
  const u = clamp01(rawU);
  const v = clamp01(rawV);
  return {
    x: originX + u * width,
    y: originY + (1 - v) * height
  };
}

function validRect(rect) {
  if (rect === null || rect === undefined) {
    return null;
  }
  const x = Number(rect.x);
  const y = Number(rect.y);
  const width = Number(rect.width === undefined ? rect.w : rect.width);
  const height = Number(rect.height === undefined ? rect.h : rect.height);
  if (!Number.isFinite(x) || !Number.isFinite(y) || !Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0) {
    return null;
  }
  return {
    x: x,
    y: y,
    width: width,
    height: height
  };
}

// Window frame rect in compositor pixels: x/y/w/h first (what DesktopView
// grabs), frameGeometry as a fallback. Null for unusable rows.
function windowRect(win) {
  if (win === null || win === undefined) {
    return null;
  }
  const direct = validRect({
    x: win.x,
    y: win.y,
    width: win.width,
    height: win.height
  });
  if (direct !== null) {
    return direct;
  }
  return validRect(win.frameGeometry);
}

// Mirrors WindowFilterModel's desktop filter: onAllDesktops (KWin -1) or the
// window's desktop list contains the target desktop number.
function windowOnDesktop(win, desktop) {
  if (desktop === null || desktop === undefined) {
    return true;
  }
  const target = desktopNumber(desktop);
  if (target < 0) {
    return true;
  }
  if (win.onAllDesktops === true) {
    return true;
  }
  const list = win.desktops;
  if (list === null || list === undefined || typeof list.length !== "number") {
    return false;
  }
  for (const item of Array.from(list)) {
    if (desktopNumber(item) === target) {
      return true;
    }
  }
  return false;
}

// One activity string; an empty window activity list means all activities.
function windowOnActivity(win, activity) {
  if (typeof activity !== "string" || activity.length === 0) {
    return true;
  }
  const list = win.activities;
  if (list === null || list === undefined || typeof list.length !== "number" || list.length === 0) {
    return true;
  }
  for (const item of Array.from(list)) {
    if (item === activity) {
      return true;
    }
  }
  return false;
}

// Output filter: KWin Window.output.name; an empty screenName filters nothing.
function windowOnScreen(win, screenName) {
  if (typeof screenName !== "string" || screenName.length === 0) {
    return true;
  }
  const output = win.output;
  if (output === null || output === undefined) {
    return false;
  }
  return typeof output.name === "string" && output.name === screenName;
}

// Does the window belong on the queried face/desktop and contain the point?
function windowMatches(win, query) {
  if (win === null || win === undefined || win.minimized === true) {
    return false;
  }
  // WindowFilterModel only shows managed clients in the grab; skip internal or
  // unmanaged windows that are in WindowModel but not painted on the face.
  if (win.managed === false) {
    return false;
  }
  if (query === null || query === undefined) {
    return false;
  }
  if (!windowOnDesktop(win, query.desktop)) {
    return false;
  }
  if (!windowOnActivity(win, query.activity)) {
    return false;
  }
  if (!windowOnScreen(win, query.screenName)) {
    return false;
  }
  const rect = windowRect(win);
  if (rect === null) {
    return false;
  }
  const px = Number(query.x);
  const py = Number(query.y);
  if (!Number.isFinite(px) || !Number.isFinite(py)) {
    return false;
  }
  return px >= rect.x && px < rect.x + rect.width && py >= rect.y && py < rect.y + rect.height;
}

// Topmost (highest stackingOrder) matching window under the point, or null.
// windows is any array-like of KWin Window objects.
function topWindowAt(windows, query) {
  if (windows === null || windows === undefined || typeof windows.length !== "number") {
    return null;
  }
  if (query === null || query === undefined) {
    return null;
  }
  if (!Number.isFinite(Number(query.x)) || !Number.isFinite(Number(query.y))) {
    return null;
  }
  let best = null;
  let bestOrder = Number.NEGATIVE_INFINITY;
  for (const win of Array.from(windows)) {
    if (!windowMatches(win, query)) {
      continue;
    }
    const order = finiteOr(win.stackingOrder, Number.NEGATIVE_INFINITY);
    if (best === null || order > bestOrder) {
      best = win;
      bestOrder = order;
    }
  }
  return best;
}

// Resolve the dragged window from a pick result: a layered hit carries its
// window directly; a face hit maps the pick UV through the face screen rect
// and looks up the top window of that desktop/activity/screen. Returns
// { win, desktop } or null. query carries screenGeometry, screenName and
// activity (desktop comes from the hit).
function resolveDragSource(hit, windows, query) {
  if (hit === null || hit === undefined) {
    return null;
  }
  const sourceDesktop = hitDesktop(hit);
  const hitWin = hitWindow(hit);
  if (hitWin !== null) {
    return {
      win: hitWin,
      desktop: sourceDesktop
    };
  }
  if (sourceDesktop === null) {
    return null;
  }
  const settings = query !== null && query !== undefined ? query : {};
  const point = faceUvToDesktopPoint(hitUv(hit), settings.screenGeometry);
  if (point === null) {
    return null;
  }
  const win = topWindowAt(windows, {
    desktop: sourceDesktop,
    activity: settings.activity,
    screenName: settings.screenName,
    x: point.x,
    y: point.y
  });
  if (win === null) {
    return null;
  }
  return {
    win: win,
    desktop: sourceDesktop
  };
}
