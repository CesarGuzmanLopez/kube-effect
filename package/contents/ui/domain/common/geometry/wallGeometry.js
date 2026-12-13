/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior wall of the solid (pure JS). One responsible file: Cube.qml
// binds these and every tank consumer (water, seabed, flora, bubbles,
// school, snow, lights) reads only wallRadius / wallHalfHeight. On the globe
// wallHalfHeight is the ball radius: the closing surfaces (caps, floor plate,
// mirror) read it, while the sized content uses the band half height of
// globeGeometry.globeBandHalfHeight.
//
// Polygon measures its apothem; Cylinder its drum radius; Globe its ball;
// Star its core wall less STAR_WALL_MARGIN: the exact minimum
// axis-to-panel-segment distance on the point layout (EVEN 6+) and the crease
// radius on the folded one (3-4 and every odd count). Degenerate input
// answers 0 (the callers pin the camera).

.import "../scalars.js" as Scalars

const num = Scalars.num;

// The star core is TANGENT to its panels at the chord midpoints, so the tank
// keeps this margin off it: water, flora and the school stay inside the
// core and the star points stay dry (a design choice, not a bug).
const STAR_WALL_MARGIN = 2;

// Tank radius of the star from its core wall.
function starTankRadius(coreRadius) {
  const core = num(coreRadius, 0);
  return Math.max(0, core - STAR_WALL_MARGIN);
}

// Radius of the wall the interior lives inside.
function wallRadius(isGlobe, cylinderActive, globeRadius, cylinderRadius, faceDistance) {
  if (isGlobe === true) {
    return num(globeRadius, 0);
  }
  if (cylinderActive === true) {
    return num(cylinderRadius, 0);
  }
  return num(faceDistance, 0);
}

// Half height of that wall: the ball radius on the globe, else half a face.
function wallHalfHeight(isGlobe, globeRadius, faceHeight) {
  return isGlobe === true ? num(globeRadius, 0) : num(faceHeight, 0) / 2;
}

// Whole tank wall of one solid, resolved from the ACTIVE meshes: a globe
// whose lune mesh failed is not a sphere, so it falls back to the flat
// polygon values (apothem, half a face). Cube binds both wall reads here.
function solidWall(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  const globe = source.globeActive === true;
  const cylinder = source.cylinderActive === true;
  return {
    radius: wallRadius(globe, cylinder, source.globeRadius, source.cylinderRadius, source.faceDistance),
    halfHeight: wallHalfHeight(globe, source.globeRadius, source.faceHeight)
  };
}

// Footprint kind of the tank every consumer shares (water sheet, bubbles,
// school): the drum, the ball and the point star bound a circle; Polygon and
// the folded Star keep the N-gon half-planes. The point star's outline is a
// 2N star, so the polar sheet uses the disc inscribed in it (touching the
// notches, inside at every azimuth): a regular N-gon at the same apothem
// reaches its circumradius past the notches by up to 206 px on a 1600 px
// face.
function footprintDisc(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  return source.globeActive === true || source.cylinderActive === true || source.starPointPanels === true;
}

// Whole-solid gate for the interior and the caps: a mounted drum or sphere
// always encloses, and Polygon/Star need 3+ faces (the flat sheet and the
// 1-2 desktop star stay open). Cube.qml binds volumeClosed to this.
function volumeClosed(cylinderActive, globeActive, faceCount) {
  if (cylinderActive === true || globeActive === true) {
    return true;
  }
  return num(faceCount, 0) >= 3;
}

