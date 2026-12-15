/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure planar "wall" layout for UnfoldOnOpen: every desk becomes a flat face
// facing the camera in a balanced grid, separated by the existing face gap.
// The shape argument is accepted so callers keep one signature; every shape
// falls back to the same planar wall (only Polygon/flat-sheet render exactly
// on it, other shapes still get a crossing-free planar arrangement).

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

// Expo/Grid: the same planar wall with a wider gap so the faces read as
// separate tiles. No QML here; the camera frames layout.width/height.
const EXPO_GAP = 24;

function expoLayout(shape, faceCount, faceSize) {
  return unfoldLayout(shape, faceCount, faceSize, EXPO_GAP);
}

function unfoldLayout(shape, faceCount, faceSize, gap) {
  const count = Math.max(0, Math.floor(finiteOr(faceCount, 0)));
  const width = Math.max(0, finiteOr(faceSize !== null && faceSize !== undefined ? faceSize.width : null, 0));
  const height = Math.max(0, finiteOr(faceSize !== null && faceSize !== undefined ? faceSize.height : null, 0));
  const spacing = Math.max(0, finiteOr(gap, 0));
  const columns = count > 0 ? Math.ceil(Math.sqrt(count)) : 0;
  const rows = count > 0 ? Math.ceil(count / columns) : 0;
  const pitchX = width + spacing;
  const pitchY = height + spacing;
  const positions = [];
  const rotations = [];
  for (let index = 0; index < count; ++index) {
    const row = Math.floor(index / columns);
    const column = index % columns;
    const inRow = Math.min(columns, count - row * columns);
    const x = (column - (inRow - 1) / 2) * pitchX;
    const y = ((rows - 1) / 2 - row) * pitchY;
    positions.push({
      x: x,
      y: y,
      z: 0
    });
    rotations.push({
      x: 0,
      y: 0,
      z: 0
    });
  }
  return {
    columns: columns,
    rows: rows,
    width: columns > 0 ? columns * width + (columns - 1) * spacing : 0,
    height: rows > 0 ? rows * height + (rows - 1) * spacing : 0,
    positions: positions,
    rotations: rotations
  };
}
