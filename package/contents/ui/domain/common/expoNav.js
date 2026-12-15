/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure navigation for the Expo grid (no QML imports). Grid arrows clamp at the
// borders (ragged last rows clamp to their last face); Tab cycles with wrap;
// Home/End jump to the first/last face. Every answer is -1 for an empty grid
// and finite otherwise.

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function countOf(count) {
  return Math.max(0, Math.floor(finiteOr(count, 0)));
}

function clampIndex(index, count) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const safe = Math.floor(finiteOr(index, 0));
  return Math.min(total - 1, Math.max(0, safe));
}

function firstIndex(count) {
  return countOf(count) > 0 ? 0 : -1;
}

function lastIndex(count) {
  const total = countOf(count);
  return total > 0 ? total - 1 : -1;
}

// Tab/Shift+Tab: wrap around the grid.
function cycleIndex(index, count, delta) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const start = clampIndex(index, total);
  const step = Math.floor(finiteOr(delta, 0));
  return ((start + step) % total + total) % total;
}

// Arrow step in a row-major grid: dx moves inside the row, dy moves between
// rows keeping the column when that face exists. Clamps at every border and
// on a ragged last row (never wraps).
function gridStep(index, count, columns, rows, dx, dy) {
  const total = countOf(count);
  if (total <= 0) {
    return -1;
  }
  const fallbackColumns = Math.max(1, Math.ceil(Math.sqrt(total)));
  const safeColumns = Math.max(1, Math.floor(finiteOr(columns, fallbackColumns)));
  const totalRows = Math.ceil(total / safeColumns);
  const rowLimit = Math.min(totalRows - 1, Math.max(0, Math.floor(finiteOr(rows, totalRows)) - 1));
  const current = clampIndex(index, total);
  const row = Math.min(rowLimit, Math.floor(current / safeColumns));
  const column = current % safeColumns;
  const nextRow = Math.min(rowLimit, Math.max(0, row + Math.floor(finiteOr(dy, 0))));
  const nextColumn = Math.min(safeColumns - 1, Math.max(0, column + Math.floor(finiteOr(dx, 0))));
  let target = nextRow * safeColumns + nextColumn;
  if (target >= total) {
    target = total - 1;
  }
  if (target < 0) {
    target = 0;
  }
  return target;
}
