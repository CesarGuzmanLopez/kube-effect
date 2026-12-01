/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Orientation marker on the caps (CapContent Arrow, ADR-027, schema
// default): a uniform cap cannot show rotation/mirror, this asymmetric
// marker can. THREE parts: background = CapColor, cyan arrow (#00ffff)
// pointing at the item's TOP edge, magenta quadrant (#ff00ff) at TOP-LEFT
// (a plain Rectangle: needs no Shapes). The isosceles arrow alone cannot
// tell mirror from rotation; the quadrant breaks the tie (mirror moves it
// to the other x-side, rotation to another corner).
// Shapes is OPTIONAL (ADR-022): the ONLY cap file importing it, loaded by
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

  // Solid background so the cap border reads against the hull (the KCM
  // "Color de las tapas" value, bound by Cap.qml).
  property color color1: "#1b3fd8"

  Rectangle {
    anchors.fill: parent
    color: capArrow.color1
  }

  // Corner box (handedness marker): a quadrant, not a centred shape, so a
  // horizontal mirror and a 180 rotation land it in DIFFERENT places.
  Rectangle {
    x: 0
    y: 0
    width: capArrow.width * 0.42
    height: capArrow.height * 0.42
    color: "#ff00ff"
  }

  // Arrow: head at the top edge, tail centred; one closed cyan ShapePath.
  Shape {
    anchors.fill: parent
    ShapePath {
      strokeColor: "transparent"
      strokeWidth: 0
      fillColor: "#00ffff"
      fillRule: ShapePath.WindingFill
      startX: capArrow.width * 0.5
      startY: capArrow.height * 0.08
      PathLine {
        x: capArrow.width * 0.8
        y: capArrow.height * 0.44
      }
      PathLine {
        x: capArrow.width * 0.62
        y: capArrow.height * 0.44
      }
      PathLine {
        x: capArrow.width * 0.62
        y: capArrow.height * 0.82
      }
      PathLine {
        x: capArrow.width * 0.38
        y: capArrow.height * 0.82
      }
      PathLine {
        x: capArrow.width * 0.38
        y: capArrow.height * 0.44
      }
      PathLine {
        x: capArrow.width * 0.2
        y: capArrow.height * 0.44
      }
      PathLine {
        x: capArrow.width * 0.5
        y: capArrow.height * 0.08
      }
    }
  }
}
