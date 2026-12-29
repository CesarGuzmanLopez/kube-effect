/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis water: flat translucent sheet with two tiles scrolling through
// Texture.positionU/V plus a GPU swell in the vertex shader (wall-attenuated,
// capped at 8 % of the water column and 20 % of the gap to the lid). Helpers
// isolated in AtlantisWaterMesh.qml.
// CustomMaterial is stock QtQuick3D (Qt 6.9+), no Helpers dependency: if a
// build lacked it the QML type would fail to load and the sheet stays hidden
// (the GPU swell has no CPU fallback by design).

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
  property int waterLevel: 80
  property int waterOpacity: 45
  property real mirrorStrength: 1
  // Mirror copy: the leader Atlantis block (null on the leader). While a
  // source is bound this copy builds no mesh holder and shares the leader
  // sheet geometry (same volume and walls); the Loader reactivates if the
  // source goes away.
  property var followMeshSource: null
  readonly property var followMesh: atlantisWater.followMeshSource !== null && atlantisWater.followMeshSource !== undefined ? atlantisWater.followMeshSource.waterMesh : null

  // Wave knobs: height % of the column (mapped x0.30, hard-capped at 8 % of
  // the column and 20 % of the gap to the lid), phase speed multiplier, mesh
  // quality (0 low / 1 auto LOD / 2 fine). Factory amplitude mirrors the
  // schema default (15).
  property int waveAmplitudePct: 15
  // Fine specular layer strength (0 = single-layer variant).
  property real sparkleOpacity: 0.12
  property real waveSpeed: 0.65
  property int waterQuality: 1
  // Vertex shader clock: the tick advances only this and the two tile offsets.
  property real waveTime: 0

  property bool meshWarned: false

  // Fast-spin swell add-on, quantised to four buckets (0 / 25 / 50 / 100 %
  // of 1 % of the water column): the shader uniforms retune only when the
  // bucket changes; bucket 0 returns to the knob.
  property real disturbance: 0
  // Amplitude actually fed to the shader: assigned, not bound, so only the
  // two handlers below recompute it (an unchanged value emits no signal) and
  // a disturbance tick never touches the mesh.
  property real swellAmp: ampTotal
  onAmpTotalChanged: atlantisWater.rebuildMesh()
  onDisturbanceChanged: atlantisWater.rebuildMesh()
  // The shake adds up to 1 % of the column on the knob (WaterDynamics.
  // swellAmp owns the bucket table and clamps the total to the amplitude
  // budget); the mesh keeps its buffers and only the wave uniforms are
  // recomputed.
  function rebuildMesh() {
    atlantisWater.swellAmp = WaterDynamics.swellAmp(atlantisWater.ampTotal, atlantisWater.usableHeight, atlantisWater.disturbance, atlantisWater.headroom);
  }

  // Globe: the shaft is the ball, so the sheet rides the sphere radius.
  readonly property bool sphere: volume.globeActive === true
  // Interior half height: the band edge on the sphere (the sheet must stay
  // inside the glass), the cap plane everywhere else.
  readonly property real halfY: sphere ? GlobeGeo.globeBandHalfHeight(volume.globeRadius, volume.globeCapShare) : volume.wallHalfHeight
  readonly property real sheetY: -halfY + (waterLevel / 100) * 2 * halfY
  readonly property real usableHeight: Math.max(0, sheetY + halfY)
  // Gap between the sheet and the lid/cap: the swell budget never spends
  // more than 20 % of it, so crests cannot reach the top surface.
  readonly property real headroom: Math.max(0, halfY - sheetY)
  onUsableHeightChanged: atlantisWater.rebuildMesh()
  onHeadroomChanged: atlantisWater.rebuildMesh()
  // Water-level circle of the ball (the disc the sheet must not leave);
  // globeGeometry.js owns the math.
  readonly property real sphereRadiusAtSheet: GlobeGeo.sphereRadiusAt(volume.globeRadius, sheetY)
  readonly property real ampTotal: WaterDynamics.waveAmplitudeTotal(usableHeight, waveAmplitudePct, headroom)
  readonly property real inradius: sphere ? sphereRadiusAtSheet : volume.wallRadius
  // Walls the sheet is clipped to (atlantisWater.js owns the shape choice):
  // drum, globe and point star bound a disc, inscribed for the star because
  // its 2N outline is concave.
  readonly property var walls: WaterDynamics.sheetWalls(volume, sphereRadiusAtSheet)
  readonly property bool discWalls: walls.cylinder === true
  // Footprint diameter used by the wave frequencies (same formula as the
  // sheet grid: drum/globe radius or polygon circumdiameter).
  readonly property real waveDiameter: walls.cylinder === true ? walls.radius * 2 : (walls.sides >= 3 ? walls.apothem / Math.cos(Math.PI / walls.sides) * 2 : 0)
  readonly property var waveShader: WaterDynamics.waveUniforms(atlantisWater.waveDiameter, atlantisWater.swellAmp, atlantisWater.waveSpeed)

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

  // Driven by the aquarium's single clock (30 Hz phase): advances the vertex
  // shader clock and the two scrolling tile layers only; vertices and normals
  // are never rebuilt per tick. The sheet stays level (no slosh). A missing or
  // garbage dt is ignored, and a poisoned clock restarts from 0, so a NaN
  // never reaches the shader uniforms.
  function tickWater(dt) {
    if (!Number.isFinite(dt) || dt <= 0) {
      return;
    }
    if (!Number.isFinite(atlantisWater.waveTime)) {
      atlantisWater.waveTime = 0;
    }
    const h = Math.min(0.10, Math.max(0.001, dt));
    atlantisWater.waveTime += h;
    waterTexture.positionU = (waterTexture.positionU + h * 0.010) % 1;
    waterTexture.positionV = (waterTexture.positionV + h * 0.006) % 1;
    sparkleTexture.positionU = (sparkleTexture.positionU - h * 0.017) % 1;
    sparkleTexture.positionV = (sparkleTexture.positionV - h * 0.011) % 1;
  }

  // Re-open the file-wide suppression (trailing disables are line-scoped).
  // qmllint disable missing-property

  Loader {
    id: meshLoader
    active: atlantisWater.waterOn && atlantisWater.followMeshSource === null
    source: "AtlantisWaterMesh.qml"
    onLoaded: {
      item.bindSolid(atlantisWater.volume);
      // Bound, not set: a live shape change swaps the grid too (a stale N-gon
      // at the point star would leave the solid at the notches).
      item.useDisc = Qt.binding(() => atlantisWater.discWalls);
      item.radius = Qt.binding(() => atlantisWater.inradius);
      item.rings = Qt.binding(() => atlantisWater.lodMesh.rings);
      item.segments = Qt.binding(() => atlantisWater.lodMesh.segments);
      item.marginWall = Qt.binding(() => atlantisWater.inradius * 0.08);
      item.walls = Qt.binding(() => atlantisWater.walls);
    }
    onStatusChanged: {
      if (status === Loader.Error && !atlantisWater.meshWarned) {
        atlantisWater.meshWarned = true;
        console.warn("kube-effect: Atlantis water mesh unavailable (QtQuick3D.Helpers missing?); the water stays hidden");
      }
    }
  }
  readonly property var mesh: atlantisWater.followMesh !== null ? atlantisWater.followMesh : (meshLoader.status === Loader.Ready && meshLoader.item !== null ? meshLoader.item.mesh : null)

  Model {
    id: waterSheet
    visible: atlantisWater.waterOn && atlantisWater.mesh !== null
    geometry: atlantisWater.mesh
    position: Qt.vector3d(0, atlantisWater.sheetY, 0)
    pickable: false
    materials: AtlantisWaterMaterial {
      colorMap: TextureInput {
        texture: Texture {
          id: waterTexture
          source: atlantisWater.waterOn ? Qt.resolvedUrl("../../../backgrounds/water-surface.png") : ""
          scaleU: 1.0
          scaleV: 1.0
          minFilter: Texture.Linear
          magFilter: Texture.Linear
          mipFilter: Texture.Linear
          generateMipmaps: true
        }
      }
      baseTint: "#2a7fa8"
      surfaceOpacity: atlantisWater.waterOpacity / 100 * atlantisWater.mirrorStrength
      textureOffset: Qt.vector2d(waterTexture.positionU, waterTexture.positionV)
      textureScale: Qt.vector2d(waterTexture.scaleU, waterTexture.scaleV)
      fresnelStrength: 0.06
      waveTime: atlantisWater.waveTime
      waveK: atlantisWater.waveShader.k
      waveA: atlantisWater.waveShader.a
      waveDirX: atlantisWater.waveShader.dirX
      waveDirZ: atlantisWater.waveShader.dirZ
      waveOmega: atlantisWater.waveShader.omega
      wavePhase: atlantisWater.waveShader.phase
      waveBound: atlantisWater.waveShader.bound
    }
  }

  // Fine specular layer: same geometry, finer scale, opposite scroll.
  Model {
    visible: waterSheet.visible
    geometry: atlantisWater.mesh
    position: Qt.vector3d(0, atlantisWater.sheetY + 0.6, 0)
    pickable: false
    materials: AtlantisWaterMaterial {
      colorMap: TextureInput {
        texture: Texture {
          id: sparkleTexture
          source: atlantisWater.waterOn ? Qt.resolvedUrl("../../../backgrounds/water-sparkle.png") : ""
          scaleU: 2.3
          scaleV: 2.3
          minFilter: Texture.Linear
          magFilter: Texture.Linear
          mipFilter: Texture.Linear
          generateMipmaps: true
        }
      }
      baseTint: "#cfe8f2"
      surfaceOpacity: atlantisWater.sparkleOpacity * atlantisWater.mirrorStrength
      textureOffset: Qt.vector2d(sparkleTexture.positionU, sparkleTexture.positionV)
      textureScale: Qt.vector2d(sparkleTexture.scaleU, sparkleTexture.scaleV)
      fresnelStrength: 0
      waveTime: atlantisWater.waveTime
      waveK: atlantisWater.waveShader.k
      waveA: atlantisWater.waveShader.a
      waveDirX: atlantisWater.waveShader.dirX
      waveDirZ: atlantisWater.waveShader.dirZ
      waveOmega: atlantisWater.waveShader.omega
      wavePhase: atlantisWater.waveShader.phase
      waveBound: atlantisWater.waveShader.bound
    }
  }
}
