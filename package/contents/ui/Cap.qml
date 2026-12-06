/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick3D

import "constants.js" as Constants

// One closing cap of the solid: the shared flat CapMesh painted with solid
// colour, gradient (reused HullGradient), local image or the Arrow
// orientation marker, and its own transparency.
// Material contract: NoLighting (a flat UI surface); NoCulling
// (the bottom cap is the SAME mesh turned 180 deg about Z, culling would
// delete it); alphaMode Mask at opacityValue >= 0.99 — kept fragments
// WRITE DEPTH, so no sort tie can paint a far cap over a near face — vs
// Blend while translucent, sorted back-to-front by the node centroids at
// y = +/- faceHeight/2. Never Opaque: it paints the texture's alpha holes
// BLACK. alphaCutoff is pinned at 0.5 so a Qt default change cannot move
// the hard edge.
// The content is a plain 2D Item grabbed as Texture.sourceItem (no
// shaders). A broken/absent image or a missing QtQuick.Shapes falls back
// to color1 with ONE warning through CapsPair (imageUnavailable /
// surfaceDegraded).
Model {
  id: cap

  // Shared geometry from CapsPair.capMesh; null (no QtQuick3D.Helpers or
  // loader not ready) must not render.
  property Geometry mesh: null
  // Content already resolved by CapsPair through constants.js, so an
  // unvalidated kwinrc value never reaches the paint.
  property int content: Constants.CapTopContent.Color
  property color color1: "#1b3fd8"
  property color color2: "#0a1a5e"
  property int gradientType: Constants.CapTopGradientType.LinearVertical
  property int gradientStop: 50
  property string imageSource: ""
  property int imageFit: Constants.CapTopImageFit.Cover
  // Material opacity in 0..1 (Constants.capOpacity of the Int 0..100 key).
  property real opacityValue: 0.8
  // Edge of the square surface grabbed as the texture; the mesh UVs map
  // it onto the cap's bounding square, centred (u = 0.5 + x/(2r)). Static
  // content: grabbed once per change, not per frame; 512 keeps a close-up
  // cap readable without taxing the compositor.
  property int surfaceSize: 512

  // CapsPair turns these into ONE console.warn per cap: a broken image on
  // this cap never spams, and it never silences the other cap's own warn.
  signal imageUnavailable(string reason)
  signal surfaceDegraded(string reason)

  readonly property bool imageUsable: cap.imageSource.length > 0 && capImage.status === Image.Ready
  readonly property bool paintColor: cap.content === Constants.CapTopContent.Color || (cap.content === Constants.CapTopContent.Image && !cap.imageUsable)
  readonly property bool paintImage: cap.content === Constants.CapTopContent.Image && cap.imageUsable
  // Arrow (the KConfigXT schema default); its Loader's Error state falls
  // back to the plain colour Rectangle.
  readonly property bool paintArrow: cap.content === Constants.CapTopContent.Arrow

  source: cap.mesh === null ? "#Rectangle" : ""
  geometry: cap.mesh
  materials: [
    PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      alphaMode: cap.opacityValue >= 0.99 ? PrincipledMaterial.Mask : PrincipledMaterial.Blend
      alphaCutoff: 0.5
      opacity: cap.opacityValue
      baseColorMap: Texture {
        // The colour shows through whenever the image is not ready, so a
        // broken source degrades to color1 without a flash.
        sourceItem: Item {
          width: cap.surfaceSize
          height: cap.surfaceSize

          Rectangle {
            anchors.fill: parent
            // Also the Arrow fallback when CapArrow.qml cannot load
            // (no QtQuick.Shapes).
            visible: cap.paintColor || (cap.paintArrow && arrowLoader.status === Loader.Error)
            color: cap.color1
          }

          Loader {
            id: arrowLoader
            anchors.fill: parent
            visible: cap.paintArrow && status === Loader.Ready
            // CapArrow.qml is the ONLY cap file importing QtQuick.Shapes
            // (isolation): without the module only this Loader
            // errors and the colour Rectangle holds.
            active: cap.paintArrow
            source: "CapArrow.qml"
            onStatusChanged: {
              if (status === Loader.Error) {
                cap.surfaceDegraded("QtQuick.Shapes unavailable; the cap marker cannot paint");
              }
            }
            onLoaded: {
              item.color1 = Qt.binding(() => cap.color1); // qmllint disable missing-property
            }
          }

          HullGradient {
            anchors.fill: parent
            visible: cap.content === Constants.CapTopContent.Gradient
            firstColor: cap.color1
            secondColor: cap.color2
            // Rotation stays at HullGradient's default Fixed: the cap turns
            // with the solid. CapTopGradientType mirrors BackgroundGradientType;
            // Radial resolves through HullGradient's own optional-Shapes Loader.
            gradientType: cap.gradientType
            gradientStop: cap.gradientStop
          }

          Image {
            id: capImage
            anchors.fill: parent
            visible: cap.paintImage
            source: cap.content === Constants.CapTopContent.Image ? cap.imageSource : ""
            fillMode: cap.imageFit === Constants.CapTopImageFit.Contain ? Image.PreserveAspectFit : (cap.imageFit === Constants.CapTopImageFit.Stretch ? Image.Stretch : Image.PreserveAspectCrop)
            asynchronous: true
            onStatusChanged: {
              if (status === Image.Error && cap.content === Constants.CapTopContent.Image) {
                cap.imageUnavailable("cap image failed to load: " + cap.imageSource);
              }
            }
          }
        }
      }
    }
  ]

  // An empty source stays Image.Null (never Error), so the absent case is
  // checked on the content switch too. callLater defers it: content and
  // source bindings update in the SAME pass, and the handler must see the
  // rebound source, not the stale empty one.
  function checkAbsent() {
    if (cap.content === Constants.CapTopContent.Image && cap.imageSource.length === 0) {
      cap.imageUnavailable("no cap image configured");
    }
  }
  onContentChanged: Qt.callLater(cap.checkAbsent)
  onImageSourceChanged: Qt.callLater(cap.checkAbsent)
}
