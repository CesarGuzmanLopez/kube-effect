/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../background"

// qmllint disable unqualified

// One closing cap: the shared flat CapMesh painted with colour, gradient
// (HullGradient) or a local image. The content is a plain 2D Item grabbed
// as Texture.sourceItem (no shaders).

// Material contract: NoLighting (flat UI surface); NoCulling (the bottom
// cap is the same mesh turned 180 deg about Z); Mask at opacity >= 0.99:
// kept fragments write depth, no far cap over a near face; else Blend.

// Never Opaque: it paints the texture's alpha holes black. alphaCutoff is
// pinned at 0.5 so a Qt default change cannot move the hard edge. A broken
// image falls back to color1 with one warning through CapsPair.
Model {
  id: cap

  // Shared geometry from CapsPair.capMesh; null (no QtQuick3D.Helpers or
  // loader not ready) must not render.
  property Geometry mesh: null
  // Content already resolved by CapsPair through core.js, so an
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
  // Edge of the square grabbed as the texture; UVs map it onto the cap's
  // bounding square, centred (u = 0.5 + x/(2r)). Grabbed once per change,
  // not per frame; 512 stays readable close-up at little cost.
  property int surfaceSize: 512

  // CapsPair turns these into ONE console.warn per cap: a broken image on
  // this cap never spams, and it never silences the other cap's own warn.
  signal imageUnavailable(string reason)

  readonly property bool imageUsable: cap.imageSource.length > 0 && capImage.status === Image.Ready
  readonly property bool paintColor: cap.content === Constants.CapTopContent.Color || (cap.content === Constants.CapTopContent.Image && !cap.imageUsable)
  readonly property bool paintImage: cap.content === Constants.CapTopContent.Image && cap.imageUsable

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
            visible: cap.paintColor
            color: cap.color1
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
  // checked on the content switch too. callLater lets the content and
  // source bindings finish their pass before the handler reads them.
  function checkAbsent() {
    if (cap.content === Constants.CapTopContent.Image && cap.imageSource.length === 0) {
      cap.imageUnavailable("no cap image configured");
    }
  }
  onContentChanged: Qt.callLater(cap.checkAbsent)
  onImageSourceChanged: Qt.callLater(cap.checkAbsent)
}
