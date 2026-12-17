/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/common/geometry/gridLayout.js" as GridLayout

// qmllint: cameraRoot/solid are runtime owners passed by CubeCameraController; members resolve dynamically.
// qmllint disable unqualified missing-property

// WallMode state and pointer input: grid cell selection, world target (targetX/targetY), pan/wheel gestures.
Item {
  id: wall

  property var solid: null
  property var viewCamera: null
  property var cameraRoot: null
  property bool active: false
  property bool expoActive: false
  property bool wheelRotate: false
  property real animationDuration: 300
  property int selectedIndex: -1
  property real targetX: 0
  property real targetY: 0
  property bool panning: false
  property bool instant: false
  property real wheelAccum: 0
  readonly property int count: wall.solid != null ? wall.solid.faceCount : 0
  readonly property var layoutData: wall.solid != null ? wall.solid.wallLayoutData : null
  readonly property int cols: wall.layoutData != null ? wall.layoutData.cols : 0
  readonly property int rows: wall.layoutData != null ? wall.layoutData.rows : 0
  readonly property size faceSize: wall.solid != null ? wall.solid.faceSize : Qt.size(0, 0)
  readonly property real gap: wall.solid != null ? wall.solid.faceGap : 0

  function positionOf(index) {
    const safe = GridLayout.clampCell(index, wall.count);
    const data = wall.layoutData;
    if (safe < 0 || data == null || data.positions == null || safe >= data.positions.length) {
      return null;
    }
    const point = data.positions[safe];
    if (point == null) {
      return null;
    }
    const x = Number(point.x);
    const y = Number(point.y);
    if (!Number.isFinite(x) || !Number.isFinite(y)) {
      return null;
    }
    return {
      x: x,
      y: y
    };
  }

  function setTarget(x, y, animated) {
    const next = GridLayout.clampToCenters(x, y, wall.layoutData);
    if (animated === true) {
      wall.targetX = next.x;
      wall.targetY = next.y;
      return;
    }
    wall.instant = true;
    wall.targetX = next.x;
    wall.targetY = next.y;
    Qt.callLater(() => {
      wall.instant = false;
    });
  }

  // MultiScreen shared wall selection/target: applied programmatically
  // without publishing back (SharedPoseSync guards the echo).
  function applySharedState(index, x, y) {
    const safe = GridLayout.clampCell(index, wall.count);
    if (safe >= 0) {
      wall.selectedIndex = safe;
    }
    const next = GridLayout.clampToCenters(x, y, wall.layoutData);
    wall.instant = true;
    wall.targetX = next.x;
    wall.targetY = next.y;
    Qt.callLater(() => {
      wall.instant = false;
    });
  }

  function selectIndex(index, animated) {
    const safe = GridLayout.clampCell(index, wall.count);
    if (safe < 0) {
      return -1;
    }
    wall.selectedIndex = safe;
    const point = wall.positionOf(safe);
    if (point != null) {
      wall.setTarget(point.x, point.y, animated === true);
    }
    return safe;
  }

  function syncFromDesktop(animated) {
    if (wall.solid == null) {
      return -1;
    }
    const current = wall.solid.currentFaceIndex;
    const safe = current >= 0 && current < wall.count ? current : 0;
    return wall.selectIndex(safe, animated === true);
  }

  function nearestIndex() {
    return GridLayout.nearestCell(wall.targetX, wall.targetY, wall.count, wall.faceSize, wall.gap, wall.cols, wall.rows);
  }

  function snap(animated) {
    return wall.selectIndex(wall.nearestIndex(), animated !== false);
  }

  function step(dx, dy) {
    if (wall.expoActive) {
      return wall.selectedIndex;
    }
    const current = GridLayout.clampCell(wall.selectedIndex, wall.count);
    const next = GridLayout.stepCell(current, dx, dy, wall.cols, wall.rows, wall.count);
    return wall.selectIndex(next, true);
  }

  function cycle(delta) {
    return wall.selectIndex(GridLayout.cycleCell(wall.selectedIndex, wall.count, delta), true);
  }

  function first() {
    return wall.selectIndex(0, true);
  }

  function last() {
    return wall.selectIndex(wall.count - 1, true);
  }

  function beginPan() {
    wall.panning = true;
  }

  // Framing FOV is the stock base FOV: Fisheye widens the real camera FOV
  // and scales its pose radius by the tangent ratio, so world-px math must
  // keep using the base FOV with the base-scale radius.
  function framingFov() {
    if (wall.cameraRoot != null) {
      const baseFov = Number(wall.cameraRoot.baseFieldOfView);
      if (Number.isFinite(baseFov) && baseFov > 1 && baseFov < 179) {
        return baseFov;
      }
    }
    const rawFov = wall.viewCamera != null ? Number(wall.viewCamera.fieldOfView) : 45;
    return Number.isFinite(rawFov) && rawFov > 1 && rawFov < 179 ? rawFov : 45;
  }

  function pan(dxPixels, dyPixels, radius) {
    const next = GridLayout.panTarget(wall.targetX, wall.targetY, dxPixels, dyPixels, radius, wall.framingFov(), {
      height: wall.height,
      layout: wall.layoutData
    });
    wall.panning = true;
    wall.targetX = next.x;
    wall.targetY = next.y;
  }

  function endPan(animated) {
    wall.panning = false;
    return wall.snap(animated !== false);
  }

  function faceFitRadius() {
    const height = wall.solid != null ? Number(wall.solid.faceSize.height) : 0;
    const fov = wall.framingFov();
    const safeHeight = Number.isFinite(height) ? Math.max(0, height) : 0;
    return Math.max(1, 0.5 * safeHeight / Math.tan(0.5 * fov * Math.PI / 180));
  }

  function zoomMin() {
    if (wall.cameraRoot == null) {
      return 0;
    }
    return Math.min(Number(wall.cameraRoot.minRadius) || 0, wall.faceFitRadius() * 0.6);
  }

  function zoomMax() {
    if (wall.cameraRoot == null) {
      return 0;
    }
    return Math.max(Number(wall.cameraRoot.maxRadius) || 0, wall.overviewRadius() * 1.25);
  }

  function clampRadius(value) {
    const numeric = Number(value);
    if (!Number.isFinite(numeric)) {
      return wall.cameraRoot != null ? Number(wall.cameraRoot.radius) || 1 : 1;
    }
    if (wall.cameraRoot == null) {
      // No camera to bound against: keep the finite radius instead of 0.
      return numeric;
    }
    return Math.min(wall.zoomMax(), Math.max(wall.zoomMin(), numeric));
  }

  function applyWallZoom(delta) {
    const numeric = Number(delta);
    if (!Number.isFinite(numeric) || wall.cameraRoot == null) {
      return;
    }
    wall.cameraRoot.radius = wall.clampRadius(Number(wall.cameraRoot.radius) + Number(wall.cameraRoot.radius) * 0.1 * numeric);
  }

  // Distance that frames the whole wall grid: the same shared grid fit used
  // by UnfoldOnOpen and Expo (one margin, same layout data).
  function overviewRadius() {
    if (wall.cameraRoot != null && typeof wall.cameraRoot.gridRadius === "function") {
      return wall.cameraRoot.gridRadius(1.12);
    }
    const data = wall.layoutData;
    const width = data != null ? Math.max(1, Number(data.width) || 1) : 1;
    const height = data != null ? Math.max(1, Number(data.height) || 1) : 1;
    const aspect = wall.width > 0 && wall.height > 0 ? wall.width / wall.height : 16 / 9;
    const halfFov = 0.5 * wall.framingFov() * Math.PI / 180;
    const fitV = 0.5 * height / Math.tan(halfFov);
    const fitH = 0.5 * width / (Math.tan(halfFov) * aspect);
    return Math.max(fitV, fitH) * 1.12;
  }

  function notifyTarget() {
    if (wall.cameraRoot != null) {
      wall.cameraRoot.updateCamera();
    }
  }
  onTargetXChanged: wall.notifyTarget()
  onTargetYChanged: wall.notifyTarget()
  onActiveChanged: {
    if (!wall.active) {
      wall.panning = false;
      wall.instant = false;
      wall.wheelAccum = 0;
    }
  }
  // Expo cancels a live pan and keeps the selected cell.
  onExpoActiveChanged: {
    if (wall.expoActive) {
      wall.panning = false;
      wall.wheelAccum = 0;
    }
  }

  // Left drag pans the frontal wall (NoModifier keeps Ctrl+Left free for
  // WindowDragMove); releasing snaps to the nearest cell.
  DragHandler {
    id: wallPanDrag

    target: null
    acceptedButtons: Qt.LeftButton
    acceptedModifiers: Qt.NoModifier
    enabled: wall.active && !wall.expoActive && wall.cameraRoot != null && !wall.cameraRoot.followShared
    property vector2d lastPos: Qt.vector2d(0, 0)
    onActiveChanged: {
      if (wallPanDrag.active) {
        wall.cameraRoot.cancelInertia();
        wall.cameraRoot.wheelAccum = 0;
        wall.cameraRoot.forceActiveFocus();
        wall.beginPan();
        wallPanDrag.lastPos = Qt.vector2d(centroid.position.x, centroid.position.y);
      } else if (wall.active && !wall.expoActive) {
        wall.endPan(true);
      }
    }
    onCentroidChanged: {
      if (!wallPanDrag.active) {
        return;
      }
      const current = Qt.vector2d(centroid.position.x, centroid.position.y);
      wall.pan(current.x - wallPanDrag.lastPos.x, current.y - wallPanDrag.lastPos.y, wall.cameraRoot.radius);
      wallPanDrag.lastPos = current;
    }
  }

  // Middle drag pans the same target and snaps on release (coherent with
  // left-drag pan; the cube's middle pan keeps its own handler off wall mode).
  DragHandler {
    id: wallMiddlePan

    target: null
    acceptedButtons: Qt.MiddleButton
    acceptedModifiers: Qt.NoModifier
    enabled: wall.active && !wall.expoActive && wall.cameraRoot != null && !wall.cameraRoot.followShared
    property vector2d lastPos: Qt.vector2d(0, 0)
    onActiveChanged: {
      if (wallMiddlePan.active) {
        wall.cameraRoot.cancelInertia();
        wall.cameraRoot.wheelAccum = 0;
        wall.cameraRoot.forceActiveFocus();
        wall.beginPan();
        wallMiddlePan.lastPos = Qt.vector2d(centroid.position.x, centroid.position.y);
      } else if (wall.active && !wall.expoActive) {
        wall.endPan(true);
      }
    }
    onCentroidChanged: {
      if (!wallMiddlePan.active) {
        return;
      }
      const current = Qt.vector2d(centroid.position.x, centroid.position.y);
      wall.pan(current.x - wallMiddlePan.lastPos.x, current.y - wallMiddlePan.lastPos.y, wall.cameraRoot.radius);
      wallMiddlePan.lastPos = current;
    }
  }

  // Wheel: WheelRotate moves the selected cell horizontally; otherwise zoom.
  WheelHandler {
    orientation: Qt.Vertical
    target: null
    enabled: wall.active && !wall.expoActive && wall.cameraRoot != null && !wall.cameraRoot.followShared
    onWheel: event => {
      wall.cameraRoot.cancelInertia();
      wall.cameraRoot.forceActiveFocus();
      const sign = event.inverted ? -1 : 1;
      if (wall.wheelRotate) {
        wall.wheelAccum += sign * event.angleDelta.y;
        while (wall.wheelAccum >= 120) {
          wall.wheelAccum -= 120;
          wall.step(1, 0);
        }
        while (wall.wheelAccum <= -120) {
          wall.wheelAccum += 120;
          wall.step(-1, 0);
        }
        return;
      }
      wall.wheelAccum = 0;
      wall.applyWallZoom(sign * event.angleDelta.y * 0.01);
    }
  }

  Behavior on targetX {
    enabled: !wall.panning && !wall.instant

    NumberAnimation {
      duration: wall.animationDuration
      easing.type: Easing.OutCubic
    }
  }

  Behavior on targetY {
    enabled: !wall.panning && !wall.instant

    NumberAnimation {
      duration: wall.animationDuration
      easing.type: Easing.OutCubic
    }
  }
}
