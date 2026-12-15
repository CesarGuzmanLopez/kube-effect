/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Shared navigation state across outputs (MultiScreen): pose, wall selection
// and mode flags. Each ScreenView reads/writes the object; the flags stay
// untouched when MultiScreen is off.
import QtQuick

QtObject {
  id: shared

  property bool hasPose: false
  property real yaw: 0
  property real pitch: 0
  property real radius: 0
  property real panX: 0
  property real panY: 0
  property int wallSelectedIndex: -1
  property real wallTargetX: 0
  property real wallTargetY: 0
  property bool expoActive: false
  property bool scaleActive: false
  property int scaleSelectedIndex: 0
  property int desktopRevision: 0
}
