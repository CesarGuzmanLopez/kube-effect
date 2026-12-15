/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// One parse per asset URL, shared by every holder (original, mirror,
// same-species fish). The small LRU pins each stored ArrayBuffer, so cycling
// model files cannot accumulate parses inside kwin_wayland.
const PARSE_CACHE_MAX = 4;
const parseCache = Object.create(null);
// Oldest -> newest key order of parseCache.
const parseOrder = [];

function cachedParse(url) {
  const key = String(url);
  const v = parseCache[key];
  if (v === undefined) {
    return null;
  }
  const at = parseOrder.indexOf(key);
  if (at >= 0) {
    parseOrder.splice(at, 1);
  }
  parseOrder.push(key);
  return v;
}

function storeParse(url, parsed) {
  const key = String(url);
  const at = parseOrder.indexOf(key);
  if (at >= 0) {
    parseOrder.splice(at, 1);
  }
  parseOrder.push(key);
  parseCache[key] = parsed;
  while (parseOrder.length > PARSE_CACHE_MAX) {
    const oldest = parseOrder.shift();
    delete parseCache[oldest];
  }
}
