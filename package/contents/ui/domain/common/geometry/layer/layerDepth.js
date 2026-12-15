/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Window-layer depth formulas and the LOD face budget.
.import "./layerCoerce.js" as Coerce

// Rear step used between ranks: the configured gap, smaller when the REAR
// stair would not fit the cap (maxRank + 1 steps, the bottom layer floats one
// step off the plane; a fitting gap is never stretched). A slab grows this
// step by thickness afterwards (see slabDepthOut), and the front cover adds
// one more thickness: the cap does not bound the frontmost point.
function fittedGap(gap, maxRank) {
  const rank = Coerce.finiteOr(maxRank);
  const steps = Math.max(1, (rank === null ? 1 : Math.floor(rank)) + 1);
  return Math.min(Coerce.gapUnits(gap), Coerce.LAYER_DEPTH_CAP / steps);
}

// Outward depth of a REAR cover: rank counts this face's windows with a
// smaller stackingOrder; the stack floats one step off the plane and the
// outermost rear lands exactly on cap + epsilon when it does not fit (gap 0:
// all on +epsilon). A slab uses slabDepthOut instead.
function layerDepthOut(rank, step) {
  const mine = Coerce.finiteOr(rank);
  const gap = Coerce.finiteOr(step);
  if (mine === null || gap === null) {
    return Coerce.LAYER_EPSILON;
  }
  return (mine + 1) * gap + Coerce.LAYER_EPSILON;
}

// Outward depth of one slab layer's REAR cover: the base stair plus one
// thickness per rank, so the rear-to-rear step is fittedGap + t and the front
// cover of one quad sits exactly fittedGap behind the next rear outward:
//   rear(r)  = (r + 1) * (fittedGap + t) + epsilon
//   front(r) = rear(r) + t
//   rear(r+1) - front(r) = fittedGap
// The cap in fittedGap bounds rear() only; front() adds t on top (see
// LAYER_DEPTH_CAP). thickness 0 or garbage keeps the plain stair.
function slabDepthOut(rank, step, thickness) {
  const base = layerDepthOut(rank, step);
  const depth = Coerce.finiteOr(thickness);
  const mine = Coerce.finiteOr(rank);
  const gap = Coerce.finiteOr(step);
  if (depth === null || depth <= 0 || mine === null || gap === null) {
    return base;
  }
  return base + (mine + 1) * depth;
}

// Plate depth behind the face plane (callers flip the sign): veils the face
// holes, never in front of a quad, never deep enough for the interior.
function plateDepth() {
  return Coerce.PLATE_DEPTH_EXTRA;
}

// LOD decision: wrapped index distance on the ring; lod <= 0 answers true for
// every face. An unresolvable current index (-1 mid-sync) answers false: a
// face with no known centre never pays captures it cannot order.
function layerWithinLod(index, currentFaceIndex, faceCount, lod) {
  const budget = Coerce.finiteOr(lod);
  if (budget === null || budget <= 0) {
    return true;
  }
  const i = Coerce.finiteOr(index);
  const cur = Coerce.finiteOr(currentFaceIndex);
  const count = Coerce.finiteOr(faceCount);
  if (i === null || cur === null || cur < 0 || count === null || count <= 0) {
    return false;
  }
  const raw = Math.abs(i - cur);
  const dist = Math.min(raw, count - raw);
  return dist <= Math.round(budget);
}
