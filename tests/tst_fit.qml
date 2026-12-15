/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/interior/fit.js" as Fit
import "lib/fitLib.js" as Lib
import "lib/fitParity.js" as Parity

TestCase {
  name: "Fit"

  function test_parity_table() {
    const rows = Parity.parityRows();
    for (let i = 0; i < rows.length; ++i) {
      const row = rows[i];
      const actual = Fit.fitInto(row.bounds, row.volume, row.options);
      Lib.verifyFinite(this, actual, row.tag);
      Lib.checkExpected(this, actual, row.expect, row.tag);
      Lib.verifyParity(this, actual, Lib.legacy(row.bounds, row.volume, row.options), row.tag);
    }
  }

  function test_heights_and_bounds_edge_cases() {
    const bounds = { width: 100, height: 40, depth: 30 };
    const validVolume = Lib.solidVolume();
    const invalidHeights = [0, -225, NaN, Infinity, -Infinity, null, undefined, "garbage"];
    for (let i = 0; i < invalidHeights.length; ++i) {
      const volume = Lib.solidVolume(400, invalidHeights[i], 400);
      const result = Fit.fitInto(bounds, volume, { scaleMult: 0.8 });
      Lib.verifyFinite(this, result, "halfY " + invalidHeights[i]);
      Lib.closeTo(this, result.fit, 0, "halfY invalid fit");
      Lib.closeTo(this, result.unitScale, 0, "halfY invalid unitScale");
      Lib.closeTo(this, result.scale, 0, "halfY invalid scale");
      Lib.closeTo(this, result.halfExtents.x, 0, "halfY invalid half.x");
      Lib.closeTo(this, result.halfExtents.y, 0, "halfY invalid half.y");
      Lib.closeTo(this, result.halfExtents.z, 0, "halfY invalid half.z");
      Lib.closeTo(this, result.position.x, 0, "halfY invalid pos.x");
      Lib.closeTo(this, result.position.y, 0, "halfY invalid pos.y");
      Lib.closeTo(this, result.position.z, 0, "halfY invalid pos.z");
    }
    const badHeights = [0, -40, NaN, Infinity, -Infinity, null, undefined, "bad"];
    for (let j = 0; j < badHeights.length; ++j) {
      const result = Fit.fitInto({ width: 100, height: badHeights[j], depth: 30 }, validVolume, { scaleMult: 0.8 });
      Lib.verifyFinite(this, result, "bounds height " + badHeights[j]);
      Lib.closeTo(this, result.scale, 0, "bounds height invalid scale");
      Lib.closeTo(this, result.halfExtents.x, 0, "bounds height invalid half.x");
      Lib.closeTo(this, result.halfExtents.y, 0, "bounds height invalid half.y");
      Lib.closeTo(this, result.halfExtents.z, 0, "bounds height invalid half.z");
      Lib.closeTo(this, result.fit, 216, "bounds height invalid fit");
    }
    const zeroWidth = Fit.fitInto({ width: 0, height: 40, depth: 30 }, validVolume, { scaleMult: 0.8 });
    Lib.closeTo(this, zeroWidth.scale, 5.4, "zero width scale");
    Lib.closeTo(this, zeroWidth.halfExtents.x, 0, "zero width half.x");
    Lib.closeTo(this, zeroWidth.halfExtents.y, 108, "zero width half.y");
    Lib.closeTo(this, zeroWidth.halfExtents.z, 81, "zero width half.z");
    const zeroDepth = Fit.fitInto({ width: 100, height: 40, depth: 0 }, validVolume, { scaleMult: 0.8 });
    Lib.closeTo(this, zeroDepth.scale, 5.4, "zero depth scale");
    Lib.closeTo(this, zeroDepth.halfExtents.x, 270, "zero depth half.x");
    Lib.closeTo(this, zeroDepth.halfExtents.y, 108, "zero depth half.y");
    Lib.closeTo(this, zeroDepth.halfExtents.z, 0, "zero depth half.z");
    const badWidth = Fit.fitInto({ width: NaN, height: 40, depth: -Infinity }, validVolume, { scaleMult: 0.8 });
    Lib.verifyFinite(this, badWidth, "bad width/depth");
    Lib.closeTo(this, badWidth.scale, 5.4, "bad width/depth scale");
    Lib.closeTo(this, badWidth.halfExtents.x, 0, "bad width/depth half.x");
    Lib.closeTo(this, badWidth.halfExtents.z, 0, "bad width/depth half.z");
    const negativeWidth = Fit.fitInto({ width: -100, height: 40, depth: 30 }, validVolume, { scaleMult: 0.8 });
    Lib.verifyFinite(this, negativeWidth, "negative width");
    Lib.closeTo(this, negativeWidth.halfExtents.x, 0, "negative width half.x");
    const imageDegenerate = Fit.fitInto({ width: 100, height: 0, depth: 0 }, validVolume, { mode: "image", scaleMult: 0.8 });
    Lib.verifyFinite(this, imageDegenerate, "image height 0");
    Lib.closeTo(this, imageDegenerate.scale, 216, "image height 0 scale");
    Lib.closeTo(this, imageDegenerate.halfExtents.x, 108, "image height 0 half.x");
    Lib.closeTo(this, imageDegenerate.halfExtents.y, 108, "image height 0 half.y");
    Lib.closeTo(this, imageDegenerate.halfExtents.z, 108, "image height 0 half.z");
    const nullInput = Fit.fitInto(null, null, null);
    Lib.verifyFinite(this, nullInput, "null inputs");
    Lib.closeTo(this, nullInput.scale, 0, "null scale");
    Lib.closeTo(this, nullInput.fit, 0, "null fit");
    Lib.closeTo(this, nullInput.unitScale, 0, "null unitScale");
    Lib.closeTo(this, nullInput.rotationY, 0, "null rotationY");
    const garbage = Fit.fitInto(bounds, validVolume, {
      heightRatio: NaN,
      scaleMult: "garbage",
      mode: 42,
      anchorX: 99,
      anchorY: -1,
      offsetX: "garbage",
      offsetY: Infinity,
      offsetUnitsX: 99,
      offsetUnitsY: null,
      frame: 99,
      side: 99,
      park: Infinity
    });
    Lib.verifyFinite(this, garbage, "garbage options");
    Lib.closeTo(this, garbage.scale, 5.4, "garbage options scale");
    Lib.closeTo(this, garbage.halfExtents.x, 270, "garbage options half.x");
    Lib.closeTo(this, garbage.position.x, 0, "garbage options pos.x");
    Lib.closeTo(this, garbage.position.y, 0, "garbage options pos.y");
    Lib.closeTo(this, garbage.position.z, 0, "garbage options pos.z");
    const invalidWalls = [0, -10, NaN, Infinity, null, undefined];
    for (let k = 0; k < invalidWalls.length; ++k) {
      const volume = Lib.solidVolume(invalidWalls[k], 225, invalidWalls[k]);
      const result = Fit.fitInto(bounds, volume, { scaleMult: 0.8, anchorX: 1, anchorY: 0, offsetX: 50, offsetY: 0, offsetUnitsX: 0, offsetUnitsY: 0 });
      Lib.verifyFinite(this, result, "invalid wall " + invalidWalls[k]);
      Lib.closeTo(this, result.position.x, 0, "invalid wall pos.x");
      Lib.closeTo(this, result.position.y, 0, "invalid wall pos.y");
    }
  }

  function test_offsets_percent_clamped() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const volume = Lib.solidVolume();
    const percents = [-1000, -200, -100, -50, 0, 50, 100, 200, 1000];
    for (let i = 0; i < percents.length; ++i) {
      const percent = percents[i];
      const options = {
        mode: "preset",
        scaleMult: 0.8,
        offsetX: percent,
        offsetY: percent,
        offsetUnitsX: 0,
        offsetUnitsY: 0
      };
      const result = Fit.fitInto(bounds, volume, options);
      const clamped = Math.min(100, Math.max(-100, percent));
      Lib.closeTo(this, result.position.x, clamped * 4, "percent x " + percent);
      Lib.closeTo(this, result.position.y, clamped * 2.25, "percent y " + percent);
    }
    const pixels = [-999, -500, 0, 500, 999];
    for (let j = 0; j < pixels.length; ++j) {
      const pixel = pixels[j];
      const result = Fit.fitInto(bounds, volume, {
        mode: "preset",
        scaleMult: 0.8,
        offsetX: pixel,
        offsetY: -pixel,
        offsetUnitsX: 1,
        offsetUnitsY: 1
      });
      const clamped = Math.min(500, Math.max(-500, pixel));
      Lib.closeTo(this, result.position.x, clamped, "pixel x " + pixel);
      Lib.closeTo(this, result.position.y, -clamped, "pixel y " + pixel);
    }
    const defaultUnits = Fit.fitInto(bounds, volume, {
      mode: "preset",
      scaleMult: 0.8,
      offsetX: 50,
      offsetY: -50
    });
    Lib.closeTo(this, defaultUnits.position.x, 200, "default units x");
    Lib.closeTo(this, defaultUnits.position.y, -112.5, "default units y");
  }

  function test_sheet_vs_volume_shape() {
    const bounds = { width: 100, height: 100, depth: 100 };
    const sheet = Lib.makeVolume("sheet", 400, 225, 400, 2, 2, true);
    const solid = Lib.makeVolume("polygon", 400, 225, 400, 400, 2, false);
    const auto = { mode: "preset", scaleMult: 0.8 };
    const sheetAuto = Fit.fitInto(bounds, sheet, auto);
    const solidAuto = Fit.fitInto(bounds, solid, auto);
    Lib.closeTo(this, sheetAuto.position.z, -4, "sheet auto z");
    Lib.closeTo(this, solidAuto.position.z, 0, "solid auto z");
    const front = { mode: "preset", scaleMult: 0.8, side: 2, park: 90 };
    const sheetFront = Fit.fitInto(bounds, sheet, front);
    const solidFront = Fit.fitInto(bounds, solid, front);
    Lib.closeTo(this, sheetFront.position.z, 4, "sheet front z");
    Lib.closeTo(this, sheetFront.rotationY, 0, "sheet front rotationY");
    Lib.closeTo(this, solidFront.position.z, 0, "solid front z rotated");
    Lib.closeTo(this, solidFront.position.x, 510, "solid front x rotated");
    Lib.closeTo(this, solidFront.rotationY, 90, "solid front rotationY");
    const otherShape = Fit.fitInto(bounds, Lib.makeVolume("star", 400, 225, 400, 400, 2, false), front);
    Lib.closeTo(this, otherShape.position.x, solidFront.position.x, "shape ignores resolved volume");
    Lib.closeTo(this, otherShape.position.z, solidFront.position.z, "shape ignores resolved volume z");
    const sheetGapZero = Fit.fitInto(bounds, Lib.makeVolume("sheet", 400, 225, 400, 2, 0, true), { mode: "preset", scaleMult: 0.8, side: 2 });
    Lib.closeTo(this, sheetGapZero.position.z, 4, "sheet gap 0 pad floor");
  }
}
