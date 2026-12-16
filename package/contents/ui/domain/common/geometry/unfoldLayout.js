/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "gridLayout.js" as Grid

// Compatibility adapter for the planar grid names used by UnfoldOnOpen and
// Expo (E). gridLayout.js is the single source of cells, gap, KWin hints,
// ragged rows and bounding size; both modes return the same layout for the
// same arguments, with the same gap (CubeFaceDisplacement). The shape
// argument is accepted so callers keep one signature; every shape falls back
// to the same planar grid.

function unfoldLayout(shape, faceCount, faceSize, gap, colsHint, rowsHint) {
  return Grid.gridLayout(faceCount, colsHint, rowsHint, faceSize, gap);
}

function expoLayout(shape, faceCount, faceSize, gap, colsHint, rowsHint) {
  return Grid.gridLayout(faceCount, colsHint, rowsHint, faceSize, gap);
}
