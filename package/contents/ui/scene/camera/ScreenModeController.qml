/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/transition.js" as TransitionMath

// qmllint: runtime owners passed by ScreenView; effect is the KWin effect
// context. Their members are resolved dynamically.
// qmllint disable unqualified missing-property

// Open/close transition, Unfold, Expo and Scale state/animations extracted
// from ScreenView. Owns the mode flags/progress values (ScreenView exposes
// them as aliases) and mutates the passed controllers; no config read lives
// here.
Item {
  id: mode
  width: 0
  height: 0

  property var screenCube: null
  property var cameraController: null
  property var expoController: null
  property var pointer: null
  property var scaleView: null
  property var sharedState: null
  property real viewportWidth: 0
  property real viewportHeight: 0

  property bool transitionFallback: false
  property bool transitionWarned: false
  property real transitionProgress: 1
  property real unfoldProgress: 0
  property bool expoActive: false
  property real expoProgress: 0
  property bool scaleActive: false

  readonly property int transitionMode: mode.screenCube !== null && mode.screenCube !== undefined ? mode.screenCube.transitionMode : Constants.Transition.None
  readonly property int effectiveTransitionMode: mode.transitionMode === Constants.Transition.Burn && ((mode.screenCube !== null && mode.screenCube !== undefined && mode.screenCube.transitionFailed) || mode.transitionFallback) ? Constants.Transition.Glide : mode.transitionMode
  readonly property bool glideActive: mode.effectiveTransitionMode === Constants.Transition.Glide && mode.transitionProgress < 0.999
  readonly property bool slideActive: mode.effectiveTransitionMode === Constants.Transition.Slide && mode.transitionProgress < 0.999
  readonly property bool zoomActive: mode.effectiveTransitionMode === Constants.Transition.Zoom && mode.transitionProgress < 0.999
  readonly property var glidePose: TransitionMath.glidePose(mode.transitionProgress, mode.viewportWidth, mode.viewportHeight)
  readonly property var slidePose: TransitionMath.slidePose(mode.transitionProgress, mode.viewportWidth, mode.viewportHeight)
  readonly property var zoomPose: TransitionMath.zoomPose(mode.transitionProgress)
  // Whole-solid node transform shared by Glide/Slide/Zoom; identity otherwise.
  readonly property real transitionOffsetX: mode.glideActive ? mode.glidePose.x : mode.slideActive ? mode.slidePose.x : 0
  readonly property real transitionOffsetY: mode.glideActive ? mode.glidePose.y : mode.slideActive ? mode.slidePose.y : 0
  readonly property real transitionScale: mode.glideActive ? mode.glidePose.scale : mode.slideActive ? mode.slidePose.scale : mode.zoomActive ? mode.zoomPose.scale : 1
  readonly property real transitionOpacity: mode.glideActive ? mode.glidePose.opacity : mode.slideActive ? mode.slidePose.opacity : mode.zoomActive ? mode.zoomPose.opacity : 1

  NumberAnimation {
    id: transitionOpenAnimation
    target: mode
    property: "transitionProgress"
    to: 1
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }
  NumberAnimation {
    id: transitionCloseAnimation
    target: mode
    property: "transitionProgress"
    to: 0
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }
  NumberAnimation {
    id: unfoldOpenAnimation
    target: mode
    property: "unfoldProgress"
    to: 1
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }
  NumberAnimation {
    id: unfoldCloseAnimation
    target: mode
    property: "unfoldProgress"
    to: 0
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }
  NumberAnimation {
    id: expoOpenAnimation
    target: mode
    property: "expoProgress"
    to: 1
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }
  NumberAnimation {
    id: expoCloseAnimation
    target: mode
    property: "expoProgress"
    to: 0
    duration: effect.animationDuration
    easing.type: Easing.OutCubic
  }

  onTransitionModeChanged: {
    mode.transitionFallback = false;
    if (!effect.activated && mode.transitionMode === Constants.Transition.None) {
      mode.transitionProgress = 1;
    }
  }

  function warnTransitionOnce(reason) {
    if (mode.transitionWarned) {
      return;
    }
    mode.transitionWarned = true;
    console.warn("kube-effect: " + reason + "; open/close transition falls back to Glide");
  }
  function startTransitionOpen() {
    if (mode.screenCube === null || mode.screenCube === undefined) {
      return;
    }
    const transitionMode = mode.screenCube.transitionMode;
    if (transitionMode === Constants.Transition.None) {
      transitionOpenAnimation.stop();
      transitionCloseAnimation.stop();
      mode.transitionProgress = 1;
      return;
    }
    transitionCloseAnimation.stop();
    transitionOpenAnimation.stop();
    // Progress 0 is the signal that starts the Burn material creation (only
    // then does CubeFace instantiate it); check it once it exists.
    mode.transitionProgress = 0;
    if (transitionMode === Constants.Transition.Burn && !mode.screenCube.burnMaterialReady()) {
      mode.transitionFallback = true;
      mode.warnTransitionOnce("burn material unavailable");
    }
    transitionOpenAnimation.restart();
  }
  function startTransitionClose() {
    if (mode.screenCube === null || mode.screenCube === undefined) {
      return;
    }
    if (mode.screenCube.transitionMode === Constants.Transition.None) {
      transitionOpenAnimation.stop();
      transitionCloseAnimation.stop();
      mode.transitionProgress = 1;
      return;
    }
    transitionOpenAnimation.stop();
    transitionCloseAnimation.stop();
    mode.transitionProgress = 1;
    transitionCloseAnimation.restart();
  }

  // UnfoldOnOpen: faces go from the solid to a flat frontal wall while the
  // camera opens to the frontal framing; closing folds back to solid.
  function startUnfold() {
    if (mode.screenCube === null || mode.screenCube === undefined || !mode.screenCube.unfoldOnOpen || mode.screenCube.wallMode) {
      return;
    }
    unfoldCloseAnimation.stop();
    if (mode.unfoldProgress < 0.999) {
      unfoldOpenAnimation.restart();
    }
  }
  function foldUnfold() {
    unfoldOpenAnimation.stop();
    if (mode.unfoldProgress > 0.001) {
      unfoldCloseAnimation.restart();
    } else {
      mode.unfoldProgress = 0;
    }
  }

  function applyExpoLocal(active) {
    if (active && !effect.activated) {
      return;
    }
    const wasActive = mode.expoActive;
    mode.expoActive = active;
    if (active && !wasActive) {
      // Entering the grid: drop held camera keys and focus the current face.
      if (mode.cameraController !== null && mode.cameraController !== undefined) {
        mode.cameraController.releaseKeys();
      }
      if (mode.expoController !== null && mode.expoController !== undefined) {
        mode.expoController.enter();
      }
      if (mode.pointer !== null && mode.pointer !== undefined) {
        mode.pointer.resetHover();
      }
    } else if (!active && wasActive) {
      if (mode.expoController !== null && mode.expoController !== undefined) {
        mode.expoController.reset();
      }
    }
    if (active) {
      expoCloseAnimation.stop();
      if (mode.expoProgress < 0.999) {
        expoOpenAnimation.restart();
      }
    } else {
      expoOpenAnimation.stop();
      if (mode.expoProgress > 0.001) {
        expoCloseAnimation.restart();
      } else {
        mode.expoProgress = 0;
      }
    }
  }
  function setExpo(active) {
    if (!effect.activated) {
      return;
    }
    mode.applyExpoLocal(active);
    if (effect.multiScreen && mode.sharedState !== null && mode.sharedState !== undefined && mode.sharedState.expoActive !== active) {
      mode.sharedState.expoActive = active;
    }
  }
  function applySharedExpo(active) {
    if (mode.expoActive !== active) {
      mode.applyExpoLocal(active);
    }
  }
  function toggleExpo() {
    mode.setExpo(!mode.expoActive);
  }
  function resetExpo() {
    expoOpenAnimation.stop();
    expoCloseAnimation.stop();
    mode.expoActive = false;
    mode.expoProgress = 0;
    if (mode.expoController !== null && mode.expoController !== undefined) {
      mode.expoController.reset();
    }
    if (effect.multiScreen && mode.sharedState !== null && mode.sharedState !== undefined && mode.sharedState.expoActive) {
      mode.sharedState.expoActive = false;
    }
  }

  // --- Scale window overview ----------------------------------------------
  function applyScaleLocal(active) {
    if (active && !effect.activated) {
      return;
    }
    if (mode.scaleActive === active) {
      return;
    }
    if (active) {
      if (mode.cameraController !== null && mode.cameraController !== undefined) {
        mode.cameraController.releaseKeys();
        mode.cameraController.cancelInertia();
      }
      if (mode.pointer !== null && mode.pointer !== undefined) {
        mode.pointer.clearDrag();
        mode.pointer.resetHover();
      }
      if (effect.multiScreen && mode.sharedState !== null && mode.sharedState !== undefined && mode.scaleView !== null && mode.scaleView !== undefined) {
        mode.scaleView.selectedIndex = mode.sharedState.scaleSelectedIndex;
      }
    }
    mode.scaleActive = active;
  }
  function setScale(active) {
    if (active && !effect.activated) {
      return;
    }
    mode.applyScaleLocal(active);
    if (effect.multiScreen && mode.sharedState !== null && mode.sharedState !== undefined && mode.sharedState.scaleActive !== active) {
      mode.sharedState.scaleActive = active;
    }
  }
  function applySharedScale(active) {
    if (mode.scaleActive !== active) {
      mode.applyScaleLocal(active);
    }
  }
  function toggleScale() {
    mode.setScale(!mode.scaleActive);
  }
}
