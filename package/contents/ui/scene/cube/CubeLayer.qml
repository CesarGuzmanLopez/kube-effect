/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

// Live meshes, caps and window-layer inputs of the solid. Inherits
// CubeGeometry; Cube binds faceCount/wallLayoutData and adds faces, interior,
// floor and the LOD decisions that depend on the interior view ratio.
CubeGeometry {
  id: cube

  CubeMeshBank {
    id: meshBank
    isCylinder: cube.isCylinder
    isGlobe: cube.isGlobe
    starFolded: cube.starFolded
    starPointPanels: cube.starPointPanels
    wallMode: cube.wallMode
    faceSize: cube.faceSize
    cylinderRadius: cube.cylinderRadius
    globeRadius: cube.globeRadius
    globeSegU: cube.globeSegU
    globeCapShareResolved: cube.globeCapShareResolved
    starTent: cube.starTent
    starPointAngle: cube.starPointAngle
  }
  readonly property Geometry cylinderMesh: meshBank.cylinderMesh
  readonly property Geometry globeMesh: meshBank.globeMesh
  readonly property Geometry starMesh: meshBank.starMesh
  readonly property Geometry starPointMesh: meshBank.starPointMesh
  // Drum in effect = asked AND mesh exists (three-slot at 1-2 desktops).
  // Without mesh the flat sheet/polygon values and rectangles return.
  cylinderActive: isCylinder && cylinderMesh !== null
  // Sphere in effect: asked AND mesh exists.
  globeActive: isGlobe && globeMesh !== null
  readonly property bool starFoldActive: starFolded && starMesh !== null
  readonly property bool starPointActive: starPointPanels && starPointMesh !== null
  // Geometry every face draws: curved drum/globe mesh, either star mesh or
  // null for the flat rectangle (Polygon and the sheet). Only the ACTIVE mesh
  // of the current shape is picked: a stale Loader item from a previous shape
  // must never win. Unfold/Expo flatten every shape to the planar grid.
  readonly property bool curvedFacesActive: cube.cylinderActive || cube.globeActive || cube.starFoldActive || cube.starPointActive
  readonly property Geometry faceMesh: cube.flatGridActive ? null : cube.cylinderActive ? cube.cylinderMesh : cube.globeActive ? cube.globeMesh : cube.starFoldActive ? cube.starMesh : cube.starPointActive ? cube.starPointMesh : null
  // Face scale: the arc/globe/star meshes are already in px; the flat
  // #Rectangle path multiplies by faceSize/100. The grid is always flat.
  readonly property vector3d faceScale: cube.curvedFacesActive && !cube.flatGridActive ? Qt.vector3d(1, 1, 1) : Qt.vector3d(cube.faceSize.width / 100, cube.faceSize.height / 100, 1)
  // NoCulling: the inner wall shows through the face gaps. Overlap is
  // paint order (centroids + alphaMode), never culling.
  readonly property int faceCullMode: Material.NoCulling
  readonly property bool globeCapsOn: cube.capTop || cube.capBottom

  // Caps live in CapsPair.qml; the aliases keep the raw ScreenView wiring.
  // The pair only reads this node's geometry, never writes it.
  property alias capTop: capsPair.capTop
  property alias capBottom: capsPair.capBottom
  // Independent caps: raw per-side values; CapsPair resolves them per cap.
  property alias capTopContent: capsPair.capTopContent
  property alias capBottomContent: capsPair.capBottomContent
  property alias capTopColor: capsPair.capTopColor
  property alias capBottomColor: capsPair.capBottomColor
  property alias capTopColor2: capsPair.capTopColor2
  property alias capBottomColor2: capsPair.capBottomColor2
  property alias capTopGradientType: capsPair.capTopGradientType
  property alias capBottomGradientType: capsPair.capBottomGradientType
  property alias capTopGradientStop: capsPair.capTopGradientStop
  property alias capBottomGradientStop: capsPair.capBottomGradientStop
  property alias capTopImage: capsPair.capTopImage
  property alias capBottomImage: capsPair.capBottomImage
  property alias capTopImageFit: capsPair.capTopImageFit
  property alias capBottomImageFit: capsPair.capBottomImageFit
  property alias capTopOpacity: capsPair.capTopOpacity
  property alias capBottomOpacity: capsPair.capBottomOpacity
  property alias capsPairNode: capsPair
  CapsPair {
    id: capsPair
    solid: cube
    // Expo/Unfold/Fold/Burn hide the caps; ReflectHull gives them a faint env
    // sheen; Glide fades them coherently with the faces.
    hidden: cube.propsHidden
    opacityFactor: cube.transitionOpacity
    reflectHull: cube.reflectHullActive
  }

  // Window layers: raw keys (resolved in WindowLayers/FloorMirror).
  property bool windowLayering: false
  property int windowLayerGap: LayerGeometry.GAP_DEFAULT
  property int windowLayerLodFaces: LayerGeometry.LOD_FACES_DEFAULT
  property real windowLayerPlateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // WindowLayerDeform (Bool, factory ON): the window becomes the surface — a
  // subdivided patch on the sphere and the drum (radial normals) and two
  // flat halves on the star; OFF keeps every quad on the plane tangent to the
  // face centre (the classic look).
  property var windowLayerDeform: LayerGeometry.DEFORM_DEFAULT
  readonly property bool windowLayerDeformResolved: LayerGeometry.deformEnabled(cube.windowLayerDeform)
  // WindowWobble (Bool, factory off) and its clock advanced by ScreenView's
  // FrameAnimation (only while active, on-screen, not in expo). LOD switches
  // it off far away / LowQuality (lod.js wobbleActiveFor).
  property bool windowWobble: false
  property real wobbleTime: 0
  // WindowDragMove (Bool, factory off): ScreenView resolves the window (layer
  // hit or face geometry via windowModel) and target desktop; Cube only tints
  // the hovered face (in the cube and in expo).
  property bool windowDragMove: false
  property int dropTargetNumber: -1
  // Diagnostic frames: red screen (ScreenView), blue desktop and green
  // windows inside the cube scene; wired once in ScreenCube.
  property bool diagnosticFrame: false
  // Calibration seam: null at runtime; a test stub injects a contentRect
  // so the measurement state machine runs offscreen (no live window).
  property var layerBboxProbe: null
  // Effective pile opacity, animated in ScreenView like faceOpacity.
  property real layerOpacity: 1
  // Surface the quads follow while WindowLayerDeform is on: "sphere",
  // "cylinder", "star" or "flat". The star counts only once its panel mesh is
  // mounted (a failed mesh really is a flat face).
  readonly property string layerSurfaceKind: cube.globeActive ? "sphere" : cube.cylinderActive ? "cylinder" : cube.starFoldActive || cube.starPointActive ? "star" : "flat"
  // Globe lune placement: the ball radius and the band's latitude half-span
  // every quad centre reads (layerGeometry.globeLayerPlacement). 0 on every
  // other shape, where the flat pile keeps the face plane.
  readonly property real layerSphereRadius: cube.globeActive ? cube.globeRadius : 0
  readonly property real layerBandHalfSpan: cube.globeActive ? cube.globeHalfSpan : 0
  // Drum arc placement radius and the star fold: the tent (inverted-V
  // branch) or the outline point angle (one panel per star point).
  readonly property real layerCylinderRadius: cube.cylinderActive ? cube.cylinderRadius : 0
  readonly property bool layerStarPoint: cube.starPointActive
  readonly property real layerStarAngle: cube.starPointActive ? cube.starPointAngle : cube.starTent
  readonly property real layerGapResolved: LayerGeometry.gapUnits(cube.windowLayerGap)
  readonly property int layerLodResolved: LayerGeometry.lodFaces(cube.windowLayerLodFaces)
  readonly property real layerPlateResolved: LayerGeometry.plateOpacity(cube.windowLayerPlateOpacity)
}
