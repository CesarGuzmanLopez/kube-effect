/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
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
  // Diagnostic overlay: while on, both caps paint Arrow whatever their
  // stored content says; the kwinrc values stay untouched.
  property bool debugOverlay: false
  // Each cap owns its raw kwinrc keys (from ScreenView): the existing
  // resolvers coerce content, fit, gradient type, opacity and the
  // local-only image source side by side.
  property int capTopContent: Constants.CapTopContent.Arrow
  property int capBottomContent: Constants.CapBottomContent.Arrow
  property color capTopColor: "#1b3fd8"
  property color capBottomColor: "#1b3fd8"
  property color capTopColor2: "#0a1a5e"
  property color capBottomColor2: "#0a1a5e"
  property int capTopGradientType: Constants.CapTopGradientType.LinearVertical
  property int capBottomGradientType: Constants.CapBottomGradientType.LinearVertical
  property int capTopGradientStop: 50
  property int capBottomGradientStop: 50
  property url capTopImage: ""
  property url capBottomImage: ""
  property int capTopImageFit: Constants.CapTopImageFit.Cover
  property int capBottomImageFit: Constants.CapBottomImageFit.Cover
  property int capTopOpacity: 80
  property int capBottomOpacity: 80
  // Resolved once per side: each cap reads one interpretation of its values.
  readonly property int topContentType: debugOverlay ? Constants.CapTopContent.Arrow : Constants.capContent(capTopContent)
  readonly property int bottomContentType: debugOverlay ? Constants.CapBottomContent.Arrow : Constants.capContent(capBottomContent)
  readonly property int topGradientTypeResolved: Constants.capGradientType(capTopGradientType)
  readonly property int bottomGradientTypeResolved: Constants.capGradientType(capBottomGradientType)
  readonly property int topImageFitResolved: Constants.capImageFit(capTopImageFit)
  readonly property int bottomImageFitResolved: Constants.capImageFit(capBottomImageFit)
  readonly property string topImageSource: Constants.capImageSource(capTopImage)
  readonly property string bottomImageSource: Constants.capImageSource(capBottomImage)
  readonly property real topOpacityValue: Constants.capOpacity(capTopOpacity)
  readonly property real bottomOpacityValue: Constants.capOpacity(capBottomOpacity)
  // Single warning budget PER cap: each side can point at its own image, so
  // imageUnavailable/surfaceDegraded log once on the top and once on the
  // bottom cap.
  property bool topWarned: false
  property bool bottomWarned: false
  function reportCapImageFailure(isTop, reason) {
    if (isTop ? pair.topWarned : pair.bottomWarned) {
      return;
    }
    if (isTop) {
      pair.topWarned = true;
    } else {
      pair.bottomWarned = true;
    }
    console.warn("kube-effect: " + reason + "; painting the cap colour on the " + (isTop ? "top" : "bottom") + " cap instead");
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
      readonly property bool isTop: index === 0
      visible: (isTop ? pair.capTop : pair.capBottom) && pair.capsActive && pair.capMesh !== null
      mesh: pair.capMesh
      position: Qt.vector3d(0, (isTop ? 1 : -1) * pair.solid.faceSize.height / 2, 0)
      eulerRotation.z: isTop ? 0 : 180
      content: isTop ? pair.topContentType : pair.bottomContentType
      color1: isTop ? pair.capTopColor : pair.capBottomColor
      color2: isTop ? pair.capTopColor2 : pair.capBottomColor2
      gradientType: isTop ? pair.topGradientTypeResolved : pair.bottomGradientTypeResolved
      gradientStop: isTop ? pair.capTopGradientStop : pair.capBottomGradientStop
      imageSource: isTop ? pair.topImageSource : pair.bottomImageSource
      imageFit: isTop ? pair.topImageFitResolved : pair.bottomImageFitResolved
      opacityValue: isTop ? pair.topOpacityValue : pair.bottomOpacityValue
      onImageUnavailable: reason => pair.reportCapImageFailure(isTop, reason)
      onSurfaceDegraded: reason => pair.reportCapImageFailure(isTop, reason)
    }
  }
}
