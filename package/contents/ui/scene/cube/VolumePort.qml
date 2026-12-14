/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Read-only geometry port of the solid consumed by the interior. Cube.qml
// binds every value; the port owns no math and only forwards faceAzimuth to
// its bound provider. Interior and its branches depend on this type, never
// on Cube.

import QtQuick

QtObject {
  id: port

  // --- inner volume (halfX/halfY/halfZ already resolved for the shape) ---
  property real halfX: 0
  property real halfY: 0
  property real halfZ: 0
  property bool isSheet: false
  property real facePlaneDistance: 0
  property real sheetGap: 0
  property int shape: 0
  // --- shape state ---
  property bool globeActive: false
  property real globeRadius: 0
  // Resolved GlobeCapShare percent (the band height lives in globeGeometry).
  property int globeCapShare: 0
  property real starPanelRadius: 0
  property bool volumeClosed: false
  property int faceCount: 0
  property int currentFaceIndex: -1
  property size faceSize: Qt.size(0, 0)
  property quaternion interiorCameraRotation: Qt.quaternion(1, 0, 0, 0)
  // --- wall/tank geometry also read by the aquarium and Christmas scenes ---
  property real wallRadius: 0
  property real wallHalfHeight: 0
  property bool cylinderActive: false
  property int geometryCount: 0
  property bool starPointPanels: false
  property var tankShape: null

  // Bound by Cube.qml: port.faceAzimuth(index) delegates to the solid.
  property var faceAzimuthSource: null

  function faceAzimuth(index) {
    return port.faceAzimuthSource !== null ? port.faceAzimuthSource(index) : 0;
  }
}
