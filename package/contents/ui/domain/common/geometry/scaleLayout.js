/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure 2D layout for the Scale window overview (no QML imports). Given the
// window count, viewport, per-window aspect ratios (width / height), gap and
// margin, it searches every column count, maximizes the total window area and
// returns centered, non-overlapping rects. Every answer stays finite.
.import "../expoNav.js" as Nav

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

function positiveOr(value, fallback) {
  const number = finiteOr(value, fallback);
  return number > 0 ? number : fallback;
}

function aspectAt(aspects, index) {
  if (aspects === null || aspects === undefined || typeof aspects.length !== "number" || index < 0 || index >= aspects.length) {
    return 16 / 9;
  }
  const item = aspects[index];
  if (item !== null && typeof item === "object") {
    const width = finiteOr(item.width, 0);
    const height = finiteOr(item.height, 0);
    return width > 0 && height > 0 ? width / height : 16 / 9;
  }
  const aspect = finiteOr(item, 0);
  return aspect > 0 ? aspect : 16 / 9;
}

function fittedHeight(cellWidth, cellHeight, aspect) {
  if (cellWidth <= 0 || cellHeight <= 0) {
    return 0;
  }
  return Math.min(cellHeight, cellWidth / aspect);
}

function totalArea(count, aspects, cols, rows, cellWidth, cellHeight) {
  if (cellWidth <= 0 || cellHeight <= 0) {
    return 0;
  }
  let area = 0;
  for (let i = 0; i < count; ++i) {
    const aspect = aspectAt(aspects, i);
    const height = fittedHeight(cellWidth, cellHeight, aspect);
    const width = height * aspect;
    area += width * height;
  }
  return Number.isFinite(area) ? area : 0;
}

// scaleLayout(count, viewW, viewH, winAspects, gap, margin)
// winAspects: array of positive aspect ratios (or {width, height} objects);
// invalid/missing entries fall back to 16:9.
function scaleLayout(count, viewW, viewH, winAspects, gap, margin) {
  const total = countOf(count);
  const safeViewW = Math.max(0, finiteOr(viewW, 0));
  const safeViewH = Math.max(0, finiteOr(viewH, 0));
  const spacing = Math.max(0, finiteOr(gap, 0));
  const border = Math.max(0, finiteOr(margin, 0));
  const rects = [];
  if (total <= 0) {
    return {
      cols: 0,
      rows: 0,
      rects: rects,
      cellWidth: 0,
      cellHeight: 0,
      area: 0
    };
  }
  const availableW = Math.max(0, safeViewW - 2 * border);
  const availableH = Math.max(0, safeViewH - 2 * border);
  let bestCols = 1;
  let bestRows = total;
  let bestCellW = 0;
  let bestCellH = 0;
  let bestArea = -1;
  for (let cols = 1; cols <= total; ++cols) {
    const rows = Math.ceil(total / cols);
    const cellW = Math.max(0, (availableW - (cols - 1) * spacing) / cols);
    const cellH = Math.max(0, (availableH - (rows - 1) * spacing) / rows);
    const area = totalArea(total, winAspects, cols, rows, cellW, cellH);
    if (area > bestArea + 1e-9) {
      bestArea = area;
      bestCols = cols;
      bestRows = rows;
      bestCellW = cellW;
      bestCellH = cellH;
    }
  }
  const gridWidth = bestCols * bestCellW + (bestCols - 1) * spacing;
  const gridHeight = bestRows * bestCellH + (bestRows - 1) * spacing;
  const gridX = (safeViewW - gridWidth) / 2;
  const gridY = (safeViewH - gridHeight) / 2;
  for (let index = 0; index < total; ++index) {
    const row = Math.floor(index / bestCols);
    const column = index % bestCols;
    const inRow = Math.min(bestCols, total - row * bestCols);
    const rowWidth = inRow * bestCellW + (inRow - 1) * spacing;
    const rowX = (safeViewW - rowWidth) / 2;
    const cellX = rowX + column * (bestCellW + spacing);
    const cellY = gridY + row * (bestCellH + spacing);
    const aspect = aspectAt(winAspects, index);
    const height = Math.max(0, Math.min(bestCellH, bestCellW > 0 ? bestCellW / aspect : 0));
    const width = Math.max(0, height * aspect);
    const x = cellX + (bestCellW - width) / 2;
    const y = cellY + (bestCellH - height) / 2;
    rects.push({
      x: Number.isFinite(x) ? x : 0,
      y: Number.isFinite(y) ? y : 0,
      width: Number.isFinite(width) ? width : 0,
      height: Number.isFinite(height) ? height : 0
    });
  }
  return {
    cols: bestCols,
    rows: bestRows,
    rects: rects,
    cellWidth: Number.isFinite(bestCellW) ? bestCellW : 0,
    cellHeight: Number.isFinite(bestCellH) ? bestCellH : 0,
    area: Number.isFinite(bestArea) && bestArea > 0 ? bestArea : 0
  };
}

// Index of the rect containing the point (x, y); -1 outside every window.
function indexAt(x, y, rects) {
  if (rects === null || rects === undefined || typeof rects.length !== "number") {
    return -1;
  }
  const px = finiteOr(x, NaN);
  const py = finiteOr(y, NaN);
  if (!Number.isFinite(px) || !Number.isFinite(py)) {
    return -1;
  }
  for (let i = 0; i < rects.length; ++i) {
    const rect = rects[i];
    if (rect === null || rect === undefined) {
      continue;
    }
    const rx = finiteOr(rect.x, 0);
    const ry = finiteOr(rect.y, 0);
    const rw = finiteOr(rect.width, 0);
    const rh = finiteOr(rect.height, 0);
    if (rw > 0 && rh > 0 && px >= rx && px <= rx + rw && py >= ry && py <= ry + rh) {
      return i;
    }
  }
  return -1;
}

function clampIndex(index, count) {
  return Nav.clampIndex(index, count);
}

function firstIndex(count) {
  return Nav.firstIndex(count);
}

function lastIndex(count) {
  return Nav.lastIndex(count);
}

function cycleIndex(index, count, delta) {
  return Nav.cycleIndex(index, count, delta);
}

function stepIndex(index, count, cols, rows, dx, dy) {
  return Nav.gridStep(index, count, cols, rows, dx, dy);
}
