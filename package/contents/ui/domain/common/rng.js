/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Seeded LCG shared by the decorative planners: the same seed always draws
// the same sequence. Garbage seeds answer the sequence from 1.

function makeLcg(seed) {
  let s = (Math.floor(seed) & 0x7fffffff) || 1;
  return function () {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  };
}
