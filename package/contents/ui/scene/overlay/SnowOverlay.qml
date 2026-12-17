/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Fullscreen 2D snow layer drawn over the cube and the background. The
// physics come from the Christmas snowfall pool
// (domain/christmas/snowfall.js), one deterministic simulation. The caller
// ticks it from a FrameAnimation and gates visibility on SnowOverlay,
// drawOnThisScreen and effect.visible.
import QtQuick

import "../../domain/christmas/snowfall.js" as Snow
import "../../domain/common/rng.js" as Rng
import "../../domain/common/lod.js" as Lod

Item {
  id: overlay

  property bool active: false
  // SnowOverlayAmount from ScreenCube (16..400, factory 120).
  property int requestedCount: 120
  property bool lowQuality: false
  // Cube spin disturbance 0..1: speeds up the flurry while turning.
  property real disturbance: 0
  // Fixed seed: the overlay is deterministic across activations and screens.
  property int seed: 20261214

  readonly property real inradius: Math.max(1, overlay.width / 2)
  readonly property real topY: Math.max(1, overlay.height)

  property var flakeState: []
  property var draw: null
  property int builtCount: -1
  property bool builtActive: false
  property real builtW: 0
  property real builtH: 0

  onActiveChanged: overlay.syncSnow()
  onWidthChanged: overlay.syncSnow()
  onHeightChanged: overlay.syncSnow()
  onRequestedCountChanged: overlay.syncSnow()
  onLowQualityChanged: overlay.syncSnow()
  Component.onCompleted: overlay.syncSnow()

  // Pure LOD count (lod.js snowCountFor): screen area and LowQuality scale
  // the requested amount; 0 while inactive. Read from the source properties
  // so a handler never depends on a binding having run first.
  function snowCount() {
    return overlay.active ? Lod.snowCountFor(overlay.requestedCount, overlay.width, overlay.height, overlay.lowQuality) : 0;
  }

  function syncSnow() {
    const count = overlay.snowCount();
    if (!overlay.active || count <= 0) {
      overlay.flakeState = [];
      overlay.draw = null;
      overlay.builtCount = 0;
      overlay.builtActive = overlay.active;
      overlay.builtW = overlay.width;
      overlay.builtH = overlay.height;
      canvas.requestPaint();
      return;
    }
    if (overlay.builtActive && overlay.builtCount === count && Math.abs(overlay.builtW - overlay.width) < 1 && Math.abs(overlay.builtH - overlay.height) < 1) {
      return;
    }
    overlay.draw = Rng.makeLcg(overlay.seed ^ 0x5bd1e995);
    overlay.flakeState = Snow.makeState(overlay.seed, count, overlay.inradius, overlay.topY, 0);
    overlay.builtActive = true;
    overlay.builtCount = count;
    overlay.builtW = overlay.width;
    overlay.builtH = overlay.height;
    canvas.requestPaint();
  }

  // One tick from ScreenView's FrameAnimation (dt seconds).
  function tick(dt) {
    if (!overlay.active || overlay.flakeState.length === 0) {
      return;
    }
    Snow.step(overlay.flakeState, dt, overlay.disturbance, overlay.inradius, overlay.topY, 0, overlay.draw);
    canvas.requestPaint();
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    visible: overlay.active && overlay.flakeState.length > 0

    onPaint: {
      const ctx = canvas.getContext("2d");
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      if (!overlay.active || overlay.flakeState.length === 0) {
        return;
      }
      const w = canvas.width;
      const h = canvas.height;
      const spriteReady = spriteSource.status === Image.Ready;
      for (let i = 0; i < overlay.flakeState.length; ++i) {
        const f = overlay.flakeState[i];
        // Physics y runs 0..height falling toward 0; screen y grows downward.
        const x = w * 0.5 + Snow.swayX(f);
        const y = h - f.y + Math.cos(f.phase * 0.7) * f.amp * 0.25;
        const size = Math.max(2, f.size);
        if (x < -size || x > w + size || y < -size || y > h + size) {
          continue;
        }
        ctx.globalAlpha = f.rest ? 0.55 : 0.9;
        if (spriteReady) {
          ctx.drawImage(spriteSource, x - size / 2, y - size / 2, size, size);
        } else {
          ctx.fillStyle = "#ffffff";
          ctx.beginPath();
          ctx.arc(x, y, Math.max(1, size * 0.25), 0, Math.PI * 2);
          ctx.fill();
        }
      }
      ctx.globalAlpha = 1;
    }
  }

  // Existing snow-flake sprite, same asset as the interior globes.
  Image {
    id: spriteSource
    visible: false
    source: overlay.active ? Qt.resolvedUrl("../../../" + Snow.SPRITE) : ""
    asynchronous: false
    onStatusChanged: {
      if (status === Image.Ready) {
        canvas.requestPaint();
      }
    }
  }
}
