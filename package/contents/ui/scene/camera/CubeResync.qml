/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: sceneView/cube/controller are runtime owners passed by ScreenView;
// effect is the KWin effect context. Their members are resolved dynamically.
// qmllint disable unqualified missing-property

// Shape/transition re-sync connections: the camera keeps its state bindings
// coherent after shape or option changes.
Connections {
  id: resync

  property var cube: null
  property var controller: null
  property var sceneView: null
  // Root-object id is not visible inside Connections handlers on this Qt;
  // self is resolved in the object scope.
  property var self: resync
  target: self.cube

  function onTransitionUnavailable(reason) {
    if (self.sceneView != null) {
      self.sceneView.warnTransitionOnce(reason);
    }
  }
  function onFaceCountChanged() {
    if (self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onCylinderActiveChanged() {
    if (self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onGlobeActiveChanged() {
    if (self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onGlobeRadiusChanged() {
    if (self.cube != null && self.cube.globeActive && self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onCylinderRadiusChanged() {
    if (self.cube != null && (self.cube.cylinderActive || self.cube.globeActive) && self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onFaceSizeChanged() {
    if (self.cube != null && (self.cube.cylinderActive || self.cube.globeActive) && self.controller != null) {
      self.controller.resyncToState();
    }
  }
  function onUnfoldOnOpenChanged() {
    if (!effect.activated || self.cube == null || self.sceneView == null || self.controller == null) {
      return;
    }
    if (self.cube.unfoldOnOpen) {
      self.sceneView.startUnfold();
      self.controller.resyncToState();
    } else {
      self.sceneView.foldUnfold();
      self.controller.resyncToState();
    }
  }
}
