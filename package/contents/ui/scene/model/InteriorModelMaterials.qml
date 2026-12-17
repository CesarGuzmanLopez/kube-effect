/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Material factors, group tint and mirror fade behind InteriorModel.qml.
// RuntimeLoader leaves baseColor white with a blank texture when the glb
// carries no image; this helper re-applies the authored factors and owns the
// bounded fade retry.

import QtQuick
import QtQuick3D

import "../../domain/interior/gltfAnimation.js" as Gltf

// qmllint: rootNode is a runtime model tree and its materials resolve
// dynamically.
// qmllint disable missing-property

Item {
  id: mats

  visible: false
  width: 0
  height: 0

  property var rootNode: null
  property var parsed: null
  property color tintColor: "#ffffff"
  // Mirror fade: a mirror copy multiplies every material's authored opacity
  // by mirrorStrength; the original's materials stay untouched.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // Authored baseColor per material (first touch), so tint re-applies never
  // compound and the glb factor stays the source of truth.
  property var colorEntries: []
  // Authored opacity recorded per faded material: the fade multiplies this
  // value (never compounds). Pairs {mat, opacity}: materials are QObjects,
  // so no string-keyed map.
  property var fadedMaterials: []

  function clearEntries() {
    mats.colorEntries = [];
  }

  function stopFade() {
    fadeTimer.stop();
  }

  // RuntimeLoader leaves baseColor white with a blank texture when the glb
  // carries no image: re-apply the authored baseColorFactor (linear -> sRGB)
  // + roughness/metalness, only on texture-less materials.
  function applyMaterialFactors() {
    if (mats.parsed === null) {
      return;
    }
    mats.factorMaterials(mats.rootNode, mats.parsed);
  }

  function factorMaterials(object, parsed) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat === null || mat === undefined || mat.baseColor === undefined) {
          continue;
        }
        const map = mat.baseColorMap;
        const blank = map === null || map === undefined || String(map.source) === "";
        if (!blank) {
          continue;
        }
        const f = Gltf.materialFactorFor(parsed, mat.objectName);
        if (f === null) {
          continue;
        }
        const c = [Gltf.linearToSrgb(f.color[0]), Gltf.linearToSrgb(f.color[1]), Gltf.linearToSrgb(f.color[2])];
        mats.setColorEntry(mat, c);
        mat.baseColor = Qt.rgba(c[0], c[1], c[2], f.color[3]);
        if (mat.roughness !== undefined) {
          mat.roughness = f.roughness;
        }
        if (mat.metalness !== undefined) {
          mat.metalness = f.metalness;
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        mats.factorMaterials(object.children[i], parsed);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        mats.factorMaterials(object.resources[j], parsed);
      }
    }
  }

  // Authored colour record (first touch wins; factors overwrite it because
  // they are the authored colour).
  function setColorEntry(mat, c) {
    for (const e of mats.colorEntries) {
      if (e.mat === mat) {
        e.color = c;
        return;
      }
    }
    mats.colorEntries.push({
      mat: mat,
      color: c
    });
  }

  function colorEntry(mat) {
    for (const e of mats.colorEntries) {
      if (e.mat === mat) {
        return e;
      }
    }
    const c = [mat.baseColor.r, mat.baseColor.g, mat.baseColor.b];
    const e = {
      mat: mat,
      color: c
    };
    mats.colorEntries.push(e);
    return e;
  }

  // Walk the loaded subtree and multiply every Model material's baseColor by
  // the group tint (flora); the authored factor survives as a hue shift.
  function applyTint() {
    // A QML color is an object: Qt.colorEqual, not a string compare, so
    // white tints skip the full material walk.
    if (Qt.colorEqual(mats.tintColor, "#ffffff")) {
      mats.restoreTint();
      return;
    }
    mats.tintMaterials(mats.rootNode, [mats.tintColor.r, mats.tintColor.g, mats.tintColor.b]);
  }

  // Undo the tint: the recorded authored colour returns to every material
  // (alpha stays the material's current one).
  function restoreTint() {
    for (const e of mats.colorEntries) {
      if (e.mat && e.mat.baseColor !== undefined) {
        e.mat.baseColor = Qt.rgba(e.color[0], e.color[1], e.color[2], e.mat.baseColor.a);
      }
    }
  }

  function tintMaterials(object, tint) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat !== null && mat !== undefined && mat.baseColor !== undefined) {
          const e = mats.colorEntry(mat);
          const c = Gltf.multiplyTint(tint, e.color);
          mat.baseColor = Qt.rgba(c[0], c[1], c[2], mat.baseColor.a);
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        mats.tintMaterials(object.children[i], tint);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        mats.tintMaterials(object.resources[j], tint);
      }
    }
  }

  // Scale every material's authored opacity by mirror strength (mirror
  // copies only). opacity < 1 blends regardless of alphaMode, so cutout
  // semantics survive. Returns the number of faded materials.
  function applyMirrorFade() {
    if (!mats.mirrorCopy) {
      return 0;
    }
    // Re-target every recorded material: a strength change reaches the ones
    // a later subtree walk no longer visits.
    for (const entry of mats.fadedMaterials) {
      if (entry.mat) {
        entry.mat.opacity = entry.opacity * mats.mirrorStrength;
      }
    }
    return mats.fadeMaterials(mats.rootNode, mats.mirrorStrength);
  }

  // Fade now and retry on a short timer: RuntimeLoader populates materials
  // asynchronously after Success. Stopping mirror-copy restores the authored
  // opacity and stops the timer.
  function scheduleFade() {
    if (!mats.mirrorCopy) {
      fadeTimer.stop();
      mats.restoreFade();
      return;
    }
    mats.applyMirrorFade();
    fadeTimer.tries = 0;
    fadeTimer.seen = mats.fadedMaterials.length;
    fadeTimer.restart();
  }

  // Restore the authored opacity recorded at the first fade (never a blind
  // 1: a cutout material may author 0.5). A destroyed material (loader
  // reload) leaves a dangling entry: skip it, the stopPlayback pattern.
  function restoreFade() {
    const entries = mats.fadedMaterials;
    mats.fadedMaterials = [];
    for (const entry of entries) {
      if (entry.mat) {
        entry.mat.opacity = entry.opacity;
        if (entry.lighting !== undefined) {
          entry.mat.lighting = entry.lighting;
        }
        if (entry.cullMode !== undefined) {
          entry.mat.cullMode = entry.cullMode;
        }
      }
    }
  }

  // Fade every material (children AND resources), returning the count. The
  // authored opacity is recorded once and each pass multiplies THAT, so
  // strength never compounds. Each RuntimeLoader owns separate materials.
  function fadeMaterials(object, strength) {
    if (object === null || object === undefined) {
      return 0;
    }
    let count = 0;
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat !== null && mat !== undefined && mat.opacity !== undefined) {
          let entry = mats.fadedEntry(mat);
          if (entry === null) {
            entry = {
              mat: mat,
              opacity: mat.opacity,
              lighting: mat.lighting,
              cullMode: mat.cullMode
            };
            mats.fadedMaterials.push(entry);
          }
          mat.opacity = entry.opacity * strength;
          // Unlit under the flip: lit normals point away from the scene
          // lights and the reflection would read as a black smudge (the
          // seabed mirror is NoLighting for the same reason).
          if (mat.lighting !== undefined) {
            mat.lighting = PrincipledMaterial.NoLighting;
          }
          // The negative mirror scale flips triangle winding: the copy must
          // cull the OPPOSITE face, or it shows the hollow far side (no
          // culling) or the inside-out surface (same culling).
          if (mats.mirrorCopy && entry.cullMode !== undefined) {
            if (entry.cullMode === Material.BackFaceCulling) {
              mat.cullMode = Material.FrontFaceCulling;
            } else if (entry.cullMode === Material.FrontFaceCulling) {
              mat.cullMode = Material.BackFaceCulling;
            }
          }
          count++;
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        count += mats.fadeMaterials(object.children[i], strength);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        count += mats.fadeMaterials(object.resources[j], strength);
      }
    }
    return count;
  }

  // The recorded entry for one material (linear scan: a loaded model carries
  // a handful of materials), or null the first time the fade sees it.
  function fadedEntry(mat) {
    for (const entry of mats.fadedMaterials) {
      if (entry.mat === mat) {
        return entry;
      }
    }
    return null;
  }

  // Bounded retry for the mirror fade: a pass that discovers no new material
  // ends it (every material the subtree exposes is faded, not only the
  // first), or the cap so a material-less model never spins forever.
  Timer {
    id: fadeTimer
    interval: 16
    repeat: true
    property int tries: 0
    property int seen: 0
    onTriggered: {
      fadeTimer.tries++;
      mats.applyMirrorFade();
      const count = mats.fadedMaterials.length;
      if ((count === fadeTimer.seen && count > 0) || fadeTimer.tries >= 200) {
        fadeTimer.stop();
      }
      fadeTimer.seen = count;
    }
  }
}
