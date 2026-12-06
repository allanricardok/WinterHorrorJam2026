VOXEL WINTER & CHRISTMAS PACK  v1.2
====================================

70 voxel models (44 props, 14 buildings, 12 modular terrain tiles) + 32 sound effects
for cozy winter villages and Christmas scenes.

CONTENTS
--------
Models/VOX   70 x .vox  - MagicaVoxel source files (edit, recolor, re-export)
Models/OBJ   70 x .obj  - with .mtl, shared palette.png + palette_emission.png
Models/GLB   70 x .glb  - glTF binary, textures embedded, glowing parts use emission
Models/FBX   70 x .fbx  - FBX with embedded palette texture (Unity / Unreal friendly)
Audio/WAV    32 x .wav  - 44.1 kHz, 16-bit
Audio/OGG    32 x .ogg  - Ogg Vorbis, same sounds, smaller files
Previews     one PNG per model + overview sheet

TECHNICAL
---------
- Scale: props use 1 voxel = 0.1 m (10 cm); buildings and terrain tiles use 1 voxel = 0.25 m (25 cm).
  All models are exported in real-world metres, so they fit together without rescaling.
  Origin at the bottom centre of each model.
- Up axis: Y (OBJ, GLB, FBX). Front of each model faces -Z.
- One material, one shared 16x16 palette texture (the same file for every model). Set texture filtering to Point / Nearest
  so the colours stay crisp. Lights, flames and windows glow via the emission texture.
- Optimised meshes (greedy meshed): 88 to 2,560 triangles per prop.
- Loops (fireplace, wind, blizzard, Christmas market) are seamless.

ENGINE TIPS
-----------
Unity:   drag in the FBX files (or GLB via glTFast); set the palette texture to Point filter.
Godot:   drag the GLB files in; set the texture filter to Nearest.
Unreal:  import the FBX files (or GLB via Interchange).
Roblox:  import OBJ or GLB with the 3D Importer; upload the OGG files as audio.
Blender: File > Import > glTF 2.0 or Wavefront OBJ.

PROPS (44)
----------
Christmas: christmas_tree, christmas_tree_potted, gift_box_red, gift_box_green, gift_box_blue_tall,
gift_box_purple_flat, gift_stack, candy_cane, candy_cane_big, gingerbread_house, gingerbread_man,
stocking, wreath, bell, ornament_red, ornament_gold, star_topper, candle, advent_wreath, sleigh,
santa_sack, light_string
Winter village: winter_cabin, market_stall, fireplace, lamp_post, lantern, hot_cocoa_mug, bench_snowy,
signpost, fence_snowy, log_pile, pine_snowy, pine_snowy_tall, snowman, snowman_small, snowball_pile,
snow_pile, ice_block, ice_crystals, rock_snowy, igloo, sled, icicles

BUILDINGS (14)  - files start with building_
-----------------------------------------------
cottage_red, cottage_timber, house_large, townhouse_blue, townhouse_yellow, log_cabin, bakery, toy_shop,
inn, town_hall, barn, market_hut_ornaments, market_hut_sweets, market_hut_drinks
Windows, fairy lights and the clock glow via the emission texture. 5 to 16 m tall.

TERRAIN TILES (12)  - files start with terrain_
------------------------------------------------
4 m x 4 m modular tiles that snap together edge to edge: snow_flat, snow_dunes, path_straight,
path_corner, path_t, path_cross, path_end, plaza, plaza_edge, pond_center, pond_edge, pond_corner.
Rotate them in 90 degree steps to build streets and squares.

SOUNDS (32)
-----------
footstep_snow_1-4, snowball_throw_1-2, snowball_hit_1-2, sleigh_bells_jingle, sleigh_bells_shake,
gift_unwrap, gift_open_sparkle, present_collect, ice_crack, ice_shatter, icicle_snap, cabin_door_creak,
shop_door_bell, sled_slide, snow_shovel, snow_pack_hands, candle_light, cocoa_pour, ui_click_bell,
ui_confirm_jingle, level_up_christmas, magic_frost_sparkle, ho_ho_ho,
fireplace_crackle_loop, winter_wind_loop, blizzard_loop, christmas_market_loop

AI DISCLOSURE
-------------
The models were built procedurally from code written with AI assistance (Claude) and reviewed
and edited by hand. The sound effects were generated with ElevenLabs and post-processed
(trimmed, normalised, looped).

LICENSE
-------
See LICENSE.txt. In short: use them in any personal or commercial project, no credit needed.
Do not resell or redistribute the files themselves.
