/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// Screen-edge selection parser (pure JS, no QML deps). The KCM stores the
// user convention 1..8 (1=Top, 2=TopRight, ... 8=TopLeft) as a comma-separated
// string so the generic QLineEdit can edit it; a list value is also accepted.
// Only integers 1..8 survive (ONE shared sane filter); any other type, NaN,
// fraction or out-of-range entry is discarded.
function saneEdge(n) {
  return Number.isInteger(n) && n >= 1 && n <= 8;
}

function parseEdges(value) {
  if (typeof value === "string") {
    return value.split(",").map(part => parseInt(part.trim(), 10)).filter(saneEdge);
  }
  if (Array.isArray(value)) {
    return value.map(n => Number(n)).filter(saneEdge);
  }
  return [];
}

// ScreenEdgeHandler.Edge is 0-based (TopEdge=0 .. TopLeftEdge=7): the user
// convention 1..8 maps onto the enum by subtracting 1.
function edgeIndex(v) {
  return v - 1;
}
