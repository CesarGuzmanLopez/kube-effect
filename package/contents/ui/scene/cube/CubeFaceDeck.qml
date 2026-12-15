/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants

// qmllint: solid is the hosting Cube; its members and the delegate's
// CubeFace members resolve dynamically.
// qmllint disable missing-property unqualified

// Face repeater and live face accessors of Cube. Each delegate is one
// CubeFace bound to the solid's geometry, LOD and transition state.
Node {
  id: deck

  property var solid: null

  readonly property int delegateCount: faceRepeater.count
  // Face index of the current desktop; -1 mid-sync (LOD keeps all flat).
  readonly property int computedCurrentFaceIndex: {
    const current = deck.solid !== null && deck.solid !== undefined ? deck.solid.currentDesktop : null;
    const count = faceRepeater.count;
    if (current === null || current === undefined) {
      return -1;
    }
    const number = current.x11DesktopNumber;
    for (let i = 0; i < count; ++i) {
      const node = faceRepeater.objectAt(i);
      if (node !== null && node !== undefined && node.desktop !== null && node.desktop !== undefined && node.desktop.x11DesktopNumber === number) {
        return i;
      }
    }
    return -1;
  }

  function faceRepeaterCount() {
    return faceRepeater.count;
  }

  // CubeFace node of one index (null mid-sync); the mirror and the layer
  // logic read live quads/grabs through it.
  function faceNodeAt(index) {
    return faceRepeater.objectAt(index);
  }

  // Desktop of one face index (null mid-sync or out of range): Expo focus
  // activation and pointer hover use it.
  function faceDesktop(index) {
    const face = faceRepeater.objectAt(index);
    return face !== null && face !== undefined ? face.desktop : null;
  }

  // Desktop of one wall cell index (null mid-sync/out of range) for
  // switchToSelected.
  function wallCellDesktop(index) {
    const value = Number(index);
    if (!Number.isFinite(value)) {
      return null;
    }
    const safe = Math.floor(value);
    if (safe < 0 || safe >= faceRepeater.count) {
      return null;
    }
    return deck.faceDesktop(safe);
  }

  function desktopAt(azimuth) {
    const solid = deck.solid;
    if (solid === null || solid === undefined) {
      return null;
    }
    if (solid.isSheet) {
      // sheetDesktopAt answers -1 for an invalid azimuth or a mid-sync
      // count: return null, which switchTo ignores.
      const index = Constants.sheetDesktopAt(azimuth, faceRepeater.count);
      if (index < 0) {
        return null;
      }
      const face = faceRepeater.objectAt(index);
      return face !== null && face !== undefined ? face.desktop : null;
    }
    // The globe has one slot per desktop (no 3-slot floor), so the modulo
    // must follow the same count the tick came from. Both star layouts aim
    // on the slot grid (the point panel is symmetric about its outer point).
    const count = solid.globeActive ? solid.globeCount : solid.geometryCount;
    let index = Math.round(azimuth / solid.angleTick) % count;
    if (index < 0) {
      index += count;
    }
    // The delegate may not exist mid-sync: objectAt returns null and the
    // click handler must not dereference it.
    const face = faceRepeater.objectAt(index);
    return face !== null && face !== undefined ? face.desktop : null;
  }

  // Face index of a desktop object, matched by desktop number, or -1.
  function faceIndexForDesktop(desktop) {
    if (desktop === null || desktop === undefined) {
      return -1;
    }
    const number = Number(desktop.x11DesktopNumber);
    if (!Number.isFinite(number)) {
      return -1;
    }
    const count = faceRepeater.count;
    for (let i = 0; i < count; ++i) {
      const node = faceRepeater.objectAt(i);
      if (node !== null && node !== undefined && node.desktop !== null && node.desktop !== undefined && Number(node.desktop.x11DesktopNumber) === number) {
        return i;
      }
    }
    return -1;
  }

  // Any Burn face material ready to draw? ScreenView asks this when the open
  // transition starts so a missing shader falls back before freezing.
  function burnMaterialReady() {
    if (deck.faceRepeaterCount() === 0) {
      return false;
    }
    for (let i = 0; i < deck.faceRepeaterCount(); ++i) {
      const face = deck.faceNodeAt(i);
      if (face === null || face === undefined || face.burnFailed === true || face.burnMaterialReady !== true) {
        return false;
      }
    }
    return true;
  }

  // Debug HUD layers field: live numbers of the current face's first
  // shown layer.
  function layerBoxSummary() {
    const solid = deck.solid;
    if (solid === null || solid === undefined || !solid.windowLayering) {
      return "off";
    }
    const index = solid.currentFaceIndex >= 0 ? solid.currentFaceIndex : 0;
    const face = deck.faceNodeAt(index);
    const wl = face !== null && face !== undefined ? face.windowLayers : null;
    if (wl === null || wl === undefined) {
      return "pending";
    }
    const summary = wl.layerDebugSummary();
    return summary === "" ? "idle" : summary;
  }

  Repeater3D {
    id: faceRepeater
    model: KWinComponents.VirtualDesktopModel {}
    delegate: CubeFace {
      faceSize: deck.solid.faceSize
      windowLayerThickness: deck.solid.windowLayerThicknessResolved
      layerEdgeColorOn: deck.solid.layerEdgeColorOn
      layerEdgeColor: deck.solid.layerEdgeColor
      layerEdgeDepthWrite: deck.solid.layerEdgeDepthWrite
      faceOpacity: deck.solid.faceOpacity
      grabScale: deck.solid.grabScale
      screenName: deck.solid.screenName
      screenGeometry: deck.solid.screenGeometry
      windowModel: deck.solid.windowModel
      // Arc/patch/star mesh while that layout is active; null = flat rectangle.
      cylinderMesh: deck.solid.faceMesh
      // NoCulling always: overlap is paint-order, not culling.
      cullMode: deck.solid.faceCullMode
      // Every face always renders: the inner wall shows through the gaps.
      // The arc mesh is already in face units; the scale
      // lives on the face Model inside CubeFace so quads inherit it once.
      faceScale: deck.solid.faceScale
      // Window layers: LOD decision + resolved numbers, forwarded untouched.
      diagnosticFrame: deck.solid.diagnosticFrame
      layersActive: deck.solid.layerFaceActive(index)
      layerGap: deck.solid.layerGapResolved
      layerPlateOpacity: deck.solid.layerPlateResolved
      layerOpacity: deck.solid.layerOpacity
      layerBboxProbe: deck.solid.layerBboxProbe
      // Surface placement while WindowLayerDeform is on, and its numbers.
      layerSurface: deck.solid.layerSurfaceKind
      layerDeform: deck.solid.windowLayerDeformResolved
      layerSphereRadius: deck.solid.layerSphereRadius
      layerBandHalfSpan: deck.solid.layerBandHalfSpan
      layerCylinderRadius: deck.solid.layerCylinderRadius
      layerStarPoint: deck.solid.layerStarPoint
      layerStarAngle: deck.solid.layerStarAngle
      // WindowWobble: per-face gate and the shared shader clock.
      wobbleActive: deck.solid.wobbleActive && deck.solid.layerFaceActive(index)
      wobbleTime: deck.solid.wobbleTime
      // Open/close transition state for the Burn material.
      transitionMode: deck.solid.transitionEffectiveMode
      transitionProgress: deck.solid.transitionProgress
      onBurnUnavailable: reason => deck.solid.noteTransitionUnavailable(reason)
      // Drag-and-drop target highlight (WindowDragMove).
      dropHighlight: deck.solid.dropTargetNumber >= 0 && desktop !== null && desktop !== undefined && desktop.x11DesktopNumber === deck.solid.dropTargetNumber
      // Expo keyboard/pointer focus highlight (distinct warm tint; DnD target
      // wins over it in CubeFace's material). In WallMode the selected grid
      // cell reuses the same highlight.
      expoFocus: (deck.solid.expoActive && deck.solid.expoFocusIndex === index) || (deck.solid.wallMode && !deck.solid.expoActive && deck.solid.wallSelectedIndex === index)
      // Sheet: faces at +/-sheetGap (no Z-fight), the first facing the
      // resting camera. The node turns to its aim azimuth and rides it at its
      // distance (drum/polygon: angleTick * index, 3-slot floor on 1-2
      // desktops; star: the ring apothem or the point crease). UnfoldOnOpen
      // interpolates this solid transform towards the planar wall layout.
      eulerRotation: deck.solid.faceEuler(index)
      position: deck.solid.facePosition(index)
      // Curved faces are limited to flat surfaces for now: a flat label quad
      // buries/floats on the cylinder/globe/star curvature; unfold/expo
      // flattens the mesh, so the grid gets labels again.
      showLabel: deck.solid.desktopLabels && (deck.solid.expoActive || deck.solid.wallMode || deck.solid.labelLodVisible) && (!deck.solid.curvedFacesActive || deck.solid.flatGridActive)
      labelOpacity: deck.solid.expoActive || deck.solid.wallMode ? 1 : deck.solid.labelLodAlpha
      labelPosition: deck.solid.desktopLabelPosition
      labelSizePercent: deck.solid.desktopLabelSize
      labelOpacityPercent: deck.solid.desktopLabelOpacity
      labelText: deck.solid.desktopLabel(desktop, index)
      reflectHull: deck.solid.reflectHullActive
    }
  }
}
