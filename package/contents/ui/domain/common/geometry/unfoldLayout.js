/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "gridLayout.js" as Grid

// Planar grid adapter: unfoldLayout and expoLayout answer the same layout
// as Grid.gridLayout for the same arguments (gap = CubeFaceDisplacement).
// gridLayout.js is the single source of cells, gap, KWin hints, ragged rows
// and bounding size; the shape argument is part of the signature and every
// shape falls back to the same planar grid.

function unfoldLayout(shape, faceCount, faceSize, gap, colsHint, rowsHint) {
  return Grid.gridLayout(faceCount, colsHint, rowsHint, faceSize, gap);
}

function expoLayout(shape, faceCount, faceSize, gap, colsHint, rowsHint) {
  return Grid.gridLayout(faceCount, colsHint, rowsHint, faceSize, gap);
}
