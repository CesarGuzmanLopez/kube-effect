/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../background"

// qmllint disable unqualified

// One closing cap: the Caps-tab definition of ONE side painted on the shared
// mesh (colour, gradient through HullGradient, that side's local image or the
// hull background as opt-in continuity), deformed by the mesh's own UVs:
// planar on the flat lids, equirectangular on the globe. The content is a
// plain 2D Item grabbed as Texture.sourceItem (no shaders).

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
  property int content: Constants.DEFAULT_CAP_TOP_CONTENT
  property color color1: "#1b3fd8"
  property color color2: "#0a1a5e"
  property int gradientType: Constants.CapTopGradientType.LinearVertical
  property int gradientStop: 50
  property string imageSource: ""
  property int imageFit: Constants.CapTopImageFit.Cover
  // Background content (opt-in continuity): the hull's own source/colours,
  // wired by CapsPair. Never this side's image, and its absence paints the
  // colour.
  property bool spherical: false
  property bool north: true
  property real capHalf: 0
  property int backgroundMode: Constants.Background.Image
  property string backgroundImageSource: ""
  property bool backgroundEquirect: true
  property int backgroundFit: Constants.BackgroundImageFit.Cover
  property color backgroundColor1: "#1b3fd8"
  property color backgroundColor2: "#ff8a00"
  property int backgroundGradientType: Constants.BackgroundGradientType.LinearVertical
  property int backgroundGradientStop: 50
  // Material opacity in 0..1 (Constants.capOpacity of the Int 0..100 key).
  property real opacityValue: 0.6
  // ReflectHull: faint environment sheen from the scene light probe; off
  // keeps the exact NoLighting material and props.
  property bool reflectHull: false
  // Intrinsic picture sizes in SOURCE pixels, captured once before any clip:
  // an Image reports the CLIPPED size as its implicit size, so sourceClipRect
  // must never read that back.
  property int capImageWidth: 0
  property int capImageHeight: 0
  property int backgroundImageWidth: 0
  property int backgroundImageHeight: 0
  // Slice of ONE picture under this cap's UVs: the equirect polar band on the
  // globe, nothing on the flat lids (they map the whole picture).
  function pictureSlice(width, height) {
    return Constants.capImageSlice(width, height, cap.capHalf, cap.north, cap.spherical);
  }
  // Edge of the grabbed texture. The cap MESH owns the mapping: planar on the
  // flat lids (u = 0.5 + x/(2r), centred) and equirectangular on the globe
  // (u = longitude/2pi, v = ring -> pole). The grab matches that surface: a
  // square on the flat lids, a longitude x polar-band strip on the sphere.
  // Grabbed once per change; 512 stays readable close-up.
  property int surfaceSize: 512
  readonly property int surfaceWidth: cap.surfaceSize
  readonly property int surfaceHeight: cap.spherical ? Math.max(2, Math.round(cap.surfaceSize * cap.capHalf / (2 * Math.PI))) : cap.surfaceSize

  // CapsPair turns these into ONE console.warn per cap: a broken image on
  // this cap never spams, and it never silences the other cap's own warn.
  signal imageUnavailable(string reason)

  readonly property bool imageUsable: cap.imageSource.length > 0 && capImage.status === Image.Ready
  readonly property bool isBackground: cap.content === Constants.CapTopContent.Background
  // Panorama only wins on an equirect Image background; the flat caps scale
  // the picture whatever the mapping (documented in the Caps tab).
  readonly property string backgroundCapSource: cap.isBackground ? Constants.capBackgroundSource(cap.backgroundMode, cap.backgroundEquirect, cap.backgroundImageSource, cap.spherical) : ""
  readonly property bool backgroundImagePainted: cap.backgroundCapSource.length > 0 && backgroundImage.status === Image.Ready
  readonly property bool backgroundGradientPainted: cap.isBackground && cap.backgroundMode === Constants.Background.Gradient
  // Which layer paints, from THIS side's own values: an Image side with no
  // usable file falls back to its own colour, never the other cap or the hull.
  readonly property var paint: Constants.capPaint(cap.content, cap.imageUsable, cap.backgroundImagePainted, cap.backgroundGradientPainted)
  readonly property bool paintColor: cap.paint.color
  readonly property bool paintImage: cap.paint.image
  readonly property bool paintGradient: cap.paint.gradient

  source: cap.mesh === null ? "#Rectangle" : ""
  geometry: cap.mesh
  materials: [
    PrincipledMaterial {
      // ReflectHull on: fake environment specular (no RTT) through the light
      // probe; off keeps NoLighting untouched.
      lighting: cap.reflectHull ? PrincipledMaterial.FragmentLighting : PrincipledMaterial.NoLighting
      metalness: cap.reflectHull ? 0.08 : 0.0
      roughness: cap.reflectHull ? 0.35 : 0.5
      cullMode: Material.NoCulling
      alphaMode: cap.opacityValue >= 0.99 ? PrincipledMaterial.Mask : PrincipledMaterial.Blend
      alphaCutoff: 0.5
      opacity: cap.opacityValue
      baseColorMap: Texture {
        // The colour shows through whenever the image is not ready, so a
        // broken source degrades to color1 without a flash.
        sourceItem: Item {
          width: cap.surfaceWidth
          height: cap.surfaceHeight

          Rectangle {
            anchors.fill: parent
            visible: cap.paintColor
            // Background mode keeps the hull colour behind the picture until
            // it decodes (and for Video, which has no cap decoder).
            color: cap.isBackground ? cap.backgroundColor1 : cap.color1
          }

          HullGradient {
            anchors.fill: parent
            visible: cap.paintGradient
            // Background gradient reuses BackgroundColor/2 and its type;
            // Rotation stays at HullGradient's default Fixed: the cap turns
            // with the solid. CapTopGradientType mirrors BackgroundGradientType;
            // Radial resolves through HullGradient's own optional-Shapes Loader.
            firstColor: cap.backgroundGradientPainted ? cap.backgroundColor1 : cap.color1
            secondColor: cap.backgroundGradientPainted ? cap.backgroundColor2 : cap.color2
            gradientType: cap.backgroundGradientPainted ? cap.backgroundGradientType : cap.gradientType
            gradientStop: cap.backgroundGradientPainted ? cap.backgroundGradientStop : cap.gradientStop
          }

          Image {
            id: capImage
            anchors.fill: parent
            visible: cap.paintImage
            // Cleared while this cap draws nothing: a hidden side must not
            // decode its own image.
            source: cap.visible && cap.content === Constants.CapTopContent.Image ? cap.imageSource : ""
            // Globe: this side's own equirect polar band (the south mesh is
            // mirrored because it is turned 180 deg). Flat lids: the whole
            // picture under the planar UVs and its own fit.
            sourceClipRect: {
              if (cap.content !== Constants.CapTopContent.Image) {
                return Qt.rect(0, 0, 0, 0);
              }
              const slice = cap.pictureSlice(cap.capImageWidth, cap.capImageHeight);
              return Qt.rect(slice.x, slice.y, slice.width, slice.height);
            }
            onSourceChanged: {
              cap.capImageWidth = 0;
              cap.capImageHeight = 0;
            }
            mirror: cap.spherical && !cap.north
            mirrorVertically: cap.spherical && !cap.north
            fillMode: {
              if (cap.spherical) {
                return Image.Stretch;
              }
              switch (cap.imageFit) {
              case Constants.CapTopImageFit.Contain:
                return Image.PreserveAspectFit;
              case Constants.CapTopImageFit.Stretch:
                return Image.Stretch;
              default:
                return Image.PreserveAspectCrop;
              }
            }
            asynchronous: true
            onStatusChanged: {
              if (status === Image.Ready && cap.capImageWidth === 0) {
                cap.capImageWidth = capImage.sourceSize.width > 0 ? capImage.sourceSize.width : capImage.implicitWidth;
                cap.capImageHeight = capImage.sourceSize.height > 0 ? capImage.sourceSize.height : capImage.implicitHeight;
              }
              if (status === Image.Error && cap.content === Constants.CapTopContent.Image) {
                cap.imageUnavailable("cap image failed to load: " + cap.imageSource);
              }
            }
          }

          Image {
            id: backgroundImage
            anchors.fill: parent
            visible: cap.backgroundImagePainted
            // Cleared while this cap draws nothing: the panorama must not
            // decode for a cap whose side switch is off.
            source: cap.visible ? cap.backgroundCapSource : ""
            // Same slice rule as the side's own picture: the polar band on the
            // globe, nothing on the flat lids.
            sourceClipRect: {
              const slice = cap.pictureSlice(cap.backgroundImageWidth, cap.backgroundImageHeight);
              return Qt.rect(slice.x, slice.y, slice.width, slice.height);
            }
            onSourceChanged: {
              cap.backgroundImageWidth = 0;
              cap.backgroundImageHeight = 0;
            }
            onStatusChanged: {
              if (status === Image.Ready && cap.backgroundImageWidth === 0) {
                cap.backgroundImageWidth = backgroundImage.sourceSize.width > 0 ? backgroundImage.sourceSize.width : backgroundImage.implicitWidth;
                cap.backgroundImageHeight = backgroundImage.sourceSize.height > 0 ? backgroundImage.sourceSize.height : backgroundImage.implicitHeight;
              }
              if (status === Image.Error && cap.backgroundCapSource.length > 0) {
                cap.imageUnavailable("cap background image failed to load: " + cap.backgroundCapSource);
              }
            }
            // South mesh turned 180 deg about Z: mirror the slice on both axes.
            mirror: cap.spherical && !cap.north
            mirrorVertically: cap.spherical && !cap.north
            fillMode: {
              if (cap.spherical) {
                return Image.Stretch;
              }
              switch (cap.backgroundFit) {
              case Constants.BackgroundImageFit.Contain:
                return Image.PreserveAspectFit;
              case Constants.BackgroundImageFit.Stretch:
                return Image.Stretch;
              default:
                return Image.PreserveAspectCrop;
              }
            }
            asynchronous: true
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
