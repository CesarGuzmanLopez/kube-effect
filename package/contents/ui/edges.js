/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Screen-edge selection parser (pure JS, no QML deps). The KCM stores the
// user convention 1..8 (1=Top, 2=TopRight, ... 8=TopLeft) as a comma-separated
// string so the generic QLineEdit can edit it; a list value is also accepted.
// Only integers 1..8 survive (ONE shared sane filter); any other type, NaN,
// fraction or out-of-range entry is discarded.
function saneEdge(n) {
  return Number.isInteger(n) && n >= 1 && n <= 8;
}

// One scalar token: WHOLE integers only (parseInt would read "3.5" and "3px"
// as 3, letting the string path accept values the array path rejects).
// Surrounding whitespace is ignored; signs, fractions and trailing garbage
// answer NaN and the shared filter drops them.
function parseEdgeToken(part) {
  const text = part.trim();
  if (!/^\d+$/.test(text)) {
    return Number.NaN;
  }
  return Number.parseInt(text, 10);
}

function parseEdges(value) {
  if (typeof value === "string") {
    return value.split(",").map(parseEdgeToken).filter(saneEdge);
  }
  if (Array.isArray(value)) {
    return value.map(Number).filter(saneEdge);
  }
  return [];
}

// ScreenEdgeHandler.Edge is 0-based (TopEdge=0 .. TopLeftEdge=7): the user
// convention 1..8 maps onto the enum by subtracting 1.
function edgeIndex(v) {
  return v - 1;
}
