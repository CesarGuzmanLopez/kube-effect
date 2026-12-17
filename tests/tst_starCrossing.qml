/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Hard invariant: DESKTOPS NEVER CROSS, at any count and in either layout.
// Every pair of panels is tested with a separating-axis test on real
// triangles from the shipped placement: the folded ring shares only the
// corner border with its neighbour and the point panels share only the inner
// vertical edge, so each desktop owns its sector.
TestCase {
  name: "StarCrossing"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  // Fixed shrink (0.2 % of the triangle) that turns "shares a border" into a
  // measurable gap; a real overlap is orders of magnitude larger.
  readonly property real shrinkRatio: 0.002

  function rotY(p, deg) {
    const a = deg * Math.PI / 180;
    const c = Math.cos(a);
    const s = Math.sin(a);
    return { x: p.x * c + p.z * s, y: p.y, z: -p.x * s + p.z * c };
  }

  // Same placement as Cube/CubeFace: node at `radius` along `azimuthDeg`.
  function place(p, azimuthDeg, radius) {
    return rotY({ x: p.x, y: p.y, z: p.z + radius }, azimuthDeg);
  }

  // Panel triangles exactly as the scene draws them.
  function panelSurfaces(n, depth, gap) {
    const surfaces = [];
    if (Star.starFolded(n)) {
      const tent = Star.starTentDegrees(faceWidth, n, Constants.STAR_TENT_DEG);
      const ring = Star.starRingRadius(faceWidth, n, tent, gap);
      const geo = Star.starPanelGeometry(faceWidth, faceHeight, tent);
      for (let i = 0; i < n; ++i) {
        const tris = [];
        for (let t = 0; t < geo.indexes.length; t += 3) {
          tris.push({
            a: place(geo.positions[geo.indexes[t]], (360 * i) / n, ring),
            b: place(geo.positions[geo.indexes[t + 1]], (360 * i) / n, ring),
            c: place(geo.positions[geo.indexes[t + 2]], (360 * i) / n, ring)
          });
        }
        surfaces.push({ tris: tris });
      }
      return surfaces;
    }
    // Point branch: ONE desktop folded over each star point. The node rides
    // the crease (outer point) and the two halves end on the inner notches.
    const outer = Star.starPointOuterRadius(faceWidth, n, depth, gap);
    const point = Star.starPointAngle(faceWidth, n, depth, gap);
    const geo = Star.starPointPanelGeometry(faceWidth, faceHeight, point);
    for (let i = 0; i < n; ++i) {
      const tris = [];
      for (let t = 0; t < geo.indexes.length; t += 3) {
        tris.push({
          a: place(geo.positions[geo.indexes[t]], (360 * i) / n, outer),
          b: place(geo.positions[geo.indexes[t + 1]], (360 * i) / n, outer),
          c: place(geo.positions[geo.indexes[t + 2]], (360 * i) / n, outer)
        });
      }
      surfaces.push({ tris: tris });
    }
    return surfaces;
  }

  // --- vector helpers -------------------------------------------------
  function sub(p, q) {
    return { x: p.x - q.x, y: p.y - q.y, z: p.z - q.z };
  }

  function cross(p, q) {
    return {
      x: p.y * q.z - p.z * q.y,
      y: p.z * q.x - p.x * q.z,
      z: p.x * q.y - p.y * q.x
    };
  }

  function dot(p, q) {
    return p.x * q.x + p.y * q.y + p.z * q.z;
  }

  function norm(p) {
    return Math.hypot(p.x, p.y, p.z);
  }

  function edges(t) {
    return [[t.a, t.b], [t.b, t.c], [t.c, t.a]];
  }

  function project(t, axis) {
    let min = Infinity;
    let max = -Infinity;
    for (const p of [t.a, t.b, t.c]) {
      const d = dot(p, axis);
      min = Math.min(min, d);
      max = Math.max(max, d);
    }
    return [min, max];
  }

  // Separating-axis test for two closed triangles (touching counts as
  // overlap).
  function trianglesOverlap(t1, t2) {
    const eps = 1e-6;
    const axes = [];
    const n1 = cross(sub(t1.b, t1.a), sub(t1.c, t1.a));
    const n2 = cross(sub(t2.b, t2.a), sub(t2.c, t2.a));
    if (norm(n1) > eps) {
      axes.push({ x: n1.x / norm(n1), y: n1.y / norm(n1), z: n1.z / norm(n1) });
    }
    if (norm(n2) > eps) {
      axes.push({ x: n2.x / norm(n2), y: n2.y / norm(n2), z: n2.z / norm(n2) });
    }
    for (const e1 of edges(t1)) {
      for (const e2 of edges(t2)) {
        const axis = cross(sub(e1[1], e1[0]), sub(e2[1], e2[0]));
        const length = norm(axis);
        if (length > eps) {
          axes.push({ x: axis.x / length, y: axis.y / length, z: axis.z / length });
        }
      }
    }
    // Coplanar triangles only separate along in-plane edge normals: the
    // cross products above all collapse onto the shared plane normal there.
    for (const t of [t1, t2]) {
      for (const e of edges(t)) {
        const axis = cross(sub(e[1], e[0]), n1);
        const length = norm(axis);
        if (length > eps) {
          axes.push({ x: axis.x / length, y: axis.y / length, z: axis.z / length });
        }
      }
    }
    for (const axis of axes) {
      const [aMin, aMax] = project(t1, axis);
      const [bMin, bMax] = project(t2, axis);
      if (aMax < bMin - eps || bMax < aMin - eps) {
        return false;
      }
    }
    return true;
  }

  // Pull every vertex towards the centroid: two triangles that only share a
  // border separate, a real overlap survives.
  function shrink(t) {
    const cx = (t.a.x + t.b.x + t.c.x) / 3;
    const cy = (t.a.y + t.b.y + t.c.y) / 3;
    const cz = (t.a.z + t.b.z + t.c.z) / 3;
    const k = 1 - shrinkRatio;
    const pull = p => ({ x: cx + (p.x - cx) * k, y: cy + (p.y - cy) * k, z: cz + (p.z - cz) * k });
    return { a: pull(t.a), b: pull(t.b), c: pull(t.c) };
  }

  // Sampled distance between two separated triangles (edges carry the
  // minimum for convex sets); shared vertices answer exactly 0.
  function sampledDistance(t1, t2, samples) {
    const points = t => {
      const out = [];
      for (const [p, q] of edges(t)) {
        for (let s = 0; s <= samples; ++s) {
          const k = s / samples;
          out.push({ x: p.x + (q.x - p.x) * k, y: p.y + (q.y - p.y) * k, z: p.z + (q.z - p.z) * k });
        }
      }
      return out;
    };
    const left = points(t1);
    const right = points(t2);
    let min = Infinity;
    for (const p of left) {
      for (const q of right) {
        min = Math.min(min, Math.hypot(p.x - q.x, p.y - q.y, p.z - q.z));
      }
    }
    return min;
  }

  function surfaceDistance(s1, s2, samples) {
    let min = Infinity;
    for (const t1 of s1.tris) {
      for (const t2 of s2.tris) {
        min = Math.min(min, sampledDistance(t1, t2, samples));
      }
    }
    return min;
  }

  // Adjacent panels share one border by construction: the folded ring its
  // corner edge, the point branch the inner vertical edge.
  function adjacentPanels(n, i, j) {
    return j === i + 1 || (i === 0 && j === n - 1);
  }

  function test_self_catches_a_real_crossing() {
    const base = { a: { x: 0, y: 0, z: 0 }, b: { x: 100, y: 0, z: 0 }, c: { x: 0, y: 100, z: 0 } };
    const near = { a: { x: 10, y: 10, z: 0 }, b: { x: 90, y: 10, z: 0 }, c: { x: 10, y: 90, z: 0 } };
    const far = { a: { x: 200, y: 0, z: 0 }, b: { x: 300, y: 0, z: 0 }, c: { x: 200, y: 100, z: 0 } };
    const shared = { a: { x: 0, y: 0, z: 0 }, b: { x: 100, y: 0, z: 0 }, c: { x: 0, y: -100, z: 0 } };
    verify(trianglesOverlap(base, near));
    verify(!trianglesOverlap(base, far));
    // Sharing an edge counts as overlap, but not after the shrink: that is
    // the "shares only the border" contract every adjacency uses.
    verify(trianglesOverlap(base, shared));
    verify(!trianglesOverlap(shrink(base), shrink(shared)));
    // A triangle crossing another (one vertex inside) is caught.
    const pierced = { a: { x: 10, y: 10, z: 0 }, b: { x: -20, y: 10, z: 0 }, c: { x: 10, y: -20, z: 0 } };
    verify(trianglesOverlap(base, pierced));
  }

  function test_panels_never_cross() {
    for (const n of [3, 4, 5, 6, 7, 8, 10]) {
      const panels = panelSurfaces(n, Constants.DEFAULT_STAR_POINT_DEPTH);
      compare(panels.length, n);
      let closest = Infinity;
      for (let i = 0; i < n; ++i) {
        for (let j = i + 1; j < n; ++j) {
          const adjacent = adjacentPanels(n, i, j);
          for (const t1 of panels[i].tris) {
            for (const t2 of panels[j].tris) {
              if (adjacent) {
                verify(!trianglesOverlap(shrink(t1), shrink(t2)), "panels overlap N=" + n + " " + i + "/" + j);
              } else {
                verify(!trianglesOverlap(t1, t2), "panels cross N=" + n + " " + i + "/" + j);
                closest = Math.min(closest, sampledDistance(t1, t2, 24));
              }
            }
          }
          if (adjacent) {
            // Adjacent panels share one border: touching, never apart.
            // Qt.vector3d is float32, so the border agrees to ~5e-6.
            verify(surfaceDistance(panels[i], panels[j], 16) < 1e-2, "adjacent gap N=" + n + " " + i + "/" + j);
          }
        }
      }
      if (closest < Infinity) {
        verify(closest > 1, "non-adjacent panels too close N=" + n + " d=" + closest);
      }
      console.log("crossing star N=" + n + " layout=" + Star.starLayout(n) + " panels: min pair distance=" + (closest < Infinity ? closest.toFixed(2) : "n/a") + " px");
    }
  }

  // The point-star interior wall is the EXACT closest approach of the axis to
  // a panel segment; the tank lives STAR_WALL_MARGIN inside it.
  function test_point_wall_matches_the_sampled_panels() {
    for (const n of [6, 8, 10]) {
      for (const depth of [40, 70, 95]) {
        const wall = Star.starPointWallRadius(faceWidth, n, depth);
        verify(wall > 0, "wall positive N=" + n);
        const panels = panelSurfaces(n, depth);
        const samples = 512;
        let sampled = Infinity;
        for (const surface of panels) {
          for (const t of surface.tris) {
            for (const [p, q] of edges(t)) {
              for (let s = 0; s <= samples; ++s) {
                const k = s / samples;
                const x = p.x + (q.x - p.x) * k;
                const z = p.z + (q.z - p.z) * k;
                sampled = Math.min(sampled, Math.hypot(x, z));
              }
            }
          }
        }
        // Sampling error on the 800 px panel half is far below a tenth of a
        // pixel.
        verify(Math.abs(sampled - wall) < 0.1, "wall off the panels N=" + n + " depth=" + depth + " wall=" + wall.toFixed(3) + " sampled=" + sampled.toFixed(3));
        const tank = Wall.starTankRadius(wall);
        verify(tank < sampled, "tank must stay inside the panels N=" + n + " depth=" + depth);
        console.log("crossing star N=" + n + " k=" + depth + " wall=" + wall.toFixed(2) + " px (tank " + tank.toFixed(2) + ", sampled " + sampled.toFixed(2) + ")");
      }
    }
  }

  // StarPointDepth moves only the cut: the outline grows or shrinks around
  // the same angular sector, so no depth can make two panels touch.
  function test_point_depths_never_cross() {
    // The factory depth (70) runs in test_panels_never_cross: here only the
    // two ends of the range move.
    for (const n of [6, 8, 10]) {
      for (const depth of [40, 95]) {
        const panels = panelSurfaces(n, depth);
        compare(panels.length, n);
        for (let i = 0; i < n; ++i) {
          for (let j = i + 1; j < n; ++j) {
            const adjacent = adjacentPanels(n, i, j);
            for (const t1 of panels[i].tris) {
              for (const t2 of panels[j].tris) {
                if (adjacent) {
                  verify(!trianglesOverlap(shrink(t1), shrink(t2)), "panels overlap N=" + n + " depth=" + depth + " " + i + "/" + j);
                } else {
                  verify(!trianglesOverlap(t1, t2), "panels cross N=" + n + " depth=" + depth + " " + i + "/" + j);
                }
              }
            }
          }
        }
      }
    }
  }

  // The gap never lets a desktop cross another: it only pushes the panels
  // apart along the same ring, so every pair stays separated (adjacent ones
  // by the gap itself, thicker than the SAT epsilon).
  function test_gap_keeps_the_panels_apart() {
    for (const n of [3, 4, 5, 6, 7, 8, 10]) {
      for (const gap of [80, 200]) {
        const panels = panelSurfaces(n, Constants.DEFAULT_STAR_POINT_DEPTH, gap);
        compare(panels.length, n);
        for (let i = 0; i < n; ++i) {
          for (let j = i + 1; j < n; ++j) {
            const adjacent = adjacentPanels(n, i, j);
            for (const t1 of panels[i].tris) {
              for (const t2 of panels[j].tris) {
                verify(!trianglesOverlap(t1, t2), "panels cross N=" + n + " g=" + gap + " " + i + "/" + j);
              }
            }
            if (adjacent) {
              // Adjacent panels are now APART by the gap (the point branch
              // shortens the visible slit to g*cos(point/2)).
              const apart = surfaceDistance(panels[i], panels[j], 6);
              verify(apart > 0.4 * gap, "gap closed N=" + n + " g=" + gap + " " + i + "/" + j + " d=" + apart);
              verify(apart <= gap + 0.5, "gap wider than asked N=" + n + " g=" + gap + " d=" + apart);
            }
          }
        }
      }
    }
  }
}
