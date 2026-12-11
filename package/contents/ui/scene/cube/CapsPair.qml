/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants

// qmllint: solid is Cube and the loader item a cap-mesh holder at runtime;
// the declared Node/QObject base types hide those members. The Repeater3D
// delegate reads pair.* across components by design.
// qmllint disable missing-property unqualified

// Top and bottom closing surfaces of the solid, enabled separately. Raw
// kwinrc values arrive from ScreenView and are resolved here through
// core.js. Geometry is only read, never fed back, so no binding loop.
Node {
  id: pair

  // The solid this pair closes (read-only geometry source).
  required property Node solid

  property bool capTop: false
  property bool capBottom: false
  // Each cap owns its raw kwinrc keys; the core.js resolvers coerce
  // content, fit, gradient type, opacity and the local-only image source.
  property int capTopContent: Constants.CapTopContent.Color
  property int capBottomContent: Constants.CapBottomContent.Color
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
  readonly property int topContentType: Constants.capContent(capTopContent)
  readonly property int bottomContentType: Constants.capContent(capBottomContent)
  readonly property int topGradientTypeResolved: Constants.capGradientType(capTopGradientType)
  readonly property int bottomGradientTypeResolved: Constants.capGradientType(capBottomGradientType)
  readonly property int topImageFitResolved: Constants.capImageFit(capTopImageFit)
  readonly property int bottomImageFitResolved: Constants.capImageFit(capBottomImageFit)
  readonly property string topImageSource: Constants.capImageSource(capTopImage)
  readonly property string bottomImageSource: Constants.capImageSource(capBottomImage)
  readonly property real topOpacityValue: Constants.capOpacity(capTopOpacity)
  readonly property real bottomOpacityValue: Constants.capOpacity(capBottomOpacity)
  // Single warning budget PER cap: each side can point at its own image, so
  // imageUnavailable logs once on the top and once on the bottom cap.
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
  // ONE mesh for both caps, behind a Loader (ProceduralMesh lives in
  // QtQuick3D.Helpers: without the module only this Loader errors). The
  // generators answer empty arrays while any input is degenerate.
  property bool meshWarned: false
  Loader {
    id: capMeshLoader
    active: pair.capsActive
    source: "CapMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !pair.meshWarned) {
        pair.meshWarned = true;
        console.warn("kube-effect: cap mesh unavailable (QtQuick3D.Helpers missing?); the caps stay hidden");
      }
    }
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
  // Caps sit at y = +/- faceSize.height/2; the bottom is the SAME mesh
  // rotated 180 deg about Z, not X (X breaks the ring symmetry and pierces
  // the faces). Distinct Y centroids keep caps behind the front faces.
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
    }
  }
}
