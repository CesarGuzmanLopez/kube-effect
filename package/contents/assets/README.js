/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

/*
    Asset layout (paths relative to package/contents/):
    - models/: the three ModelExample selector choices (melatonin,
      clownfish, fox), consumed through EXAMPLE_PATHS in
      domain/common/constants/interior.js.
    - assets/aquarium/: the Atlantis school (FISH_POOL in
      domain/aquarium/atlantisConstants.js), the seabed flora, rocks
      and corals (GRASS_PATHS / ROCK_PATHS / CORAL_PATHS in
      domain/aquarium/atlantisFlora.js) and the bubble-1.png sprite
      (views/aquarium/AtlantisBubbles.qml).
    - assets/christmas/: the snow-globe props, flat, consumed through
      XMAS_DIR / CHRISTMAS_PROPS in
      domain/christmas/christmasConstants.js.
    - backgrounds/: the factory 360 panorama (default-360.exr, Poly Haven
      CC0; default-360.ktx is the pre-baked IBL cubemap for the SkyBox)
      CC0; the .jpg is its preview) and the shared texture sprites: fish
      (views/aquarium/AquariumSpriteSet.qml), snow ground and flake
      (domain/christmas/christmasConstants.js, snowfall.js), sand
      (views/aquarium/AtlantisSeabed.qml) and water surface/sparkle
      (views/aquarium/AtlantisWater.qml).
*/
