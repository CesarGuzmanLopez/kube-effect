/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Screen-edge selection parser (pure JS). The KCM stores the user
// convention 1..8 (1=Top, 2=TopRight, ... 8=TopLeft) as a comma-separated
// string; a list value is accepted and only integers 1..8 survive.
function saneEdge(n) {
  return Number.isInteger(n) && n >= 1 && n <= 8;
}

// One scalar token: whole integers only (parseInt would read "3.5" and
// "3px" as 3, so the string path would accept what the array path rejects).
// Anything else answers NaN.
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

// ScreenEdgeHandler.Edge is 0-based (TopEdge=0 .. TopLeftEdge=7); the user
// convention 1..8 maps onto the enum by subtracting 1.
function edgeIndex(v) {
  return v - 1;
}
