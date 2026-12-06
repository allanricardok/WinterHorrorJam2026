========================================================================
THANK YOU FOR DOWNLOADING!
* Rate this pack (it takes 3 clicks and helps a lot):
  https://willosuna.itch.io/psx-skyboxes-lite/rate
* Follow Willosuna for free updates and new packs:
  https://willosuna.itch.io
* Every Willosuna pack + all future packs in one download:
  https://willosuna.itch.io/willosuna-all-in-one
========================================================================

PSX Horror Skyboxes Lite
========================

6 horror and night skyboxes for retro, PS1-style and modern 3D games. Every
sky comes as a 2048 x 1024 equirectangular panorama and as a 6-face cubemap
(512 px faces), each in a clean and a PSX look.

NEW IN v2
  2 more skies: graveyard stars (with a graveyard silhouette) and zombie
  gray day. The full pack grew to 88 skies.

WHAT'S INSIDE
  6 skies: night clear, blood moon, storm with lightning, aurora,
    graveyard stars and zombie gray day (three with a horizon silhouette)
  6 clean panoramas + 6 PSX panoramas + 6 native 512 x 256 PSX panoramas
  6 clean cubemaps + 6 PSX cubemaps, as 6 separate faces and a 6 x 1 strip

FOLDERS
  willosuna_skies/<sky>/<sky>_panorama.png            2048 x 1024
  willosuna_skies/<sky>/<sky>_panorama_psx.png        PS1 look, 2048 x 1024
  willosuna_skies/<sky>/<sky>_panorama_psx_512.png    PS1 look, native size
  willosuna_skies/<sky>/<sky>_cube/<face>.png         px nx py ny pz nz
  willosuna_skies/<sky>/<sky>_cube_strip.png          the 6 faces in a row
  (the same with _psx for the PS1 look)
  willosuna_skies/manifest.json

SEAMLESS
  Panoramas wrap around with no seam (checked by code). Cubemap faces are
  sampled from the same panorama, so the edges match.

GODOT 4
  WorldEnvironment > Environment > Background: Sky > Sky Material:
  PanoramaSkyMaterial > Panorama = *_panorama.png (turn Filter off for the
  PSX look).

UNITY
  Panorama: Texture Shape 2D, Wrap Mode Repeat, use the Skybox/Panoramic
  shader. Cubemap: import a face set with the Skybox/6 Sided shader
  (px = Left/Right per your axes, see manifest.json).

UNREAL, BLENDER, GAMEMAKER...
  Any engine that accepts an equirectangular HDRI-style image or 6 faces.

THE FULL PACK
  PSX Horror Skyboxes: 88 skies, clean + PSX, panoramas + cubemaps,
  a Godot 4 demo and a ready Godot Sky resource for every sky.
  https://willosuna.itch.io/psx-skyboxes

LICENSE
  Free for commercial use, royalty free, no attribution required. Reselling or
  redistributing the image files as a skybox pack is not permitted. Full
  terms in LICENSE.txt
