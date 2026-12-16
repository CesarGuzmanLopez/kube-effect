/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/faceLayout.js" as FaceLayout
import "../package/contents/ui/domain/common/geometry/gridLayout.js" as Grid

TestCase {
  name: "FaceLayout"

  function baseConfig(overrides) {
    const config = {
      isSheet: false,
      isStar: false,
      starPanelRadius: 0,
      faceDistance: 100,
      sheetGap: 1,
      angleTick: 90,
      unfoldProgress: 0,
      expoProgress: 0,
      unfoldLayout: null,
      expoLayout: null,
      faceCount: 4,
      faceHeight: 400,
      foldActive: false,
      transitionProgress: 1
    };
    if (overrides !== null && overrides !== undefined) {
      for (const key in overrides) {
        config[key] = overrides[key];
      }
    }
    return config;
  }

  function test_face_azimuth_sheet_and_ring() {
    compare(FaceLayout.faceAzimuth(true, 90, 1), 180);
    compare(FaceLayout.faceAzimuth(false, 90, 3), 270);
    compare(FaceLayout.faceAzimuth(false, NaN, 2), 0);
  }

  function test_solid_face_position_sheet_and_ring() {
    compare(FaceLayout.solidFacePosition(baseConfig({
      isSheet: true
    }), 0), {
      x: 0,
      y: 0,
      z: 1
    });
    compare(FaceLayout.solidFacePosition(baseConfig({
      isSheet: true
    }), 1), {
      x: 0,
      y: 0,
      z: -1
    });
    const right = FaceLayout.solidFacePosition(baseConfig({}), 1);
    fuzzyCompare(right.x, 100, 1e-9);
    fuzzyCompare(right.y, 0, 1e-9);
    fuzzyCompare(right.z, 0, 1e-9);
    const top = FaceLayout.solidFacePosition(baseConfig({
      isStar: true,
      starPanelRadius: 50,
      faceDistance: 100
    }), 0);
    fuzzyCompare(top.x, 0, 1e-9);
    fuzzyCompare(top.z, 50, 1e-9);
  }

  function test_unfold_blend_position_and_shortest_yaw() {
    const layout = {
      positions: [{
        x: 10,
        y: 20,
        z: 0
      }],
      rotations: [{
        x: 0,
        y: 360,
        z: 0
      }]
    };
    const solid = FaceLayout.unfoldedFacePosition(baseConfig({}), 3);
    fuzzyCompare(solid.x, -100, 1e-9);
    fuzzyCompare(solid.z, 0, 1e-9);
    const half = FaceLayout.unfoldedFacePosition(baseConfig({
      unfoldProgress: 0.5,
      unfoldLayout: layout
    }), 0);
    fuzzyCompare(half.x, 5, 1e-9);
    fuzzyCompare(half.y, 10, 1e-9);
    fuzzyCompare(half.z, 50, 1e-9);
    const euler = FaceLayout.unfoldedFaceEuler(baseConfig({
      unfoldProgress: 0.5,
      unfoldLayout: layout
    }), 0);
    fuzzyCompare(euler.y, 0, 1e-9);
    const full = FaceLayout.unfoldedFaceEuler(baseConfig({
      unfoldProgress: 1,
      unfoldLayout: layout
    }), 0);
    fuzzyCompare(full.y, 360, 1e-9);
  }

  function test_expo_and_fold_layers() {
    const expo = {
      positions: [{
        x: 30,
        y: 40,
        z: 0
      }],
      rotations: [{
        x: 0,
        y: 0,
        z: 0
      }]
    };
    const pose = FaceLayout.facePosition(baseConfig({
      expoProgress: 1,
      expoLayout: expo
    }), 0);
    fuzzyCompare(pose.x, 30, 1e-9);
    fuzzyCompare(pose.y, 40, 1e-9);
    fuzzyCompare(pose.z, 0, 1e-9);
    const folded = FaceLayout.faceEuler(baseConfig({
      foldActive: true,
      transitionProgress: 0
    }), 0);
    // foldFacePose at progress 0 gives +55 deg on even index 0.
    fuzzyCompare(folded.x, 55, 1e-6);
    fuzzyCompare(folded.y, 0, 1e-9);
    const foldedPos = FaceLayout.facePosition(baseConfig({
      foldActive: true,
      transitionProgress: 0,
      faceHeight: 400
    }), 0);
    fuzzyCompare(foldedPos.x, 0, 1e-6);
    fuzzyCompare(foldedPos.z, 100 + 400 * 0.16, 1e-6);
    // Garbage stays finite.
    const safe = FaceLayout.facePosition(baseConfig({
      unfoldProgress: NaN,
      expoProgress: "bad"
    }), 1);
    verify(Number.isFinite(safe.x) && Number.isFinite(safe.y) && Number.isFinite(safe.z));
  }

  function test_wall_mode_flat_grid_and_expo_blend() {
    const wallLayout = {
      positions: [{
        x: -50,
        y: 30,
        z: 0
      }, {
        x: 50,
        y: 30,
        z: 0
      }]
    };
    const config = baseConfig({
      wallMode: true,
      wallLayout: wallLayout,
      unfoldProgress: 1,
      unfoldLayout: {
        positions: [{
          x: 999,
          y: 999
        }]
      }
    });
    const pose = FaceLayout.facePosition(config, 0);
    fuzzyCompare(pose.x, -50, 1e-9);
    fuzzyCompare(pose.y, 30, 1e-9);
    fuzzyCompare(pose.z, 0, 1e-9);
    const euler = FaceLayout.faceEuler(config, 0);
    compare(euler, {
      x: 0,
      y: 0,
      z: 0
    });
    // Expo blends on top of the wall layout.
    const blended = FaceLayout.facePosition(baseConfig({
      wallMode: true,
      wallLayout: wallLayout,
      expoProgress: 0.5,
      expoLayout: {
        positions: [{
          x: 50,
          y: -30
        }]
      }
    }), 0);
    fuzzyCompare(blended.x, 0, 1e-9);
    fuzzyCompare(blended.y, 0, 1e-9);
    // Missing wall layout falls back to the solid pose with finite values.
    const fallback = FaceLayout.facePosition(baseConfig({
      wallMode: true,
      wallLayout: null
    }), 0);
    verify(Number.isFinite(fallback.x) && Number.isFinite(fallback.y) && Number.isFinite(fallback.z));
  }

  function test_unified_grid_layout_drives_wall_unfold_and_expo() {
    const grid = Grid.gridLayout(4, 0, 0, {
      width: 100,
      height: 50
    }, 10);
    const wall = baseConfig({
      wallMode: true,
      wallLayout: grid,
      unfoldLayout: grid,
      expoLayout: grid
    });
    const wallPose = FaceLayout.facePosition(wall, 1);
    fuzzyCompare(wallPose.x, 55, 1e-9);
    fuzzyCompare(wallPose.y, 30, 1e-9);
    fuzzyCompare(wallPose.z, 0, 1e-9);
    const wallExpo = FaceLayout.facePosition(baseConfig({
      wallMode: true,
      wallLayout: grid,
      expoLayout: grid,
      expoProgress: 0.5
    }), 1);
    fuzzyCompare(wallExpo.x, 55, 1e-9);
    fuzzyCompare(wallExpo.y, 30, 1e-9);
    fuzzyCompare(wallExpo.z, 0, 1e-9);
    const flat = baseConfig({
      unfoldProgress: 1,
      expoProgress: 1,
      unfoldLayout: grid,
      expoLayout: grid
    });
    const flatPose = FaceLayout.facePosition(flat, 1);
    fuzzyCompare(flatPose.x, wallPose.x, 1e-9);
    fuzzyCompare(flatPose.y, wallPose.y, 1e-9);
    fuzzyCompare(flatPose.z, wallPose.z, 1e-9);
    compare(FaceLayout.faceEuler(flat, 1), {
      x: 0,
      y: 0,
      z: 0
    });
  }

  function test_desktop_label() {
    compare(FaceLayout.desktopLabel({
      name: "Work"
    }, 0), "Work");
    compare(FaceLayout.desktopLabel({
      name: "  "
    }, 2), "3");
    compare(FaceLayout.desktopLabel(null, 0), "1");
  }
}
