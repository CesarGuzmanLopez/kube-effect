/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior source selection and warning gates: exactly one source paints
// (InteriorSource) and Off paints nothing. Raw kcfg values arrive from
// Interior.qml; resolvers stay in domain/.

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../../domain/aquarium/atlantisConstants.js" as Atlantis
import "../../scene/cube"

// qmllint: volume is the solid port and kcfg raw values are untyped.
// qmllint disable missing-property

QtObject {
  id: src

  required property VolumePort volume

  property var sourceRaw: null
  property var modelFile: null
  property var modelExampleRaw: null
  property var image: null
  property var objectRaw: null

  // --- Resolved: source selection (exactly one paints) ---
  // Indexes match the KCM combo order; inactive sources keep their values
  // stored.
  readonly property int sourceResolved: Constants.interiorSource(src.sourceRaw)
  // Example override: a picked example replaces the manual file; None
  // answers "". Paths are relative to contents/, resolved as "../../../" +
  // path.
  readonly property string examplePath: Constants.examplePath(Constants.modelExample(src.modelExampleRaw))
  readonly property string exampleSource: src.examplePath.length > 0 ? Qt.resolvedUrl("../../../" + src.examplePath) : ""
  readonly property string modelSource: src.exampleSource.length > 0 ? src.exampleSource : Constants.modelSource(src.modelFile)
  readonly property bool modelActive: src.sourceResolved === Constants.InteriorSource.Model && src.modelSource.length > 0
  // Volume gate: Atlantis paints only inside a closed solid; every child and
  // the swim clock gate on this flag (the mirror copy inherits it).
  readonly property bool atlantisActive: src.sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(src.volume.volumeClosed)
  // Christmas: the same closed-volume gate as the aquarium.
  readonly property bool christmasActive: src.sourceResolved === Constants.InteriorSource.Christmas && Atlantis.atlantisVolumeOk(src.volume.volumeClosed)
  // Heavy children (one loader per fish or plant) build only where they can
  // paint: Atlantis source, closed solid, visible screen.
  readonly property bool atlantisWarm: src.sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(src.volume.volumeClosed) && src.screenVisible
  readonly property string imageSource: Constants.interiorImageSource(src.image)
  readonly property bool imageActive: src.sourceResolved === Constants.InteriorSource.Image && src.imageSource.length > 0
  readonly property int preset: src.sourceResolved === Constants.InteriorSource.Shape ? Constants.interiorObject(src.objectRaw) : Constants.InteriorObject.Off
  readonly property bool presetActive: src.preset !== Constants.InteriorObject.Off
  readonly property bool interiorActive: src.modelActive || src.imageActive || src.presetActive || src.atlantisActive || src.christmasActive
  // Passed in by Interior (single owner of the derivation): the mirror
  // copy stays silent in the volume warn.
  property bool isMirrorCopy: false
  // Heavy children gate on the visible screen too (mirror copies inherit it).
  property bool screenVisible: true

  // Model source with nothing to paint: warn once per holder; the flag resets
  // when modelSource becomes non-empty.
  property bool emptyModelWarned: false
  function checkEmptyModelSource() {
    if (src.modelSource.length > 0) {
      src.emptyModelWarned = false;
      return;
    }
    if (src.sourceResolved === Constants.InteriorSource.Model && !src.emptyModelWarned) {
      src.emptyModelWarned = true;
      console.warn("kube-effect: interior source Model with no file and no example; nothing paints");
    }
  }
  onModelSourceChanged: src.checkEmptyModelSource()
  onSourceResolvedChanged: {
    src.checkEmptyModelSource();
    src.checkAtlantisVolume();
    src.checkImageSource();
  }
  onAtlantisActiveChanged: src.checkAtlantisVolume()
  // Volume warn: once per holder with no enclosed volume; the mirror copy
  // stays silent.
  property bool atlantisVolumeWarned: false
  function checkAtlantisVolume() {
    if (Atlantis.atlantisVolumeOk(src.volume.volumeClosed)) {
      src.atlantisVolumeWarned = false;
      return;
    }
    // faceCount 0 means the desktop model is still syncing.
    if (src.volume.faceCount < 1) {
      return;
    }
    if (src.sourceResolved === Constants.InteriorSource.Atlantis && !src.isMirrorCopy && !src.atlantisVolumeWarned) {
      src.atlantisVolumeWarned = true;
      console.warn("kube-effect: the interior needs a closed solid; the flat sheet (Polygon, 1-2 desktops) and the 1-2 desktop star paint nothing");
    }
  }
  // Image selected with no usable file: the cube stays empty.
  property bool imageEmptyWarned: false
  onImageSourceChanged: src.checkImageSource()
  function checkImageSource() {
    if (src.sourceResolved !== Constants.InteriorSource.Image || src.imageSource.length > 0) {
      src.imageEmptyWarned = false;
      return;
    }
    if (!src.imageEmptyWarned) {
      src.imageEmptyWarned = true;
      console.warn("kube-effect: InteriorSource=Image but InteriorImage is empty or not a local file; pick a PNG/JPG in the KCM (Interior -> 2D image)");
    }
  }

  function checkAll() {
    src.checkEmptyModelSource();
    src.checkAtlantisVolume();
    src.checkImageSource();
  }
}
