/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure layer geometry behind WindowLayers.qml, the Cube LOD decision and the
// kwinrc clamps for the WindowLayer* keys. Facade over layer/*: coercion and
// KConfig resolvers (layerCoerce), depth/LOD (layerDepth), per-shape placement
// (layerPlacement), curved patches (layerPatch), slab covers (layerSlab),
// bent rims (layerRim) and grab/bbox crop (layerGrab). The public LayerGeometry
// surface keeps every name, signature and behaviour.

.import "./layer/layerCoerce.js" as Coerce
.import "./layer/layerDepth.js" as Depth
.import "./layer/layerPlacement.js" as Placement
.import "./layer/layerPatch.js" as Patch
.import "./layer/layerSlab.js" as Slab
.import "./layer/layerRim.js" as Rim
.import "./layer/layerGrab.js" as Grab

// ---- coercion and KConfig resolvers -----------------------------------
function isFiniteNumber(value) { return Coerce.isFiniteNumber(value); }
function finiteOr(nullable) { return Coerce.finiteOr(nullable); }
function layerVisible(win) { return Coerce.layerVisible(win); }
const LAYER_DEPTH_CAP = Coerce.LAYER_DEPTH_CAP;
const LAYER_EPSILON = Coerce.LAYER_EPSILON;
const PLATE_DEPTH_EXTRA = Coerce.PLATE_DEPTH_EXTRA;
const PLATE_COLOR = Coerce.PLATE_COLOR;
const GAP_DEFAULT = Coerce.GAP_DEFAULT;
const GAP_MIN = Coerce.GAP_MIN;
const GAP_MAX = Coerce.GAP_MAX;
const LOD_FACES_DEFAULT = Coerce.LOD_FACES_DEFAULT;
const LOD_FACES_MIN = Coerce.LOD_FACES_MIN;
const LOD_FACES_MAX = Coerce.LOD_FACES_MAX;
const PLATE_OPACITY_DEFAULT = Coerce.PLATE_OPACITY_DEFAULT;
const DEFORM_DEFAULT = Coerce.DEFORM_DEFAULT;
const ROTATION_OPACITY_DEFAULT = Coerce.ROTATION_OPACITY_DEFAULT;
function clamped(raw, minimum, maximum, fallback) { return Coerce.clamped(raw, minimum, maximum, fallback); }
function deformEnabled(raw) { return Coerce.deformEnabled(raw); }
function gapUnits(rawGap) { return Coerce.gapUnits(rawGap); }
function lodFaces(rawLod) { return Coerce.lodFaces(rawLod); }
function plateOpacity(rawOpacity) { return Coerce.plateOpacity(rawOpacity); }
const DEFAULT_WINDOW_LAYER_THICKNESS = Coerce.DEFAULT_WINDOW_LAYER_THICKNESS;
const WINDOW_LAYER_THICKNESS_MIN = Coerce.WINDOW_LAYER_THICKNESS_MIN;
const WINDOW_LAYER_THICKNESS_MAX = Coerce.WINDOW_LAYER_THICKNESS_MAX;
function windowLayerThickness(raw) { return Coerce.windowLayerThickness(raw); }
function rotationOpacity(rawOpacity) { return Coerce.rotationOpacity(rawOpacity); }
const EDGE_COLOR_ON_DEFAULT = Coerce.EDGE_COLOR_ON_DEFAULT;
const EDGE_DEPTH_WRITE_DEFAULT = Coerce.EDGE_DEPTH_WRITE_DEFAULT;
const DEFAULT_WINDOW_LAYER_EDGE_COLOR = Coerce.DEFAULT_WINDOW_LAYER_EDGE_COLOR;
function edgeColor(raw) { return Coerce.edgeColor(raw); }

// ---- depth and LOD -----------------------------------------------------
function fittedGap(gap, maxRank) { return Depth.fittedGap(gap, maxRank); }
function layerDepthOut(rank, step) { return Depth.layerDepthOut(rank, step); }
function slabDepthOut(rank, step, thickness) { return Depth.slabDepthOut(rank, step, thickness); }
function plateDepth() { return Depth.plateDepth(); }
function layerWithinLod(index, currentFaceIndex, faceCount, lod) { return Depth.layerWithinLod(index, currentFaceIndex, faceCount, lod); }

// ---- per-shape placement ----------------------------------------------
function globeLayerPlacement(faceX, faceY, faceHeight, radius, halfSpan) { return Placement.globeLayerPlacement(faceX, faceY, faceHeight, radius, halfSpan); }
function planeLayerPlacement(faceX, faceY) { return Placement.planeLayerPlacement(faceX, faceY); }
function cylinderLayerPlacement(faceX, faceY, radius) { return Placement.cylinderLayerPlacement(faceX, faceY, radius); }
const STAR_LAYER_MAX_TENT = Placement.STAR_LAYER_MAX_TENT;
function foldedHalfSurface(x, halfWidth, angleDegrees) { return Placement.foldedHalfSurface(x, halfWidth, angleDegrees); }
function pointHalfSurface(x, angleDegrees) { return Placement.pointHalfSurface(x, angleDegrees); }
function starLayerSurface(faceX, faceY, faceWidth, faceHeight, pointPanels, angleDegrees) { return Placement.starLayerSurface(faceX, faceY, faceWidth, faceHeight, pointPanels, angleDegrees); }
function starLayerPatch(rect, face, layout) { return Placement.starLayerPatch(rect, face, layout); }

// ---- curved patches ----------------------------------------------------
const LAYER_PATCH_COL_PX = Patch.LAYER_PATCH_COL_PX;
const LAYER_PATCH_ROW_PX = Patch.LAYER_PATCH_ROW_PX;
const LAYER_PATCH_MAX_COLS = Patch.LAYER_PATCH_MAX_COLS;
const LAYER_PATCH_MAX_ROWS = Patch.LAYER_PATCH_MAX_ROWS;
function layerPatchBudget(windowWidth, windowHeight) { return Patch.layerPatchBudget(windowWidth, windowHeight); }
function emptyPatch() { return Patch.emptyPatch(); }
function patchBounds(rect, face) { return Patch.patchBounds(rect, face); }
function curvedLayerPatch(rect, face, layout, mode) { return Patch.curvedLayerPatch(rect, face, layout, mode); }
function globeLayerPatch(rect, face, layout) { return Patch.globeLayerPatch(rect, face, layout); }
function cylinderLayerPatch(rect, face, layout) { return Patch.cylinderLayerPatch(rect, face, layout); }

// ---- slab covers and rim ----------------------------------------------
function offsetPoint(position, normal, distance) { return Slab.offsetPoint(position, normal, distance); }
function patchParts(patch) { return Slab.patchParts(patch); }
function patchOffset(patch, distance) { return Slab.patchOffset(patch, distance); }
function slabWallGeometry(edge, thickness, faceWidth, faceHeight) { return Slab.slabWallGeometry(edge, thickness, faceWidth, faceHeight); }
const RIM_EPSILON = Rim.RIM_EPSILON;
function rimEdgeNormal(ux, uy, uz, normal) { return Rim.rimEdgeNormal(ux, uy, uz, normal); }
function pushAll(target, values) { return Rim.pushAll(target, values); }
function edgeKey(a, b) { return Rim.edgeKey(a, b); }
function boundaryEdges(indexes) { return Rim.boundaryEdges(indexes); }
function unitEdgeDirection(pa, pb) { return Rim.unitEdgeDirection(pa, pb); }
function rimQuadPositions(pa, pb, na, nb, thickness) { return Rim.rimQuadPositions(pa, pb, na, nb, thickness); }
function rimQuadNormals(direction, na, nb) { return Rim.rimQuadNormals(direction, na, nb); }
function rimQuadUvs(uvs, positions, a, b) { return Rim.rimQuadUvs(uvs, positions, a, b); }
function appendRimQuad(rim, edge, parts, thickness) { return Rim.appendRimQuad(rim, edge, parts, thickness); }
const RIM_POINT_QUANTUM = Rim.RIM_POINT_QUANTUM;
function rimPointKey(point) { return Rim.rimPointKey(point); }
function rimGeometricEdgeKey(pa, pb) { return Rim.rimGeometricEdgeKey(pa, pb); }
function edgeRimPatch(patch, thickness) { return Rim.edgeRimPatch(patch, thickness); }

// ---- grab LOD and bbox crop -------------------------------------------
const GRAB_HALF_RATIO = Grab.GRAB_HALF_RATIO;
const GRAB_MAX_PX = Grab.GRAB_MAX_PX;
const GRAB_QUARTER_RATIO = Grab.GRAB_QUARTER_RATIO;
function grabScale(viewRatio, faceWidth, faceHeight) { return Grab.grabScale(viewRatio, faceWidth, faceHeight); }
const BBOX_IDENTITY_TOL = Grab.BBOX_IDENTITY_TOL;
function visibleSubRect(rowWidth, rowHeight, frameWidth, frameHeight) { return Grab.visibleSubRect(rowWidth, rowHeight, frameWidth, frameHeight); }
function bboxToUv(bbox, itemWidth, itemHeight) { return Grab.bboxToUv(bbox, itemWidth, itemHeight); }
function bboxIsFull(bbox, itemWidth, itemHeight) { return Grab.bboxIsFull(bbox, itemWidth, itemHeight); }
