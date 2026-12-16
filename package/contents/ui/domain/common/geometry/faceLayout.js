/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure face pose math for Cube.qml: solid ring placement, the UnfoldOnOpen
// wall blend, the Expo grid blend and the Fold transition offset. Every
// answer is finite (bad progress/layout data falls back to the solid pose).
// Cube builds one config object per call so QML binding dependencies still
// track every property read here.

.import "../transition.js" as TransitionMath

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

function unfoldAmount(progress) {
  return clamp01(finiteOr(progress, 0));
}

function expoAmount(progress) {
  return clamp01(finiteOr(progress, 0));
}

// Base yaw of a face: sheet 0/180; every ring layout follows the tick grid.
function faceAzimuth(isSheet, angleTick, index) {
  if (isSheet === true) {
    return index * 180;
  }
  const tick = finiteOr(angleTick, 0);
  return tick * finiteOr(index, 0);
}

function layoutPosition(layout, index) {
  if (layout === null || layout === undefined || layout.positions === null || layout.positions === undefined || index < 0 || index >= layout.positions.length) {
    return null;
  }
  const position = layout.positions[index];
  return position !== null && position !== undefined ? position : null;
}

function layoutRotation(layout, index) {
  if (layout === null || layout === undefined || layout.rotations === null || layout.rotations === undefined || index < 0 || index >= layout.rotations.length) {
    return null;
  }
  const rotation = layout.rotations[index];
  return rotation !== null && rotation !== undefined ? rotation : null;
}

// WallMode: the face base comes from the shared flat grid layout (all faces
// flat, Euler 0) instead of the solid. UnfoldOnOpen and Expo use the same
// grid layout; the wall layout wins over UnfoldOnOpen, and the expo blend on
// top is a no-op because its target cells are identical.
function wallActive(config) {
  return config !== null && config !== undefined && config.wallMode === true;
}

function wallLayoutPosition(config, index) {
  const target = layoutPosition(config.wallLayout, index);
  if (target === null) {
    return null;
  }
  return {
    x: finiteOr(target.x, 0),
    y: finiteOr(target.y, 0),
    z: 0
  };
}

// WallMode faces are always frontal (all Euler components 0); the grid
// layout carries no rotations.
function wallLayoutEuler(config, index) {
  return {
    x: 0,
    y: 0,
    z: 0
  };
}

// Solid placement of one face before unfolding: sheet faces at +/-sheetGap,
// every ring face on its azimuth at the layout radius.
function solidFacePosition(config, index) {
  if (config === null || config === undefined) {
    return {
      x: 0,
      y: 0,
      z: 0
    };
  }
  if (config.isSheet === true) {
    const gap = finiteOr(config.sheetGap, 0);
    return {
      x: 0,
      y: 0,
      z: index === 0 ? gap : -gap
    };
  }
  const radius = config.isStar === true ? finiteOr(config.starPanelRadius, 0) : finiteOr(config.faceDistance, 0);
  const yaw = faceAzimuth(config.isSheet === true, config.angleTick, index);
  const radians = yaw * Math.PI / 180;
  return {
    x: Math.sin(radians) * radius,
    y: 0,
    z: Math.cos(radians) * radius
  };
}

// Unfolded wall placement: solid placement at progress 0, shared grid layout
// at 1, linear interpolation in between. In WallMode the base is the wall
// grid and UnfoldOnOpen does not apply.
function unfoldedFacePosition(config, index) {
  const wallPose = wallActive(config) ? wallLayoutPosition(config, index) : null;
  const base = wallPose !== null ? wallPose : solidFacePosition(config, index);
  const amount = wallActive(config) ? 0 : unfoldAmount(config !== null && config !== undefined ? config.unfoldProgress : 0);
  if (amount <= 0 || config === null || config === undefined) {
    return base;
  }
  const target = layoutPosition(config.unfoldLayout, index);
  if (target === null) {
    return base;
  }
  const tx = finiteOr(target.x, 0);
  const ty = finiteOr(target.y, 0);
  const tz = finiteOr(target.z, 0);
  return {
    x: base.x + (tx - base.x) * amount,
    y: base.y + (ty - base.y) * amount,
    z: base.z + (tz - base.z) * amount
  };
}

// Unfolded wall Euler: shortest yaw path to the wall (all wall rotations are
// zero, so every face ends facing the front camera). WallMode faces are flat
// (Euler 0 from the wall layout).
function unfoldedFaceEuler(config, index) {
  if (wallActive(config)) {
    return wallLayoutEuler(config, index);
  }
  const baseYaw = faceAzimuth(config !== null && config !== undefined ? config.isSheet : false, config !== null && config !== undefined ? config.angleTick : 0, index);
  const amount = unfoldAmount(config !== null && config !== undefined ? config.unfoldProgress : 0);
  if (amount <= 0 || config === null || config === undefined) {
    return {
      x: 0,
      y: baseYaw,
      z: 0
    };
  }
  const target = layoutRotation(config.unfoldLayout, index);
  if (target === null) {
    return {
      x: 0,
      y: baseYaw,
      z: 0
    };
  }
  const tx = finiteOr(target.x, 0);
  const ty = finiteOr(target.y, 0);
  const tz = finiteOr(target.z, 0);
  if (amount >= 1) {
    return {
      x: tx,
      y: ty,
      z: tz
    };
  }
  const deltaYaw = ((ty - baseYaw + 540) % 360) - 180;
  return {
    x: tx * amount,
    y: baseYaw + deltaYaw * amount,
    z: tz * amount
  };
}

// Base face position: unfolded pose blended into the shared expo grid while
// expoProgress runs, so entering and leaving expo are smooth. Because Expo,
// UnfoldOnOpen and WallMode share one layout, the blend keeps the same cells
// when the base is already that grid.
function baseFacePosition(config, index) {
  const pose = unfoldedFacePosition(config, index);
  const amount = expoAmount(config !== null && config !== undefined ? config.expoProgress : 0);
  if (amount <= 0 || config === null || config === undefined) {
    return pose;
  }
  const target = layoutPosition(config.expoLayout, index);
  if (target === null) {
    return pose;
  }
  const tx = finiteOr(target.x, 0);
  const ty = finiteOr(target.y, 0);
  const tz = finiteOr(target.z, 0);
  return {
    x: pose.x + (tx - pose.x) * amount,
    y: pose.y + (ty - pose.y) * amount,
    z: pose.z + (tz - pose.z) * amount
  };
}

// Base face Euler: blend toward the frontal expo rotation.
function baseFaceEuler(config, index) {
  const pose = unfoldedFaceEuler(config, index);
  const amount = expoAmount(config !== null && config !== undefined ? config.expoProgress : 0);
  if (amount <= 0 || config === null || config === undefined) {
    return pose;
  }
  const target = layoutRotation(config.expoLayout, index);
  if (target === null) {
    return pose;
  }
  const tx = finiteOr(target.x, 0);
  const ty = finiteOr(target.y, 0);
  const tz = finiteOr(target.z, 0);
  const deltaYaw = ((ty - pose.y + 540) % 360) - 180;
  return {
    x: pose.x + (tx - pose.x) * amount,
    y: pose.y + deltaYaw * amount,
    z: pose.z + (tz - pose.z) * amount
  };
}

// Fold transition extra pose: pitch around the face's own X axis and an
// outward pull along its local +Z. At progress 1 it is exactly the identity,
// and it never changes yaw.
function foldPose(config, index) {
  if (config === null || config === undefined || config.foldActive !== true) {
    return null;
  }
  const count = finiteOr(config.faceCount, 0);
  const height = finiteOr(config.faceHeight, 0);
  return TransitionMath.foldFacePose(index, count, config.transitionProgress, height);
}

// Delegated face position: base pose plus the Fold transition offset rotated
// by the base yaw (local +Z points radially outward / apart).
function facePosition(config, index) {
  const pose = baseFacePosition(config, index);
  const fold = foldPose(config, index);
  if (fold === null || fold.offsetZ === 0) {
    return pose;
  }
  const yawRad = baseFaceEuler(config, index).y * Math.PI / 180;
  return {
    x: pose.x + Math.sin(yawRad) * fold.offsetZ,
    y: pose.y,
    z: pose.z + Math.cos(yawRad) * fold.offsetZ
  };
}

// Delegated face Euler: base pose plus the Fold pitch on local X.
function faceEuler(config, index) {
  const pose = baseFaceEuler(config, index);
  const fold = foldPose(config, index);
  if (fold === null || fold.pitchDeg === 0) {
    return pose;
  }
  return {
    x: pose.x + fold.pitchDeg,
    y: pose.y,
    z: pose.z
  };
}

// Desktop name for the label, falling back to the 1-based index when the
// model role has no usable name (stub or mid-sync).
function desktopLabel(desktop, index) {
  if (desktop !== null && desktop !== undefined) {
    const name = desktop.name;
    if (typeof name === "string" && name.trim().length > 0) {
      return name;
    }
  }
  return String(index + 1);
}
