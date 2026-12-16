/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure 2D grid/wall layout for WallMode (no QML imports). Cells are placed in
// reading order (left -> right, top -> bottom), centered on the world origin;
// +y is up so the first row sits above the last. Every answer stays finite.

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function countOf(value) {
  return Math.max(0, Math.floor(finiteOr(value, 0)));
}

function safeNumber(value, fallback) {
  return Number.isFinite(value) ? value : fallback;
}

function faceWidth(faceSize) {
  const raw = faceSize !== null && faceSize !== undefined ? faceSize.width : null;
  return Math.max(0, finiteOr(raw, 0));
}

function faceHeight(faceSize) {
  const raw = faceSize !== null && faceSize !== undefined ? faceSize.height : null;
  return Math.max(0, finiteOr(raw, 0));
}

// Gap between cells: negative and garbage collapse to 0.
function gapOf(gap) {
  return Math.max(0, finiteOr(gap, 0));
}

// KWin grid hints: use them only when both are positive and hold every cell;
// otherwise the balanced sqrt layout wins.
function resolveGrid(count, colsHint, rowsHint) {
  const total = countOf(count);
  if (total <= 0) {
    return { cols: 0, rows: 0 };
  }
  const hintCols = Math.floor(finiteOr(colsHint, 0));
  const hintRows = Math.floor(finiteOr(rowsHint, 0));
  if (hintCols > 0 && hintRows > 0 && hintCols * hintRows >= total) {
    return { cols: hintCols, rows: hintRows };
  }
  const cols = Math.ceil(Math.sqrt(total));
  return { cols: cols, rows: Math.ceil(total / cols) };
}

// KWin desktopGridWidth/desktopGridHeight helpers: a valid positive hint is
// used as-is, otherwise the sqrt fallback answers the dimension. The grid
// layout still checks the hint pair before trusting them.
function wallCols(count, hintCols) {
  const total = countOf(count);
  if (total <= 0) {
    return 0;
  }
  const hint = Math.floor(finiteOr(hintCols, 0));
  if (hint > 0) {
    return hint;
  }
  return Math.ceil(Math.sqrt(total));
}

function wallRows(count, hintRows) {
  const total = countOf(count);
  if (total <= 0) {
    return 0;
  }
  const hint = Math.floor(finiteOr(hintRows, 0));
  if (hint > 0) {
    return hint;
  }
  const cols = Math.ceil(Math.sqrt(total));
  return Math.ceil(total / cols);
}

// WallMode opening framing: a multi-cell wall frames the focused cell at
// ~72 % of the viewport height so neighbours stay visible around it; a single
// desktop still fills the screen. The value is a distance multiplier applied
// to faceFit (1 = fill, >1 = zoom out); size scales inversely with distance.
const WALL_FRAME_CELL_SHARE = 0.72;

function wallFrameScale(count) {
  return countOf(count) > 1 ? 1 / WALL_FRAME_CELL_SHARE : 1;
}

function wallFrameRadius(faceFit, count) {
  const fit = Math.max(1, finiteOr(faceFit, 1));
  return safeNumber(fit * wallFrameScale(count), 1);
}

// Layout of count cells: positions and centers are face centers in world px
// ({x, y, z}); z is always 0 so faceLayout can consume positions directly.
// rotations carries one zero Euler per cell (flat frontal grid). Each
// irregular last row is centered on its own cells. width and height are the
// full cols x rows footprint (cell size faceSize + gap); columns is an alias
// of cols for grid consumers.
function gridLayout(count, colsHint, rowsHint, faceSize, gap) {
  const total = countOf(count);
  const dims = resolveGrid(total, colsHint, rowsHint);
  const cols = dims.cols;
  const rows = dims.rows;
  const width = faceWidth(faceSize);
  const height = faceHeight(faceSize);
  const spacing = gapOf(gap);
  const positions = [];
  const centers = [];
  const rotations = [];
  if (total > 0) {
    const pitchX = safeNumber(width + spacing, 0);
    const pitchY = safeNumber(height + spacing, 0);
    for (let index = 0; index < total; ++index) {
      const row = Math.floor(index / cols);
      const column = index % cols;
      const inRow = Math.min(cols, total - row * cols);
      const x = safeNumber((column - (inRow - 1) / 2) * pitchX, 0);
      const y = safeNumber(((rows - 1) / 2 - row) * pitchY, 0);
      positions.push({ x: x, y: y, z: 0 });
      centers.push({ x: x, y: y });
      rotations.push({ x: 0, y: 0, z: 0 });
    }
  }
  const totalWidth = cols > 0 ? safeNumber(cols * width + (cols - 1) * spacing, 0) : 0;
  const totalHeight = rows > 0 ? safeNumber(rows * height + (rows - 1) * spacing, 0) : 0;
  return {
    cols: cols,
    columns: cols,
    rows: rows,
    width: totalWidth,
    height: totalHeight,
    positions: positions,
    centers: centers,
    rotations: rotations
  };
}

function clampCell(index, count) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const value = Math.floor(finiteOr(index, 0));
  return Math.min(total - 1, Math.max(0, value));
}

// Bounds (min/max center) of the existing cells in a layout; null when empty.
function centerBounds(layout) {
  if (layout === null || layout === undefined) {
    return null;
  }
  const positions = layout.positions;
  if (positions === null || positions === undefined) {
    return null;
  }
  if (typeof positions.length !== "number" || positions.length === 0) {
    return null;
  }
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  for (const point of positions) {
    if (point === null || point === undefined) {
      continue;
    }
    const x = Number(point.x);
    const y = Number(point.y);
    if (!Number.isFinite(x) || !Number.isFinite(y)) {
      continue;
    }
    minX = Math.min(minX, x);
    maxX = Math.max(maxX, x);
    minY = Math.min(minY, y);
    maxY = Math.max(maxY, y);
  }
  if (!Number.isFinite(minX) || !Number.isFinite(maxX) || !Number.isFinite(minY) || !Number.isFinite(maxY)) {
    return null;
  }
  return { minX: minX, maxX: maxX, minY: minY, maxY: maxY };
}

// Clamp a world target to the range of cell centers: one row freezes y, one
// column freezes x.
function clampToCenters(x, y, layout) {
  const px = finiteOr(x, 0);
  const py = finiteOr(y, 0);
  const bounds = centerBounds(layout);
  if (bounds === null) {
    return { x: px, y: py };
  }
  return {
    x: Math.min(bounds.maxX, Math.max(bounds.minX, px)),
    y: Math.min(bounds.maxY, Math.max(bounds.minY, py))
  };
}

// Closest cell index to world point (x, y), clamped to 0..count-1; -1 empty.
function nearestCell(x, y, count, faceSize, gap, cols, rows) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const layout = gridLayout(total, cols, rows, faceSize, gap);
  const px = finiteOr(x, 0);
  const py = finiteOr(y, 0);
  let best = 0;
  let bestDistance = Infinity;
  for (let index = 0; index < layout.positions.length; ++index) {
    const point = layout.positions[index];
    const dx = point.x - px;
    const dy = point.y - py;
    const distance = dx * dx + dy * dy;
    if (distance < bestDistance) {
      bestDistance = distance;
      best = index;
    }
  }
  return clampCell(best, total);
}

// Neighbour step without wrap: dx/dy are clamped to -1..1; an irregular last
// row clamps to its last existing cell when the optional count is given.
function stepCell(index, dx, dy, cols, rows, count) {
  const hintCols = Math.floor(finiteOr(cols, 0));
  const hintRows = Math.floor(finiteOr(rows, 0));
  const hasCount = count !== undefined && count !== null;
  let total = 0;
  if (hasCount) {
    total = countOf(count);
  } else {
    const cols = hintCols > 0 ? hintCols : 1;
    const rows = hintRows > 0 ? hintRows : 1;
    total = Math.max(0, cols * rows);
  }
  if (total <= 0) {
    return -1;
  }
  let safeCols = hintCols;
  let safeRows = hintRows;
  if (safeCols <= 0 && safeRows <= 0) {
    safeCols = Math.ceil(Math.sqrt(total));
    safeRows = Math.ceil(total / safeCols);
  } else if (safeCols <= 0) {
    safeCols = Math.max(1, Math.ceil(total / safeRows));
  } else if (safeRows <= 0) {
    safeRows = Math.max(1, Math.ceil(total / safeCols));
  }
  safeCols = Math.max(1, safeCols);
  safeRows = Math.max(1, safeRows);
  const current = clampCell(index, total);
  const row = Math.min(safeRows - 1, Math.floor(current / safeCols));
  const column = current % safeCols;
  const stepX = Math.max(-1, Math.min(1, Math.trunc(finiteOr(dx, 0))));
  const stepY = Math.max(-1, Math.min(1, Math.trunc(finiteOr(dy, 0))));
  const nextRow = Math.min(safeRows - 1, Math.max(0, row + stepY));
  const nextColumn = Math.min(safeCols - 1, Math.max(0, column + stepX));
  let target = nextRow * safeCols + nextColumn;
  if (target >= total) {
    target = total - 1;
  }
  if (target < 0) {
    target = 0;
  }
  return target;
}

// WallMode live navigation: true when the current desktop's face index matches
// the selected wall cell (our own desktop switch), so the workspace listener
// skips resyncToState and keeps the pan/selection. matchedIndex is
// faceIndexForDesktop(currentDesktop); -1 falls back to currentFaceIndex.
function wallDesktopMatchesSelection(selectedIndex, matchedIndex, currentFaceIndex) {
  const selected = Math.floor(finiteOr(selectedIndex, -1));
  if (selected < 0) {
    return false;
  }
  const matched = Math.floor(finiteOr(matchedIndex, -1));
  if (matched >= 0) {
    return matched === selected;
  }
  const current = Math.floor(finiteOr(currentFaceIndex, -1));
  return current >= 0 && current === selected;
}

// Reading-order Tab/Shift+Tab cycle (wraps around).
function cycleCell(index, count, delta) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const current = clampCell(index, total);
  const step = Math.trunc(finiteOr(delta, 0));
  return ((current + step) % total + total) % total;
}

// Drag/pan step: content follows the pointer (camera moves the opposite way)
// and the target is clamped to the cell-center range. Scale maps screen px to
// world px at the camera distance (vertical FOV).
function panTarget(x, y, dxPixels, dyPixels, radius, fieldOfViewDeg, view) {
  const settings = view !== null && view !== undefined ? view : {};
  const layout = settings.layout;
  const current = clampToCenters(x, y, layout);
  const height = Math.max(1, finiteOr(settings.height, 1));
  const distance = Math.max(1, finiteOr(radius, 1));
  const rawFov = finiteOr(fieldOfViewDeg, 45);
  const fov = rawFov > 0 && rawFov < 180 ? rawFov : 45;
  const scale = 2 * distance * Math.tan(0.5 * fov * Math.PI / 180) / height;
  const dx = finiteOr(dxPixels, 0);
  const dy = finiteOr(dyPixels, 0);
  return clampToCenters(current.x - dx * scale, current.y + dy * scale, layout);
}
