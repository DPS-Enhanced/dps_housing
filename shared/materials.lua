-- What a wall or a floor can be made of. The pictures are in the texture dictionary
-- qs_mlo_textures, streamed by dps_housing_props. A material's id is the picture's name without
-- the "qs_" in front. The bumps of a material are in a second picture, with "_n" at the end.

DpsMaterials = {
    { group = 'Brick', on = 'wall', items = {
        { 'brick_umber', 'Umber brick' }, { 'brick_charcoal', 'Charcoal brick' }, { 'brick_rustic', 'Rustic brick' },
        { 'brick_cream', 'Cream brick' }, { 'brick_red', 'Red brick' }, { 'brick_london', 'London brick' },
        { 'brick_white', 'Whitewashed brick' }, { 'brick_grey', 'Grey brick' }, { 'brick_glazed', 'Glazed brick' },
        { 'brick_sand', 'Sand brick' }, { 'brick_stack', 'Stacked brick' }, { 'brick_soot', 'Sooted brick' },
    } },
    { group = 'Paint and plaster', on = 'wall', items = {
        { 'plaster_white', 'White plaster' }, { 'plaster_cream', 'Cream plaster' }, { 'plaster_taupe', 'Taupe plaster' },
        { 'plaster_grey', 'Grey plaster' }, { 'plaster_sage', 'Sage' }, { 'plaster_blue', 'Powder blue' },
        { 'plaster_charcoal', 'Charcoal' }, { 'plaster_stucco', 'Stucco' }, { 'plaster_venetian', 'Venetian plaster' },
        { 'plaster_drywall', 'Bare drywall' }, { 'paint_red', 'Deep red' }, { 'paint_black', 'Matte black' },
    } },
    { group = 'Panels and wallpaper', on = 'wall', items = {
        { 'panel_slat', 'Slat panel' }, { 'panel_perf', 'Perforated board' }, { 'panel_wainscot', 'Wainscot' },
        { 'panel_stripe', 'Striped wallpaper' }, { 'panel_trellis', 'Trellis wallpaper' }, { 'panel_dark_slat', 'Dark slat panel' },
    } },
    { group = 'Stone', on = 'wall', items = {
        { 'granite_moss', 'Moss granite' }, { 'paver_slate', 'Slate paver' }, { 'stone_sand', 'Sandstone', flat = true },
        { 'stone_cobble', 'Cobblestone' }, { 'stone_rubble', 'Rubble' }, { 'stone_ashlar', 'Stone block' },
        { 'stone_flag', 'Flagstone' }, { 'stone_granite_grey', 'Grey granite' }, { 'stone_granite_black', 'Black granite' },
        { 'stone_marble_white', 'White marble' }, { 'stone_slate_dark', 'Dark slate' },
    } },
    { group = 'Concrete', on = 'wall', items = {
        { 'concrete_sand', 'Sand concrete' }, { 'concrete_smooth', 'Smooth concrete' }, { 'concrete_rough', 'Rough concrete' },
        { 'concrete_board', 'Board formed concrete' }, { 'concrete_panel', 'Concrete panel' }, { 'concrete_cracked', 'Cracked concrete' },
        { 'concrete_stained', 'Stained concrete' }, { 'concrete_polished', 'Polished concrete' }, { 'concrete_asphalt', 'Asphalt' },
    } },
    { group = 'Glass', on = 'wall', items = {
        { 'glass_clear', 'Clear glass' }, { 'glass_tinted', 'Tinted glass' }, { 'glass_blue', 'Blue glass' },
        { 'glass_green', 'Green glass' }, { 'glass_frosted', 'Frosted glass' }, { 'glass_reeded', 'Reeded glass' },
        { 'glass_wired', 'Wired glass' }, { 'glass_dirty', 'Dirty glass' },
    } },
    { group = 'Tile', on = 'floor', items = {
        { 'tile_sage_mix', 'Sage tile' }, { 'tile_mosaic', 'Grey mosaic' }, { 'tile_onyx', 'Onyx tile' },
        { 'tile_subway_white', 'White subway tile' }, { 'tile_subway_green', 'Green subway tile' }, { 'tile_checker', 'Checker tile' },
        { 'tile_terrazzo', 'Terrazzo' }, { 'tile_hex_white', 'White hex tile' }, { 'tile_penny', 'Penny tile' },
        { 'tile_quarry', 'Quarry tile' }, { 'tile_slate_floor', 'Slate tile' }, { 'tile_marble_floor', 'Marble tile' },
        { 'tile_mosaic_blue', 'Blue mosaic' },
    } },
    { group = 'Wood', on = 'floor', items = {
        { 'wood_oak', 'Oak plank' }, { 'wood_veneer', 'Honey veneer' }, { 'wood_slat_dark', 'Dark slat wood' },
        { 'wood_walnut', 'Walnut plank' }, { 'wood_pine', 'Pine plank' }, { 'wood_ash_grey', 'Grey ash' },
        { 'wood_barn', 'Weathered barn wood' }, { 'wood_white', 'Painted boards' }, { 'wood_teak_deck', 'Teak deck' },
        { 'wood_chevron', 'Chevron parquet' }, { 'wood_basket', 'Basketweave parquet' },
    } },
    { group = 'Carpet and cloth', on = 'floor', items = {
        { 'fabric_carpet_grey', 'Grey carpet' }, { 'fabric_carpet_red', 'Red carpet' }, { 'fabric_carpet_blue', 'Blue carpet' },
        { 'fabric_rug', 'Striped rug' }, { 'fabric_canvas', 'Canvas' }, { 'fabric_leather_brown', 'Brown leather' },
        { 'fabric_leather_black', 'Black leather' }, { 'fabric_felt', 'Green felt' },
    } },
    { group = 'Metal', on = 'floor', items = {
        { 'metal_brushed', 'Brushed steel' }, { 'metal_dark', 'Dark steel' }, { 'metal_galv', 'Galvanised sheet' },
        { 'metal_corrugated', 'Corrugated sheet' }, { 'metal_plate', 'Chequer plate' }, { 'metal_riveted', 'Riveted panel' },
        { 'metal_mesh', 'Metal mesh' }, { 'metal_rust', 'Rusted steel' }, { 'metal_copper', 'Copper' },
        { 'metal_brass', 'Brass' }, { 'metal_paint_white', 'White steel' }, { 'metal_paint_blue', 'Blue steel' },
    } },
}

-- Material id -> { label, flat, on }. Flat means it has no second picture for the bumps.
DpsMaterialById = {}
for _, g in ipairs(DpsMaterials) do
    for _, m in ipairs(g.items) do DpsMaterialById[m[1]] = { label = m[2], flat = m.flat, on = g.on } end
end
