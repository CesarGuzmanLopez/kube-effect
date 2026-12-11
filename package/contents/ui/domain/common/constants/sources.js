/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "./caps.js" as CapsMod
.import "./helpers.js" as Helpers

const capImageSource = CapsMod.capImageSource;
const localSource = Helpers.localSource;

// Background image: local resources only (file:/image: schemes, bare
// absolute paths kept): the compositor must not fetch anything on
// activation. Empty in Image mode means DEFAULT_PANORAMA_PATH.
function backgroundImageSource(value) {
  return capImageSource(value);
}

// Video: same rules but file: only ("image:" has no video provider).
function videoSource(value) {
  return localSource(value, ["file"]);
}

// Interior model file: file: only (glb/gltf/obj on disk; "image:" is a KDE
// theme provider, never a 3D asset).
function modelSource(value) {
  return localSource(value, ["file"]);
}

// Interior 2D image: same filter as the background and the cap image.
function interiorImageSource(value) {
  // Decode percent-encoding BEFORE the scheme/traversal validation in
  // localSource, so an encoded ".." segment cannot sneak past it.
  let candidate = value;
  if (typeof value === "string" && value.indexOf("%") >= 0) {
    try {
      candidate = decodeURIComponent(value);
    } catch (error) {
      candidate = value;
    }
  }
  return localSource(candidate, ["file", "image"]);
}
