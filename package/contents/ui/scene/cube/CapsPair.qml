/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/capPlan.js" as CapPlan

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

  // Expo/Unfold/Fold/Burn hide the caps (the flat grid shows faces only).
  property bool hidden: false
  // Glide transition opacity for the whole solid (1 at rest, 0..1 fading).
  property real opacityFactor: 1
  // ReflectHull: faint environment sheen passed to each Cap; off unchanged.
  property bool reflectHull: false
  property bool capTop: false
  property bool capBottom: false
  // Each cap owns its raw kwinrc keys; the core.js resolvers coerce
  // content, fit, gradient type, opacity and the local-only image source.
  property int capTopContent: Constants.DEFAULT_CAP_TOP_CONTENT
  property int capBottomContent: Constants.DEFAULT_CAP_BOTTOM_CONTENT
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
  property int capTopOpacity: 60
  property int capBottomOpacity: 60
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
  // Caps have no appearance or switch behaviour of their own: each side draws
  // only while ITS switch is on, with the Caps-tab material of that side
  // deformed onto the solid's capping surface (flat lid, gear, disc or the
  // sphere's polar cap). They close a volume: the flat sheet and the 1-2
  // desktop star enclose nothing, so caps are disabled BY CODE there
  // (Cube.volumeClosed). On the globe a side that is off leaves its reserved
  // polar area as a HOLE (the band does not extend, no cap is drawn).
  readonly property bool capsPossible: pair.solid.volumeClosed === true
  // Which mesh closes each side and where it sits (capPlan.js is the single
  // source): the sphere wins while its lune mesh exists, else the gear, the
  // 2N outline, the disc or the N-gon lid of the flat solid.
  readonly property var plan: CapPlan.capPlan({
    globeActive: pair.solid.globeActive === true,
    cylinderActive: pair.solid.cylinderActive === true,
    starFolded: pair.solid.starFolded === true,
    starPoint: pair.solid.starPointPanels === true,
    wallRadius: pair.solid.wallRadius,
    starWallRadius: pair.solid.starWallRadius,
    cylinderRadius: pair.solid.cylinderRadius,
    globeRadius: pair.solid.globeRadius,
    globeHalfSpan: pair.solid.globeHalfSpan,
    faceWidth: pair.solid.faceSize.width,
    halfHeight: pair.solid.wallHalfHeight,
    sides: pair.solid.geometryCount,
    starPoints: pair.solid.starSlots,
    starOuter: pair.solid.starPointOuterRadius,
    starInner: pair.solid.starPointInnerRadius,
    starFoldOuter: pair.solid.starFoldOuterRadius,
    starCrease: pair.solid.starCreaseRadius,
    starFoldCorner: pair.solid.starPanelCornerRadius,
    starFoldCornerAngle: pair.solid.starPanelCornerAngle
  })
  // Mesh allocation only (the mesh is shared by both sides); the DRAWING gate
  // is per side, never this OR.
  readonly property bool capsRequested: pair.capsPossible && (capTop || capBottom)
  // Spherical caps only while the lune mesh exists: a missing Helpers module
  // falls back to the flat lid over the flat faces.
  readonly property bool globeCaps: pair.capsRequested && pair.plan.sphere
  // ONE mesh for both caps, behind a Loader (ProceduralMesh lives in
  // QtQuick3D.Helpers: without the module only this Loader errors). The
  // generators answer empty arrays while any input is degenerate.
  property bool meshWarned: false
  Loader {
    id: capMeshLoader
    active: pair.capsRequested && !pair.globeCaps
    source: "CapMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !pair.meshWarned) {
        pair.meshWarned = true;
        console.warn("kube-effect: cap mesh unavailable (QtQuick3D.Helpers missing?); the caps stay hidden");
      }
    }
    onLoaded: {
      // Bind, do not assign: the inputs can change while the caps are open.
      // Every number comes from the plan (capPlan.js), so a wrong shape ->
      // mesh mapping fails the pure tests instead of hiding here.
      item.sides = Qt.binding(() => pair.plan.sides);
      item.apothem = Qt.binding(() => pair.plan.apothem);
      item.faceWidth = Qt.binding(() => pair.plan.faceWidth);
      item.useGear = Qt.binding(() => pair.plan.useGear);
      item.gearOuter = Qt.binding(() => pair.plan.gearOuter);
      item.gearInner = Qt.binding(() => pair.plan.gearInner);
      item.gearCorner = Qt.binding(() => pair.plan.gearCorner);
      item.gearCornerAngle = Qt.binding(() => pair.plan.gearCornerAngle);
      item.useStar = Qt.binding(() => pair.plan.useStar);
      item.starOuter = Qt.binding(() => pair.plan.starOuter);
      item.starInner = Qt.binding(() => pair.plan.starInner);
      item.starPoints = Qt.binding(() => pair.plan.starPoints);
      item.radius = Qt.binding(() => pair.plan.radius);
      item.segments = Qt.binding(() => Constants.CYLINDER_SEGMENTS);
      item.halfHeight = Qt.binding(() => pair.plan.halfHeight);
      item.useDisc = Qt.binding(() => pair.plan.useDisc);
      // Drum lid: rim on the wall's arc columns (watertight face/cap seam).
      item.discFollowsWall = Qt.binding(() => pair.plan.useDisc);
    }
  }
  // Loader.Ready can still hand a transient null item (guard).
  readonly property Geometry capMesh: capMeshLoader.status === Loader.Ready && capMeshLoader.item !== null && capMeshLoader.item !== undefined ? capMeshLoader.item.mesh : null
  // Spherical cap ring: from the desktop band's edge to the pole.
  property bool globeCapsWarned: false
  Loader {
    id: globeCapLoader
    active: pair.globeCaps
    source: "GlobeCapMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !pair.globeCapsWarned) {
        pair.globeCapsWarned = true;
        console.warn("kube-effect: globe cap mesh unavailable (QtQuick3D.Helpers missing?); the poles stay open");
      }
    }
    onLoaded: {
      item.radius = Qt.binding(() => pair.plan.radius);
      item.halfSpan = Qt.binding(() => pair.plan.halfSpan);
      item.faceWidth = Qt.binding(() => pair.plan.faceWidth);
      item.count = Qt.binding(() => pair.solid.globeCount);
      item.columns = Qt.binding(() => pair.solid.globeSegU);
      // Ring rows follow the cap's curvature (capPlan.js), never a fixed count.
      item.segmentsV = Qt.binding(() => pair.plan.rows);
      item.capsOn = Qt.binding(() => pair.solid.globeCapsOn);
    }
  }
  readonly property Geometry globeCapMesh: globeCapLoader.status === Loader.Ready && globeCapLoader.item !== null && globeCapLoader.item !== undefined ? globeCapLoader.item.mesh : null
  readonly property Geometry activeCapMesh: pair.globeCaps ? pair.globeCapMesh : pair.capMesh
  // Per-side gate: CapTop paints only the north cap and CapBottom only the
  // south one, on every shape (on the globe an off side stays a hole).
  readonly property bool capTopVisible: !pair.hidden && pair.opacityFactor > 0.001 && Constants.capSideVisible(capTop, pair.capsPossible, pair.activeCapMesh !== null)
  readonly property bool capBottomVisible: !pair.hidden && pair.opacityFactor > 0.001 && Constants.capSideVisible(capBottom, pair.capsPossible, pair.activeCapMesh !== null)
  // Caps sit at y = +/- wallHalfHeight; the bottom is the SAME mesh
  // rotated 180 deg about Z, not X (X breaks the ring symmetry and pierces
  // the faces). Distinct Y centroids keep caps behind the front faces.
  Repeater3D {
    model: 2
    Cap {
      required property int index
      readonly property bool isTop: index === 0
      // Independent sides on every shape: this cap draws only while its own
      // switch is on (CapTop north, CapBottom south).
      visible: (isTop ? pair.capTopVisible : pair.capBottomVisible)
      mesh: pair.activeCapMesh
      // Spherical caps already sit on the sphere (origin), flat caps on the
      // +/-H/2 cap planes (both from the plan).
      position: Qt.vector3d(0, (isTop ? 1 : -1) * pair.plan.y, 0)
      eulerRotation.z: isTop ? 0 : 180
      content: isTop ? pair.topContentType : pair.bottomContentType
      color1: isTop ? pair.capTopColor : pair.capBottomColor
      color2: isTop ? pair.capTopColor2 : pair.capBottomColor2
      gradientType: isTop ? pair.topGradientTypeResolved : pair.bottomGradientTypeResolved
      gradientStop: isTop ? pair.capTopGradientStop : pair.capBottomGradientStop
      imageSource: isTop ? pair.topImageSource : pair.bottomImageSource
      imageFit: isTop ? pair.topImageFitResolved : pair.bottomImageFitResolved
      opacityValue: (isTop ? pair.topOpacityValue : pair.bottomOpacityValue) * pair.opacityFactor
      // Background content: the hull's own source/colours. Spherical caps
      // receive the polar slice of the equirect panorama under the cap's
      // equirect UVs; the flat caps scale the picture onto the cap surface.
      spherical: pair.globeCaps
      north: isTop
      capHalf: pair.globeCaps ? pair.solid.globeCapHalf : 0
      backgroundMode: pair.solid.backgroundMode
      backgroundImageSource: pair.solid.backgroundImageSource
      backgroundEquirect: pair.solid.backgroundEquirect
      backgroundFit: pair.solid.backgroundImageFit
      backgroundColor1: pair.solid.backgroundColor
      backgroundColor2: pair.solid.backgroundColor2
      backgroundGradientType: pair.solid.backgroundGradientType
      backgroundGradientStop: pair.solid.backgroundGradientStop
      reflectHull: pair.reflectHull
      onImageUnavailable: reason => pair.reportCapImageFailure(isTop, reason)
    }
  }
}
