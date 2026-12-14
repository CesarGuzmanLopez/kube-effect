/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis water: flat translucent sheet with two tiles scrolling through
// Texture.positionU/V plus a CPU swell (wall-attenuated, <= 1 % of the
// column). No shaders; Helpers isolated in AtlantisWaterMesh.qml.

import QtQuick
import QtQuick3D

import "../../domain/aquarium/atlantisWater.js" as WaterDynamics
import "../../scene/cube"
import "../../domain/interior/globeGeometry.js" as GlobeGeo

// qmllint: volume is the solid port; the Loader item is
// a concrete mesh holder. Silence the per-site unknown-property warnings.
// qmllint disable missing-property

Node {
  id: atlantisWater

  required property VolumePort volume

  property bool waterOn: false
  property int waterLevel: 60
  property int waterOpacity: 45
  property real mirrorStrength: 1

  // Wave knobs: height % of the column (mapped x0.12, hard-capped at 1 % of
  // the column), phase speed multiplier, mesh quality (0 low / 1 auto LOD /
  // 2 fine).
  property int waveAmplitudePct: 0
  // Fine specular layer strength (0 = single-layer variant).
  property real sparkleOpacity: 0.12
  property real waveSpeed: 0.5
  property int waterQuality: 1

  property bool meshWarned: false

  // Fast-spin swell add-on, quantised to four buckets (0 / 25 / 50 / 100 %
  // of 1 % of the water column): the mesh retunes only when the bucket
  // changes; bucket 0 returns to the knob.
  property real disturbance: 0
  // Amplitude actually fed to the mesh: assigned, not bound, so only the two
  // handlers below recompute it (an unchanged value emits no signal) and a
  // disturbance tick never rebuilds the buffers on its own.
  property real swellAmp: ampTotal
  onAmpTotalChanged: atlantisWater.rebuildMesh()
  onDisturbanceChanged: atlantisWater.rebuildMesh()
  // The shake adds up to 1 % of the column on the knob (WaterDynamics.
  // swellAmp owns the bucket table); the mesh keeps its buffers and only
  // retunes the component table.
  function rebuildMesh() {
    atlantisWater.swellAmp = WaterDynamics.swellAmp(atlantisWater.ampTotal, atlantisWater.usableHeight, atlantisWater.disturbance);
  }

  // Globe: the shaft is the ball, so the sheet rides the sphere radius.
  readonly property bool sphere: volume.globeActive === true
  // Interior half height: the band edge on the sphere (the sheet must stay
  // inside the glass), the cap plane everywhere else.
  readonly property real halfY: sphere ? GlobeGeo.globeBandHalfHeight(volume.globeRadius, volume.globeCapShare) : volume.wallHalfHeight
  readonly property real sheetY: -halfY + (waterLevel / 100) * 2 * halfY
  readonly property real usableHeight: Math.max(0, sheetY + halfY)
  // Water-level circle of the ball (the disc the sheet must not leave);
  // globeGeometry.js owns the math.
  readonly property real sphereRadiusAtSheet: GlobeGeo.sphereRadiusAt(volume.globeRadius, sheetY)
  readonly property real ampTotal: WaterDynamics.waveAmplitudeTotal(usableHeight, waveAmplitudePct)
  readonly property real inradius: sphere ? sphereRadiusAtSheet : volume.wallRadius
  // Walls the sheet is clipped to (atlantisWater.js owns the shape choice):
  // drum, globe and point star bound a disc, inscribed for the star because
  // its 2N outline is concave.
  readonly property var walls: WaterDynamics.sheetWalls(volume, sphereRadiusAtSheet)
  readonly property bool discWalls: walls.cylinder === true

  property int lod: 1
  property real lodProxy: volume.faceSize.width
  onLodProxyChanged: atlantisWater.updateLod()
  function updateLod() {
    if (atlantisWater.waterQuality === 0) {
      atlantisWater.lod = 0;
    } else if (atlantisWater.waterQuality === 2) {
      atlantisWater.lod = 2;
    } else {
      atlantisWater.lod = WaterDynamics.lodLevel(atlantisWater.volume.faceSize.width, atlantisWater.lod);
    }
  }
  onWaterQualityChanged: atlantisWater.updateLod()
  Component.onCompleted: atlantisWater.updateLod()
  readonly property var lodMesh: WaterDynamics.lodMesh(lod)

  // Driven by the aquarium's single clock (30 Hz phase): minimal swell and
  // two scrolling tile layers with real dt; the sheet stays level (no slosh).
  function tickWater(dt) {
    const h = Math.min(0.10, Math.max(0.001, dt));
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
      item.bindSolid(atlantisWater.volume);
      // Bound, not set: a live shape change swaps the grid too (a stale N-gon
      // at the point star would leave the solid at the notches).
      item.useDisc = Qt.binding(() => atlantisWater.discWalls);
      item.radius = Qt.binding(() => atlantisWater.inradius);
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
        source: atlantisWater.waterOn ? Qt.resolvedUrl("../../../backgrounds/water-surface.png") : ""
        scaleU: 1.0
        scaleV: 1.0
        minFilter: Texture.Linear
        magFilter: Texture.Linear
        mipFilter: Texture.Linear
        generateMipmaps: true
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
        source: Qt.resolvedUrl("../../../backgrounds/water-sparkle.png")
        scaleU: 2.3
        scaleV: 2.3
        minFilter: Texture.Linear
        magFilter: Texture.Linear
        mipFilter: Texture.Linear
        generateMipmaps: true
      }
      lighting: PrincipledMaterial.NoLighting
      alphaMode: PrincipledMaterial.Blend
      opacity: atlantisWater.sparkleOpacity * atlantisWater.mirrorStrength
      cullMode: Material.NoCulling
    }
  }
}
