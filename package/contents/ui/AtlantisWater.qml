/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis water (option C, texture-dominant): flat translucent sheet at the
// water level + TWO animated CC0 tiles (soft low-frequency swell + fine
// specular glints) scrolling at distinct scales/directions via
// Texture.positionU/V, plus a MINIMAL correct CPU swell (3 long sines,
// effective amplitude <= 1 % of the column, wall-attenuated, no Gerstner).
// Slosh tilt on turn stays (smooth, exact settle). No shaders, store-only.
// QtQuick3D.Helpers stays isolated in AtlantisWaterMesh.qml behind the Loader.

import QtQuick
import QtQuick3D

import "atlantisWater.js" as WaterDynamics

// qmllint: solid is Cube at runtime but declared as Node; the Loader item is
// a concrete mesh holder. Silence the per-site unknown-property warnings.
// qmllint disable missing-property

Node {
  id: atlantisWater

  required property Node solid

  property bool waterOn: false
  property int waterLevel: 60
  property int waterOpacity: 45
  property real mirrorStrength: 1
  property bool screenVisible: true

  // Wave knobs: height % of the column (mapped x0.12 internally, hard-capped
  // at 1 % of the column), phase speed multiplier, mesh quality
  // (0 low / 1 auto LOD / 2 fine).
  property int waveAmplitudePct: 0
  // Fine specular layer strength (0 = single-layer variant).
  property real sparkleOpacity: 0.12
  property real waveSpeed: 0.5
  property int waterQuality: 1

  property bool meshWarned: false
  property real waveClock: 0

  // Fast-spin swell: the mesh precomputes its component table and the wall
  // attenuation per rebuild (AtlantisWaterMesh), so the swell changes only
  // when the amplitude is recomputed and the buffers rebuilt. The add-on is
  // QUANTISED to four buckets (0 / 25 / 50 / 100 % of 1 % of the water
  // column): the rebuild allocates buffers, and four steps per shake read as
  // a growing swell while capping the work. Bucket 0 is also the falling
  // edge, so the amplitude returns exactly to the knob.
  property real disturbance: 0
  // Amplitude actually fed to the mesh. Assigned (not bound) so a disturbance
  // tick never rebuilds the buffers on its own; both handlers below recompute
  // it, and an unchanged value emits no signal.
  property real swellAmp: ampTotal
  onAmpTotalChanged: atlantisWater.rebuildMesh()
  onDisturbanceChanged: atlantisWater.rebuildMesh()
  // The shake ADDS up to 1 % of the water column on top of the knob, so the
  // swell grows even with the factory amplitude at 0 (WaterDynamics.swellAmp
  // owns the bucket table). The mesh keeps its static buffers: only the
  // component table changes (AtlantisWaterMesh.retune).
  function rebuildMesh() {
    atlantisWater.swellAmp = WaterDynamics.swellAmp(atlantisWater.ampTotal, atlantisWater.usableHeight, atlantisWater.disturbance);
  }

  readonly property real halfY: solid.faceSize.height / 2
  readonly property real sheetY: -halfY + (waterLevel / 100) * 2 * halfY
  readonly property real usableHeight: Math.max(0, sheetY + halfY)
  readonly property real ampTotal: WaterDynamics.waveAmplitudeTotal(usableHeight, waveAmplitudePct)
  readonly property real inradius: solid.cylinderActive === true ? solid.cylinderRadius : solid.faceDistance
  readonly property var walls: solid.cylinderActive === true ? {
    cylinder: true,
    radius: solid.cylinderRadius,
    azimuth0: solid.faceAzimuth(0)
  } : {
    sides: solid.geometryCount,
    apothem: solid.faceDistance,
    azimuth0: solid.faceAzimuth(0)
  }

  property int lod: 1
  property real lodProxy: solid.faceSize.width
  onLodProxyChanged: atlantisWater.updateLod()
  function updateLod() {
    if (atlantisWater.waterQuality === 0) {
      atlantisWater.lod = 0;
    } else if (atlantisWater.waterQuality === 2) {
      atlantisWater.lod = 2;
    } else {
      atlantisWater.lod = WaterDynamics.lodLevel(atlantisWater.solid.faceSize.width, atlantisWater.lod);
    }
  }
  onWaterQualityChanged: atlantisWater.updateLod()
  Component.onCompleted: atlantisWater.updateLod()
  readonly property var lodMesh: WaterDynamics.lodMesh(lod)

  // Driven by the aquarium's single clock (30 Hz phase): minimal swell +
  // two scrolling tile layers with real dt. The sheet stays level (no slosh).
  function tickWater(dt) {
    const h = Math.min(0.10, Math.max(0.001, dt));
    atlantisWater.waveClock += h;
    if (meshLoader.item !== null) {
      meshLoader.item.waveTime += h;
      meshLoader.item.updateWaves();
    }
    waterTexture.positionU = (waterTexture.positionU + h * 0.010) % 1;
    waterTexture.positionV = (waterTexture.positionV + h * 0.006) % 1;
    sparkleTexture.positionU = (sparkleTexture.positionU - h * 0.017) % 1;
    sparkleTexture.positionV = (sparkleTexture.positionV - h * 0.011) % 1;
  }

  // Re-open the file-wide suppression (trailing disables are line-scoped).
  // qmllint disable missing-property

  Loader {
    id: meshLoader
    active: atlantisWater.waterOn
    source: "AtlantisWaterMesh.qml"
    onLoaded: {
      item.bindSolid(atlantisWater.solid);
      item.rings = Qt.binding(() => atlantisWater.lodMesh.rings);
      item.segments = Qt.binding(() => atlantisWater.lodMesh.segments);
      item.waveAmp = Qt.binding(() => atlantisWater.swellAmp);
      item.waveSpeed = Qt.binding(() => atlantisWater.waveSpeed);
      item.marginWall = Qt.binding(() => atlantisWater.inradius * 0.08);
      item.walls = Qt.binding(() => atlantisWater.walls);
      item.bottomLocal = Qt.binding(() => -atlantisWater.usableHeight);
      item.surfaceLocal = 0;
      item.marginY = Qt.binding(() => atlantisWater.usableHeight * 0.07);
    }
    onStatusChanged: {
      if (status === Loader.Error && !atlantisWater.meshWarned) {
        atlantisWater.meshWarned = true;
        console.warn("kube-effect: Atlantis water mesh unavailable (QtQuick3D.Helpers missing?); the water stays hidden");
      }
    }
  }
  readonly property var mesh: meshLoader.status === Loader.Ready && meshLoader.item !== null ? meshLoader.item.mesh : null

  Model {
    id: waterSheet
    visible: atlantisWater.waterOn && atlantisWater.mesh !== null
    geometry: atlantisWater.mesh
    position: Qt.vector3d(0, atlantisWater.sheetY, 0)
    pickable: false
    materials: PrincipledMaterial {
      baseColor: "#2a7fa8"
      baseColorMap: Texture {
        id: waterTexture
        source: Qt.resolvedUrl("../backgrounds/water-surface.png")
        scaleU: 1.0
        scaleV: 1.0
      }
      lighting: PrincipledMaterial.NoLighting
      alphaMode: PrincipledMaterial.Blend
      opacity: atlantisWater.waterOpacity / 100 * atlantisWater.mirrorStrength
      cullMode: Material.NoCulling
    }
  }

  // Fine specular layer: same geometry, finer scale, opposite scroll.
  Model {
    id: sparkleSheet
    visible: waterSheet.visible
    geometry: atlantisWater.mesh
    position: Qt.vector3d(0, atlantisWater.sheetY + 0.6, 0)
    pickable: false
    materials: PrincipledMaterial {
      baseColor: "#cfe8f2"
      baseColorMap: Texture {
        id: sparkleTexture
        source: Qt.resolvedUrl("../backgrounds/water-sparkle.png")
        scaleU: 2.3
        scaleV: 2.3
      }
      lighting: PrincipledMaterial.NoLighting
      alphaMode: PrincipledMaterial.Blend
      opacity: atlantisWater.sparkleOpacity * atlantisWater.mirrorStrength
      cullMode: Material.NoCulling
    }
  }
}
