/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "./helpers.js" as Helpers
.import "./background.js" as BackgroundMod
.import "./camera.js" as CameraMod
.import "./cylinder.js" as CylinderMod
.import "./caps.js" as CapsMod
.import "./interior.js" as InteriorMod
.import "./floor.js" as FloorMod
.import "./input.js" as InputMod
.import "./presets.js" as PresetMod
.import "./sources.js" as SourcesMod
.import "./transitions.js" as TransitionMod

// Facade: the full Constants.* API lives in the per-section modules
// (helpers/background/camera/cylinder/caps/interior/floor/presets/sources).
// Values re-export as const aliases; functions as thin wrappers so
// qmllint/qmlls infer their types (a const alias hides the signature).
// Names are emitted once (helpers first): submodule-local helper aliases
// (isFiniteNumber/finiteOr/...) must not be redeclared here.
// check-schema.py reads the enum tables and defaults in those modules.

// --- helpers ---
const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;
function pick(value, known, fallback) { return Helpers.pick(value, known, fallback); }
function flag(raw, fallback) { return Helpers.flag(raw, fallback); }
function clamp01(value) { return Helpers.clamp01(value); }
function percent01(value, fallback) { return Helpers.percent01(value, fallback); }
function hexColorOr(rawColor, fallback) { return Helpers.hexColorOr(rawColor, fallback); }
function localSource(value, schemes) { return Helpers.localSource(value, schemes); }
// --- background ---
const Background = BackgroundMod.Background;
const BackgroundImageLayout = BackgroundMod.BackgroundImageLayout;
const BackgroundImageFit = BackgroundMod.BackgroundImageFit;
const DEFAULT_IMAGE_FIT = BackgroundMod.DEFAULT_IMAGE_FIT;
const DEFAULT_DIM_AMOUNT = BackgroundMod.DEFAULT_DIM_AMOUNT;
const DEFAULT_BACKGROUND_SPIN = BackgroundMod.DEFAULT_BACKGROUND_SPIN;
const DEFAULT_SNOW_OVERLAY = BackgroundMod.DEFAULT_SNOW_OVERLAY;
const DEFAULT_SNOW_OVERLAY_AMOUNT = BackgroundMod.DEFAULT_SNOW_OVERLAY_AMOUNT;
const SNOW_OVERLAY_AMOUNT_MIN = BackgroundMod.SNOW_OVERLAY_AMOUNT_MIN;
const SNOW_OVERLAY_AMOUNT_MAX = BackgroundMod.SNOW_OVERLAY_AMOUNT_MAX;
const DEFAULT_GRADIENT_STOP = BackgroundMod.DEFAULT_GRADIENT_STOP;
const BackgroundGradientType = BackgroundMod.BackgroundGradientType;
const BackgroundGradientRotation = BackgroundMod.BackgroundGradientRotation;
const CapBackgroundPaint = BackgroundMod.CapBackgroundPaint;
const DEFAULT_PANORAMA_PATH = BackgroundMod.DEFAULT_PANORAMA_PATH;
function backgroundMode(value) { return BackgroundMod.backgroundMode(value); }
function backgroundName(value) { return BackgroundMod.backgroundName(value); }
function usesEquirectMapping(mapping) { return BackgroundMod.usesEquirectMapping(mapping); }
function imageFit(value) { return BackgroundMod.imageFit(value); }
function dimOpacity(enabled, amount) { return BackgroundMod.dimOpacity(enabled, amount); }
function skyBoxExposure(enabled, rotating, amount) { return BackgroundMod.skyBoxExposure(enabled, rotating, amount); }
function backgroundSpin(raw) { return BackgroundMod.backgroundSpin(raw); }
function snowOverlayAmount(raw) { return BackgroundMod.snowOverlayAmount(raw); }
function gradientStopPosition(value) { return BackgroundMod.gradientStopPosition(value); }
function gradientRotationAngle(mode, yawDegrees) { return BackgroundMod.gradientRotationAngle(mode, yawDegrees); }
function gradientVisibleSpan(w, h, angleDeg, horizontal) { return BackgroundMod.gradientVisibleSpan(w, h, angleDeg, horizontal); }
function gradientStopMargin(w, h, angleDeg, horizontal) { return BackgroundMod.gradientStopMargin(w, h, angleDeg, horizontal); }
function gradientFollows(mode) { return BackgroundMod.gradientFollows(mode); }
function capBackgroundPaint(mode, equirect, hasImage, spherical) { return BackgroundMod.capBackgroundPaint(mode, equirect, hasImage, spherical); }
function capBackgroundSource(mode, equirect, imageSource, spherical) { return BackgroundMod.capBackgroundSource(mode, equirect, imageSource, spherical); }
// --- camera ---
const Shape = CameraMod.Shape;
const STAR_TENT_DEG = CameraMod.STAR_TENT_DEG;
const DEFAULT_STAR_POINT_DEPTH = CameraMod.DEFAULT_STAR_POINT_DEPTH;
const STAR_POINT_DEPTH_MIN = CameraMod.STAR_POINT_DEPTH_MIN;
const STAR_POINT_DEPTH_MAX = CameraMod.STAR_POINT_DEPTH_MAX;
function starPointDepth(raw) { return CameraMod.starPointDepth(raw); }
const DEFAULT_CUBE_FACE_DISPLACEMENT = CameraMod.DEFAULT_CUBE_FACE_DISPLACEMENT;
function shape(value) { return CameraMod.shape(value); }
function shapeName(value) { return CameraMod.shapeName(value); }
const DEFAULT_FACE_OPACITY = CameraMod.DEFAULT_FACE_OPACITY;
const DEFAULT_FACE_ROTATION_OPACITY = CameraMod.DEFAULT_FACE_ROTATION_OPACITY;
const DEFAULT_ROTATION_TRANSPARENCY = CameraMod.DEFAULT_ROTATION_TRANSPARENCY;
const DEFAULT_DESKTOP_LABELS = CameraMod.DEFAULT_DESKTOP_LABELS;
const DesktopLabelPosition = CameraMod.DesktopLabelPosition;
const DEFAULT_DESKTOP_LABEL_POSITION = CameraMod.DEFAULT_DESKTOP_LABEL_POSITION;
function desktopLabelPosition(value) { return CameraMod.desktopLabelPosition(value); }
const DEFAULT_DESKTOP_LABEL_SIZE = CameraMod.DEFAULT_DESKTOP_LABEL_SIZE;
function desktopLabelSize(raw) { return CameraMod.desktopLabelSize(raw); }
const DEFAULT_DESKTOP_LABEL_OPACITY = CameraMod.DEFAULT_DESKTOP_LABEL_OPACITY;
function desktopLabelOpacity(raw) { return CameraMod.desktopLabelOpacity(raw); }
const DEFAULT_UNFOLD_ON_OPEN = CameraMod.DEFAULT_UNFOLD_ON_OPEN;
const DEFAULT_FISHEYE = CameraMod.DEFAULT_FISHEYE;
const FISHEYE_BASE_FOV_DEG = CameraMod.FISHEYE_BASE_FOV_DEG;
const FISHEYE_FOV_DEG = CameraMod.FISHEYE_FOV_DEG;
const MIN_FACE_OPACITY = CameraMod.MIN_FACE_OPACITY;
function drawOnScreen(cursorScreenOnly, cursorScreenName, sceneScreenName, multiScreen) { return CameraMod.drawOnScreen(cursorScreenOnly, cursorScreenName, sceneScreenName, multiScreen); }
function faceOpacity(restOpacity, rotationOpacity, rotating) { return CameraMod.faceOpacity(restOpacity, rotationOpacity, rotating); }
function faceFadeDuration(value) { return CameraMod.faceFadeDuration(value); }
const DEFAULT_AUTO_ROTATE = CameraMod.DEFAULT_AUTO_ROTATE;
const DEFAULT_AUTO_ROTATE_DELAY = CameraMod.DEFAULT_AUTO_ROTATE_DELAY;
const DEFAULT_AUTO_ROTATE_SPEED = CameraMod.DEFAULT_AUTO_ROTATE_SPEED;
function autoRotateDelay(raw) { return CameraMod.autoRotateDelay(raw); }
function autoRotateSpeed(raw) { return CameraMod.autoRotateSpeed(raw); }
const DISTANCE_FACTOR_DEFAULT = CameraMod.DISTANCE_FACTOR_DEFAULT;
const DISTANCE_FACTOR_MIN = CameraMod.DISTANCE_FACTOR_MIN;
const DISTANCE_FACTOR_MAX = CameraMod.DISTANCE_FACTOR_MAX;
function distanceFactor(raw) { return CameraMod.distanceFactor(raw); }
const SHEET_AZIMUTH_LIMIT_DEG = CameraMod.SHEET_AZIMUTH_LIMIT_DEG;
function sheetAzimuthLimit(count) { return CameraMod.sheetAzimuthLimit(count); }
function normalizeSheetAzimuth(azimuth) { return CameraMod.normalizeSheetAzimuth(azimuth); }
function clampAzimuthRange(azimuth, min, max) { return CameraMod.clampAzimuthRange(azimuth, min, max); }
function sheetDesktopAt(azimuth, count) { return CameraMod.sheetDesktopAt(azimuth, count); }
function flatAzimuthRange(count) { return CameraMod.flatAzimuthRange(count); }
function azimuthRangeFor(shape, count, hasArcMesh) { return CameraMod.azimuthRangeFor(shape, count, hasArcMesh); }
const CAMERA_KEY_STEP_DEG = CameraMod.CAMERA_KEY_STEP_DEG;
const CAMERA_ZOOM_STEP = CameraMod.CAMERA_ZOOM_STEP;
const CAMERA_KEY_HOLD_HZ = CameraMod.CAMERA_KEY_HOLD_HZ;
function nudgeAzimuth(azimuth, direction, step, min, max) { return CameraMod.nudgeAzimuth(azimuth, direction, step, min, max); }
function stepElevation(elevation, direction, min, max, step) { return CameraMod.stepElevation(elevation, direction, min, max, step); }
function stepZoom(radius, direction, min, max, factor) { return CameraMod.stepZoom(radius, direction, min, max, factor); }
function holdSteps(dtSeconds, hz) { return CameraMod.holdSteps(dtSeconds, hz); }
const DEFAULT_PAN_LIMIT = CameraMod.DEFAULT_PAN_LIMIT;
function panOffset(x, y, dx, dy, radius, limits) { return CameraMod.panOffset(x, y, dx, dy, radius, limits); }
const INERTIA_DECAY_SECONDS = CameraMod.INERTIA_DECAY_SECONDS;
const INERTIA_MAX_SPEED_DEG = CameraMod.INERTIA_MAX_SPEED_DEG;
const INERTIA_STOP_SPEED_DEG = CameraMod.INERTIA_STOP_SPEED_DEG;
const INERTIA_DT_MAX = CameraMod.INERTIA_DT_MAX;
function inertiaVelocity(raw) { return CameraMod.inertiaVelocity(raw); }
function inertiaStep(velocity, dt) { return CameraMod.inertiaStep(velocity, dt); }
function inertiaStopped(velocity) { return CameraMod.inertiaStopped(velocity); }
function angularDistance(a, b) { return CameraMod.angularDistance(a, b); }
function nearestFaceAngle(azimuth, faces, min, max) { return CameraMod.nearestFaceAngle(azimuth, faces, min, max); }
function zoomRadius(radius, factor, min, max) { return CameraMod.zoomRadius(radius, factor, min, max); }
// --- input ---
const EdgeAction = InputMod.EdgeAction;
const EdgeSide = InputMod.EdgeSide;
const DEFAULT_DRAG_INERTIA = InputMod.DEFAULT_DRAG_INERTIA;
const DEFAULT_WHEEL_ROTATE = InputMod.DEFAULT_WHEEL_ROTATE;
const DEFAULT_EDGE_ACTION = InputMod.DEFAULT_EDGE_ACTION;
const DEFAULT_EDGE_SIDE = InputMod.DEFAULT_EDGE_SIDE;
const DEFAULT_GESTURES_ON = InputMod.DEFAULT_GESTURES_ON;
const DEFAULT_WALL_MODE = InputMod.DEFAULT_WALL_MODE;
const DEFAULT_MULTI_SCREEN = InputMod.DEFAULT_MULTI_SCREEN;
function edgeAction(value) { return InputMod.edgeAction(value); }
function edgeSide(value) { return InputMod.edgeSide(value); }
function neighborDesktopIndex(current, count, delta) { return InputMod.neighborDesktopIndex(current, count, delta); }
// --- cylinder ---
const CYLINDER_SEGMENTS = CylinderMod.CYLINDER_SEGMENTS;
const GLOBE_SEGMENTS_U = CylinderMod.GLOBE_SEGMENTS_U;
const CAP_DISC_SEGMENTS = CylinderMod.CAP_DISC_SEGMENTS;
const GLOBE_CAP_ROW_DEG = CylinderMod.GLOBE_CAP_ROW_DEG;
const DEFAULT_GLOBE_CAP_SHARE = CylinderMod.DEFAULT_GLOBE_CAP_SHARE;
const GLOBE_CAP_SHARE_MIN = CylinderMod.GLOBE_CAP_SHARE_MIN;
const GLOBE_CAP_SHARE_MAX = CylinderMod.GLOBE_CAP_SHARE_MAX;
function globeCapSharePercent(raw) { return CylinderMod.globeCapSharePercent(raw); }
function globeRadius(count, faceWidth, gap) { return CylinderMod.globeRadius(count, faceWidth, gap); }
function cylinderRadius(count, faceWidth, gap) { return CylinderMod.cylinderRadius(count, faceWidth, gap); }
function finiteFaces(list) { return CylinderMod.finiteFaces(list); }
function standingFace(faces, norm, threshold) { return CylinderMod.standingFace(faces, norm, threshold); }
function nextFaceInDirection(faces, norm, step) { return CylinderMod.nextFaceInDirection(faces, norm, step); }
function wrapFace(faces, step) { return CylinderMod.wrapFace(faces, step); }
function bandedArrowAzimuth(faces, norm, step, threshold, fallback) { return CylinderMod.bandedArrowAzimuth(faces, norm, step, threshold, fallback); }
function ringArrowAzimuth(faces, current, centre, step, threshold) { return CylinderMod.ringArrowAzimuth(faces, current, centre, step, threshold); }
function arrowAzimuth(currentAzimuth, direction, tick, azimuthMin, azimuthMax, faceAzimuths) { return CylinderMod.arrowAzimuth(currentAzimuth, direction, tick, azimuthMin, azimuthMax, faceAzimuths); }
// --- caps ---
const CapTopContent = CapsMod.CapTopContent;
const CapBottomContent = CapsMod.CapBottomContent;
const CapTopGradientType = CapsMod.CapTopGradientType;
const CapBottomGradientType = CapsMod.CapBottomGradientType;
const CapTopImageFit = CapsMod.CapTopImageFit;
const CapBottomImageFit = CapsMod.CapBottomImageFit;
const DEFAULT_CAP_TOP_CONTENT = CapsMod.DEFAULT_CAP_TOP_CONTENT;
const DEFAULT_CAP_BOTTOM_CONTENT = CapsMod.DEFAULT_CAP_BOTTOM_CONTENT;
const DEFAULT_CAP_TOP_GRADIENT_TYPE = CapsMod.DEFAULT_CAP_TOP_GRADIENT_TYPE;
const DEFAULT_CAP_TOP_IMAGE_FIT = CapsMod.DEFAULT_CAP_TOP_IMAGE_FIT;
const DEFAULT_CAP_OPACITY = CapsMod.DEFAULT_CAP_OPACITY;
function capOpacity(value) { return CapsMod.capOpacity(value); }
function capContent(value) { return CapsMod.capContent(value); }
function capGradientType(value) { return CapsMod.capGradientType(value); }
function capImageFit(value) { return CapsMod.capImageFit(value); }
function capImageSource(value) { return CapsMod.capImageSource(value); }
function capPaint(content, imageReady, backgroundImagePainted, backgroundGradientPainted) { return CapsMod.capPaint(content, imageReady, backgroundImagePainted, backgroundGradientPainted); }
function capImageSlice(imageWidth, imageHeight, capHalf, north, spherical) { return CapsMod.capImageSlice(imageWidth, imageHeight, capHalf, north, spherical); }
function capSideVisible(sideOn, volumeClosed, hasMesh) { return CapsMod.capSideVisible(sideOn, volumeClosed, hasMesh); }
// --- interior ---
const DEFAULT_LOW_QUALITY = InteriorMod.DEFAULT_LOW_QUALITY;
const InteriorObject = InteriorMod.InteriorObject;
const ChristmasLightMode = InteriorMod.ChristmasLightMode;
const InteriorSource = InteriorMod.InteriorSource;
const InteriorFrame = InteriorMod.InteriorFrame;
const InteriorAnchorX = InteriorMod.InteriorAnchorX;
const InteriorAnchorY = InteriorMod.InteriorAnchorY;
const InteriorOffsetXUnits = InteriorMod.InteriorOffsetXUnits;
const InteriorOffsetYUnits = InteriorMod.InteriorOffsetYUnits;
const InteriorImageFacing = InteriorMod.InteriorImageFacing;
const InteriorSide = InteriorMod.InteriorSide;
const ModelExample = InteriorMod.ModelExample;
const DEFAULT_INTERIOR_SOURCE = InteriorMod.DEFAULT_INTERIOR_SOURCE;
const DEFAULT_MODEL_EXAMPLE = InteriorMod.DEFAULT_MODEL_EXAMPLE;
const EXAMPLE_PATHS = InteriorMod.EXAMPLE_PATHS;
const DEFAULT_INTERIOR_OBJECT = InteriorMod.DEFAULT_INTERIOR_OBJECT;
const DEFAULT_INTERIOR_FRAME = InteriorMod.DEFAULT_INTERIOR_FRAME;
const DEFAULT_INTERIOR_ANCHOR_X = InteriorMod.DEFAULT_INTERIOR_ANCHOR_X;
const DEFAULT_INTERIOR_ANCHOR_Y = InteriorMod.DEFAULT_INTERIOR_ANCHOR_Y;
const DEFAULT_INTERIOR_OFFSET_UNITS = InteriorMod.DEFAULT_INTERIOR_OFFSET_UNITS;
const OFFSET_UNITS = InteriorMod.OFFSET_UNITS;
const DEFAULT_INTERIOR_IMAGE_FACING = InteriorMod.DEFAULT_INTERIOR_IMAGE_FACING;
const DEFAULT_INTERIOR_SIDE = InteriorMod.DEFAULT_INTERIOR_SIDE;
const INTERIOR_COLOR_DEFAULT = InteriorMod.INTERIOR_COLOR_DEFAULT;
const INTERIOR_FIT = InteriorMod.INTERIOR_FIT;
const INTERIOR_PERCENT_LIMIT = InteriorMod.INTERIOR_PERCENT_LIMIT;
const INTERIOR_PIXEL_LIMIT = InteriorMod.INTERIOR_PIXEL_LIMIT;
const MODEL_SCALE_DEFAULT = InteriorMod.MODEL_SCALE_DEFAULT;
const MODEL_SCALE_MIN = InteriorMod.MODEL_SCALE_MIN;
const MODEL_SCALE_MAX = InteriorMod.MODEL_SCALE_MAX;
const DEFAULT_MODEL_CLIP = InteriorMod.DEFAULT_MODEL_CLIP;
const MODEL_CLIP_MAX = InteriorMod.MODEL_CLIP_MAX;
function interiorSource(value) { return InteriorMod.interiorSource(value); }
function modelExample(value) { return InteriorMod.modelExample(value); }
function examplePath(index) { return InteriorMod.examplePath(index); }
function interiorObject(value) { return InteriorMod.interiorObject(value); }
function interiorFrame(value) { return InteriorMod.interiorFrame(value); }
function interiorAnchorX(value) { return InteriorMod.interiorAnchorX(value); }
function interiorAnchorY(value) { return InteriorMod.interiorAnchorY(value); }
function interiorOffsetUnits(value) { return InteriorMod.interiorOffsetUnits(value); }
function interiorImageFacing(value) { return InteriorMod.interiorImageFacing(value); }
function interiorSide(value) { return InteriorMod.interiorSide(value); }
function interiorColor(rawColor) { return InteriorMod.interiorColor(rawColor); }
function lowQuality(requested) { return InteriorMod.lowQuality(requested); }
function lowQualityEffective(requested, modelFailed) { return InteriorMod.lowQualityEffective(requested, modelFailed); }
function modelScale(raw) { return InteriorMod.modelScale(raw); }
function modelClip(raw) { return InteriorMod.modelClip(raw); }
function interiorLightAngle(raw, fallback, min, max) { return InteriorMod.interiorLightAngle(raw, fallback, min, max); }
function interiorOffsetPx(raw, units, halfSpan) { return InteriorMod.interiorOffsetPx(raw, units, halfSpan); }
function interiorAnchorXOffset(anchor, halfX, objHalfX) { return InteriorMod.interiorAnchorXOffset(anchor, halfX, objHalfX); }
function interiorAnchorYOffset(anchor, halfY, objHalfY) { return InteriorMod.interiorAnchorYOffset(anchor, halfY, objHalfY); }
function interiorZ(side, isSheet, faceDistance, sheetGap, halfDepth) { return InteriorMod.interiorZ(side, isSheet, faceDistance, sheetGap, halfDepth); }
// --- floor ---
const DEFAULT_FLOOR = FloorMod.DEFAULT_FLOOR;
const FLOOR_DISTANCE_DEFAULT = FloorMod.FLOOR_DISTANCE_DEFAULT;
const FLOOR_SIZE_DEFAULT = FloorMod.FLOOR_SIZE_DEFAULT;
const FLOOR_IOR_DEFAULT = FloorMod.FLOOR_IOR_DEFAULT;
const FLOOR_OPACITY_DEFAULT = FloorMod.FLOOR_OPACITY_DEFAULT;
const FLOOR_COLOR_DEFAULT = FloorMod.FLOOR_COLOR_DEFAULT;
const DEFAULT_REFLECT_HULL = FloorMod.DEFAULT_REFLECT_HULL;
function floorDistance(raw) { return FloorMod.floorDistance(raw); }
function floorSizePercent(raw) { return FloorMod.floorSizePercent(raw); }
function floorIor(raw) { return FloorMod.floorIor(raw); }
function floorOpacity(raw) { return FloorMod.floorOpacity(raw); }
function floorStrength(ior) { return FloorMod.floorStrength(ior); }
function reflectHullMetalness(ior) { return FloorMod.reflectHullMetalness(ior); }
function reflectHullRoughness(ior) { return FloorMod.reflectHullRoughness(ior); }
function floorColor(rawColor) { return FloorMod.floorColor(rawColor); }
function floorEnabled(raw) { return FloorMod.floorEnabled(raw); }
function floorReflectWindows(raw) { return FloorMod.floorReflectWindows(raw); }
function floorReflectInterior(raw) { return FloorMod.floorReflectInterior(raw); }
// --- presets ---
const Preset = PresetMod.Preset;
const DEFAULT_PRESET = PresetMod.DEFAULT_PRESET;
const DEFAULT_PRESET_NAME = PresetMod.DEFAULT_PRESET_NAME;
const USER_PRESET_KEYS = PresetMod.USER_PRESET_KEYS;
const USER_PRESET_REQUIRED_KEYS = PresetMod.USER_PRESET_REQUIRED_KEYS;
const USER_PRESET_OPTIONAL_KEYS = PresetMod.USER_PRESET_OPTIONAL_KEYS;
const USER_PRESET_NUMBERS = PresetMod.USER_PRESET_NUMBERS;
const USER_PRESET_BOOLS = PresetMod.USER_PRESET_BOOLS;
const USER_PRESET_OPTIONAL_NUMBERS = PresetMod.USER_PRESET_OPTIONAL_NUMBERS;
const USER_PRESET_OPTIONAL_BOOLS = PresetMod.USER_PRESET_OPTIONAL_BOOLS;
function presetTable(value) { return PresetMod.presetTable(value); }
function presetPick(preset, key, raw) { return PresetMod.presetPick(preset, key, raw); }
function userPresetName(raw) { return PresetMod.userPresetName(raw); }
function parseUserPreset(text) { return PresetMod.parseUserPreset(text); }
function resolvePreset(userValues, factoryPreset, key, raw) { return PresetMod.resolvePreset(userValues, factoryPreset, key, raw); }
// --- transitions ---
const Transition = TransitionMod.Transition;
const DEFAULT_TRANSITION = TransitionMod.DEFAULT_TRANSITION;
const DEFAULT_WINDOW_WOBBLE = TransitionMod.DEFAULT_WINDOW_WOBBLE;
const DEFAULT_WINDOW_DRAG_MOVE = TransitionMod.DEFAULT_WINDOW_DRAG_MOVE;
function transition(value) { return TransitionMod.transition(value); }
// --- sources ---
function backgroundImageSource(value) { return SourcesMod.backgroundImageSource(value); }
function videoSource(value) { return SourcesMod.videoSource(value); }
function modelSource(value) { return SourcesMod.modelSource(value); }
function interiorImageSource(value) { return SourcesMod.interiorImageSource(value); }
