/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Orientation marker on the caps (CapContent Arrow, the schema default): a
// uniform cap cannot show rotation/mirror, this asymmetric marker can.
// THREE parts: background = CapColor, slim cyan arrow (#00ffff) pointing at
// the item's TOP edge (dark hairline stroke so it reads on light caps),
// magenta corner glyph (#ff00ff: a small rounded square inset from TOP-
// LEFT). The isosceles arrow alone cannot tell mirror from rotation; the
// glyph breaks the tie (mirror moves it to the other x-side, rotation to
// another corner).
// Shapes is OPTIONAL: the ONLY cap file importing it, loaded by
// Cap.qml's Loader; without it the cap falls back to CapColor, one warn.
// UV CONVENTION (real ProceduralMesh mapping): u = 0.5 + x/(2 rho),
// v = 0.5 + z/(2 rho); the item's TOP edge lands at v=1 = local +z = face 0
// azimuth, so "arrow up" = toward desktop 1 on both caps. The bottom cap's
// Z flip mirrors u and preserves v: arrow keeps its azimuth, quadrant
// changes sides.
import QtQuick
import QtQuick.Shapes

Item {
  id: capArrow

  // Solid background so the cap border reads against the hull (the CapColor
  // kwinrc value, bound by Cap.qml).
  property color color1: "#1b3fd8"

  Rectangle {
    anchors.fill: parent
    color: capArrow.color1
  }

  // Corner glyph (handedness marker): a small rounded square pinned to the
  // top-left corner, not a centred shape, so a horizontal mirror and a 180
  // rotation land it in DIFFERENT places.
  Rectangle {
    x: capArrow.width * 0.06
    y: capArrow.height * 0.06
    width: capArrow.width * 0.24
    height: capArrow.width * 0.24
    radius: capArrow.width * 0.07
    color: "#ff00ff"
  }

  // Arrow: slim, head near the top edge, tail centred; cyan fill with a
  // dark semi-transparent hairline for contrast on light backgrounds.
  // Round joins barely soften the tips (no PathCubic needed).
  Shape {
    anchors.fill: parent
    ShapePath {
      strokeColor: "#730a143c"
      strokeWidth: 3
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      fillColor: "#00ffff"
      fillRule: ShapePath.WindingFill
      startX: capArrow.width * 0.5
      startY: capArrow.height * 0.11
      PathLine {
        x: capArrow.width * 0.65
        y: capArrow.height * 0.4
      }
      PathLine {
        x: capArrow.width * 0.565
        y: capArrow.height * 0.4
      }
      PathLine {
        x: capArrow.width * 0.565
        y: capArrow.height * 0.86
      }
      PathLine {
        x: capArrow.width * 0.435
        y: capArrow.height * 0.86
      }
      PathLine {
        x: capArrow.width * 0.435
        y: capArrow.height * 0.4
      }
      PathLine {
        x: capArrow.width * 0.35
        y: capArrow.height * 0.4
      }
      PathLine {
        x: capArrow.width * 0.5
        y: capArrow.height * 0.11
      }
    }
  }
}
