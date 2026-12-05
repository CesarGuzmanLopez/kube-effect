/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D

import "constants.js" as Constants

// qmllint: solid is Cube and the loader item a cap-mesh holder at runtime;
// the declared Node/QObject base types hide those members. The Repeater3D
// delegate reads pair.* across components by design (KWin effects never
// bound-load this file).
// qmllint disable missing-property unqualified

// Top and bottom closing surfaces of the solid, enabled separately and
// off by default. Raw kwinrc values arrive from ScreenView and are
// RESOLVED here through constants.js: only a valid content/fit/gradient
// type, a 0..1 opacity and a local image reach the caps. This block only
// READS the solid's geometry and never feeds faceDistance/viewRadius/
// sheetGap, so it cannot create a binding loop.
Node {
  id: pair

  // The solid this pair closes (read-only geometry source).
  required property Node solid

  property bool capTop: false
  property bool capBottom: false
  property int capContent: Constants.CapContent.Color
  // Diagnostic overlay: while on, both caps paint Arrow whatever capContent
  // says; the stored kwinrc values stay untouched.
  property bool debugOverlay: false
  property color capColor: "#1b3fd8"
  property color capColor2: "#0a1a5e"
  property int capGradientType: Constants.CapGradientType.LinearVertical
  property int capGradientStop: 50
  property url capImage: ""
  property int capImageFit: Constants.CapImageFit.Cover
  property int capOpacity: 80
  // Resolved once so both caps share one interpretation of the values.
  readonly property int capContentType: debugOverlay ? Constants.CapContent.Arrow : Constants.capContent(capContent)
  readonly property int capGradientTypeResolved: Constants.capGradientType(capGradientType)
  readonly property int capImageFitResolved: Constants.capImageFit(capImageFit)
  readonly property string capImageSource: Constants.capImageSource(capImage)
  readonly property real capOpacityValue: Constants.capOpacity(capOpacity)
  // Single warning budget for a broken/absent cap image: both caps funnel
  // imageUnavailable/surfaceDegraded here and only the first one logs.
  property bool capImageWarned: false
  function reportCapImageFailure(reason) {
    if (pair.capImageWarned) {
      return;
    }
    pair.capImageWarned = true;
    console.warn("kube-effect: " + reason + "; painting CapColor on the caps instead");
  }
  // Caps close a volume: the flat sheet (1-2 desktops) encloses nothing, so
  // caps are disabled BY CODE, not by an option.
  readonly property bool capsActive: (capTop || capBottom) && !pair.solid.isSheet
  // ONE mesh for both caps, behind a Loader because ProceduralMesh lives in
  // QtQuick3D.Helpers (isolation): without the module only this Loader
  // errors, capMesh stays null, both caps stay hidden and the cube is
  // untouched. The generators answer EMPTY arrays while any input
  // is degenerate, so the mesh renders nothing until the numbers settle.
  Loader {
    id: capMeshLoader
    active: pair.capsActive
    source: "CapMesh.qml"
    onLoaded: {
      // Bind, do not assign: the inputs can change while the caps are
      // open. faceWidth reads faceSize only, never viewRadius, so the
      // binding graph stays acyclic.
      item.sides = Qt.binding(() => pair.solid.geometryCount);
      item.apothem = Qt.binding(() => pair.solid.faceDistance);
      item.faceWidth = Qt.binding(() => pair.solid.faceSize.width);
      item.radius = Qt.binding(() => pair.solid.cylinderRadius);
      item.halfHeight = Qt.binding(() => pair.solid.faceSize.height / 2);
      item.useDisc = Qt.binding(() => pair.solid.cylinderActive);
    }
  }
  // Loader.Ready can still hand a transient null item (guard).
  readonly property Geometry capMesh: capMeshLoader.status === Loader.Ready && capMeshLoader.item !== null && capMeshLoader.item !== undefined ? capMeshLoader.item.mesh : null
  // Both caps sit at y = +/- faceSize.height/2 (the mesh is flat at y = 0
  // around its origin). The BOTTOM one is the SAME mesh rotated 180 deg
  // about Z — NOT X: X maps azimuth a -> 180 - a, which is not a symmetry
  // of the face-corner ring, so the mis-rotated ring pierces the faces and
  // opens gaps. Z flips the +Y normal outward-down and mirrors the content
  // (u -> 1 - u), which the asymmetric Arrow makes readable. Distinct Y
  // centroids keep the ordering rule: caps never paint over the front
  // faces.
  Repeater3D {
    model: 2
    Cap {
      required property int index
      visible: (index === 0 ? pair.capTop : pair.capBottom) && pair.capsActive && pair.capMesh !== null
      mesh: pair.capMesh
      position: Qt.vector3d(0, (index === 0 ? 1 : -1) * pair.solid.faceSize.height / 2, 0)
      eulerRotation.z: index === 0 ? 0 : 180
      content: pair.capContentType
      color1: pair.capColor
      color2: pair.capColor2
      gradientType: pair.capGradientTypeResolved
      gradientStop: pair.capGradientStop
      imageSource: pair.capImageSource
      imageFit: pair.capImageFitResolved
      opacityValue: pair.capOpacityValue
      onImageUnavailable: reason => pair.reportCapImageFailure(reason)
      onSurfaceDegraded: reason => pair.reportCapImageFailure(reason)
    }
  }
}
