/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Radial hull gradient (Background == Gradient, type Radial): one ShapePath
// filled with a RadialGradient. The ONLY QtQuick.Shapes import of the effect,
// isolated here so HullGradient's Loader degrades to linear without it
// (ADR-022). Beyond centerRadius the last stop keeps painting, so the radius
// covers the screen corners; turning moves the FOCAL point (ADR-017).
import QtQuick
import QtQuick.Shapes

Item {
  id: root

  property color firstColor: "#000000"
  property color secondColor: "#000000"
  // Second stop in 0..1, already clamped upstream by constants.js.
  property real stopPosition: 0.5
  // Focal offset from the centre in px and the turn angle in radians, pushed
  // by HullGradient (no scene-graph walking from here).
  property real focalDistance: 0
  property real rotationRadians: 0

  Shape {
    anchors.fill: parent
    ShapePath {
      strokeColor: "transparent"
      strokeWidth: 0
      fillGradient: RadialGradient {
        centerX: root.width / 2
        centerY: root.height / 2
        // focalX/focalY default to (0,0) = top-left corner: set explicitly
        // at the centre, orbited when the gradient follows the cube.
        focalX: root.width / 2 + root.focalDistance * Math.cos(root.rotationRadians)
        focalY: root.height / 2 + root.focalDistance * Math.sin(root.rotationRadians)
        // Corners sit at <= 0.707 * max(w, h); 0.75 covers them with margin.
        centerRadius: Math.max(root.width, root.height) * 0.75
        GradientStop {
          position: 0.0
          color: root.firstColor
        }
        GradientStop {
          position: root.stopPosition
          color: root.secondColor
        }
        GradientStop {
          position: 1.0
          color: root.secondColor
        }
      }
      startX: 0
      startY: 0
      PathLine {
        x: root.width
        y: 0
      }
      PathLine {
        x: root.width
        y: root.height
      }
      PathLine {
        x: 0
        y: root.height
      }
      PathLine {
        x: 0
        y: 0
      }
    }
  }
}
