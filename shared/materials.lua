-- What a wall or a floor can be made of. The pictures are in the texture dictionary
-- qs_mlo_textures, streamed by dps_housing_props. A material's id is the picture's name without
-- the "qs_" in front. The bumps of a material are in a second picture, with "_n" at the end.
-- Third is its colour, the middle of the whole picture: the house builder's floor plan uses it.
-- "on" says what a group is meant for. Every material can go on both.

DpsMaterials = {
    { group = 'Paint and plaster', short = 'Paint', on = 'wall', items = {
        { 'plaster_white', 'White plaster', 'd8d4ce' }, { 'plaster_cream', 'Cream plaster', 'd8c9b3' }, { 'plaster_taupe', 'Taupe plaster', '9c8e78' },
        { 'plaster_grey', 'Grey plaster', '847d73' }, { 'plaster_sage', 'Sage', 'a4ad9c' }, { 'plaster_blue', 'Powder blue', '99abba' },
        { 'plaster_charcoal', 'Charcoal', '404348' }, { 'plaster_stucco', 'Stucco', 'c6bead' }, { 'plaster_venetian', 'Venetian plaster', 'c7b9a6' },
        { 'plaster_drywall', 'Bare drywall', 'c8c1ba' }, { 'paint_red', 'Deep red', '793134' }, { 'paint_black', 'Matte black', '222527' },
    } },
    { group = 'Panels and wallpaper', short = 'Panels', on = 'wall', items = {
        { 'panel_slat', 'Slat panel', '524129' }, { 'panel_perf', 'Perforated board', '9c8663' }, { 'panel_wainscot', 'Wainscot', 'cfcabe' },
        { 'panel_stripe', 'Striped wallpaper', 'bdaf97' }, { 'panel_trellis', 'Trellis wallpaper', '524931' }, { 'panel_dark_slat', 'Dark slat panel', '292421' },
    } },
    { group = 'Brick', short = 'Brick', on = 'wall', items = {
        { 'brick_umber', 'Umber brick', '4f4941' }, { 'brick_charcoal', 'Charcoal brick', '544938' }, { 'brick_rustic', 'Rustic brick', '807162' },
        { 'brick_cream', 'Cream brick', 'ad9c7b' }, { 'brick_red', 'Red brick', '915c47' }, { 'brick_london', 'London brick', '9c815f' },
        { 'brick_white', 'Whitewashed brick', 'cdbfb5' }, { 'brick_grey', 'Grey brick', '6f7171' }, { 'brick_glazed', 'Glazed brick', '4f7374' },
        { 'brick_sand', 'Sand brick', 'b6a084' }, { 'brick_stack', 'Stacked brick', '88634e' }, { 'brick_soot', 'Sooted brick', '4e453c' },
    } },
    { group = 'Stone', short = 'Stone', on = 'wall', items = {
        { 'granite_moss', 'Moss granite', '6d685e' }, { 'paver_slate', 'Slate paver', '67625a' }, { 'stone_sand', 'Sandstone', 'b19e79', flat = true },
        { 'stone_cobble', 'Cobblestone', '6e6b64' }, { 'stone_rubble', 'Rubble', '857d6f' }, { 'stone_ashlar', 'Stone block', '9f9685' },
        { 'stone_flag', 'Flagstone', '858784' }, { 'stone_granite_grey', 'Grey granite', '949494' }, { 'stone_granite_black', 'Black granite', '424442' },
        { 'stone_marble_white', 'White marble', 'dedcdb' }, { 'stone_slate_dark', 'Dark slate', '3c4146' },
    } },
    { group = 'Concrete', short = 'Concrete', on = 'wall', items = {
        { 'concrete_sand', 'Sand concrete', '947d6b' }, { 'concrete_smooth', 'Smooth concrete', '9a9893' }, { 'concrete_rough', 'Rough concrete', '8b8a86' },
        { 'concrete_board', 'Board formed concrete', '9d9b94' }, { 'concrete_panel', 'Concrete panel', '9e9d98' }, { 'concrete_cracked', 'Cracked concrete', '8c8b86' },
        { 'concrete_stained', 'Stained concrete', '838073' }, { 'concrete_polished', 'Polished concrete', 'a7a4a1' }, { 'concrete_asphalt', 'Asphalt', '474947' },
    } },
    { group = 'Glass', short = 'Glass', on = 'wall', items = {
        { 'glass_clear', 'Clear glass', '9fb7c8' }, { 'glass_tinted', 'Tinted glass', '4a5a63' }, { 'glass_blue', 'Blue glass', '5e93b8' },
        { 'glass_green', 'Green glass', '6f9e88' }, { 'glass_frosted', 'Frosted glass', 'd6d8de' }, { 'glass_reeded', 'Reeded glass', 'b8c9d1' },
        { 'glass_wired', 'Wired glass', '809090' }, { 'glass_dirty', 'Dirty glass', '848d88' },
    } },
    { group = 'Wood', short = 'Wood', on = 'floor', items = {
        { 'wood_oak', 'Oak plank', '9e8063' }, { 'wood_veneer', 'Honey veneer', 'a37d57' }, { 'wood_slat_dark', 'Dark slat wood', '412418' },
        { 'wood_walnut', 'Walnut plank', '614126' }, { 'wood_pine', 'Pine plank', 'd1b184' }, { 'wood_ash_grey', 'Grey ash', '847f77' },
        { 'wood_barn', 'Weathered barn wood', '716f64' }, { 'wood_white', 'Painted boards', 'd4cdc2' }, { 'wood_teak_deck', 'Teak deck', '95693b' },
        { 'wood_chevron', 'Chevron parquet', '94673a' }, { 'wood_basket', 'Basketweave parquet', '896237' },
    } },
    { group = 'Tile', short = 'Tile', on = 'floor', items = {
        { 'tile_sage_mix', 'Sage tile', '807d71' }, { 'tile_mosaic', 'Grey mosaic', '848178' }, { 'tile_onyx', 'Onyx tile', '212021' },
        { 'tile_subway_white', 'White subway tile', 'dbd8d3' }, { 'tile_subway_green', 'Green subway tile', '587765' }, { 'tile_checker', 'Checker tile', '7c7b7a' },
        { 'tile_terrazzo', 'Terrazzo', 'c3bbb1' }, { 'tile_hex_white', 'White hex tile', 'ddd7d2' }, { 'tile_penny', 'Penny tile', 'b3b5b1' },
        { 'tile_quarry', 'Quarry tile', '9d5e40' }, { 'tile_slate_floor', 'Slate tile', '4a4f52' }, { 'tile_marble_floor', 'Marble tile', 'd7d4cd' },
        { 'tile_mosaic_blue', 'Blue mosaic', '4d7a8e' },
    } },
    { group = 'Carpet and cloth', short = 'Carpet', on = 'floor', items = {
        { 'fabric_carpet_grey', 'Grey carpet', '686763' }, { 'fabric_carpet_red', 'Red carpet', '782827' }, { 'fabric_carpet_blue', 'Blue carpet', '3a495f' },
        { 'fabric_rug', 'Striped rug', '9a724a' }, { 'fabric_canvas', 'Canvas', 'a4977b' }, { 'fabric_leather_brown', 'Brown leather', '603b20' },
        { 'fabric_leather_black', 'Black leather', '282926' }, { 'fabric_felt', 'Green felt', '29593a' },
    } },
    { group = 'Metal', short = 'Metal', on = 'floor', items = {
        { 'metal_brushed', 'Brushed steel', '909698' }, { 'metal_dark', 'Dark steel', '484f4f' }, { 'metal_galv', 'Galvanised sheet', '818686' },
        { 'metal_corrugated', 'Corrugated sheet', '757b7e' }, { 'metal_plate', 'Chequer plate', '75797b' }, { 'metal_riveted', 'Riveted panel', '626567' },
        { 'metal_mesh', 'Metal mesh', '47494a' }, { 'metal_rust', 'Rusted steel', '715a49' }, { 'metal_copper', 'Copper', '9d613e' },
        { 'metal_brass', 'Brass', 'a58945' }, { 'metal_paint_white', 'White steel', 'c4bebd' }, { 'metal_paint_blue', 'Blue steel', '32536b' },
    } },
}

-- Material id -> { label, flat, on }. Flat means it has no second picture for the bumps.
DpsMaterialById = {}
for _, g in ipairs(DpsMaterials) do
    for _, m in ipairs(g.items) do DpsMaterialById[m[1]] = { label = m[2], flat = m.flat, on = g.on } end
end

-- Ceilings that come as a finished piece, for the 10 ft walls only. Any material can be a ceiling too.
DpsCeilings = {
    { 'ceil_1', 'Ceiling 1', 'kq_sb_ceil' }, { 'ceil_2', 'Ceiling 2', 'kq_sb_ceil_2' }, { 'ceil_3', 'Ceiling 3', 'kq_sb_ceil_3' },
    { 'ceil_4', 'Ceiling 4', 'kq_sb_ceil_4' }, { 'ceil_5', 'Ceiling 5', 'kq_sb_ceil_5' }, { 'ceil_6', 'Ceiling 6', 'kq_sb_ceil_6' },
    { 'ceil_7', 'Ceiling 7', 'kq_sb_ceil_7' },
}
DpsCeilingModel = {}   -- ceiling id -> model
for _, c in ipairs(DpsCeilings) do DpsCeilingModel[c[1]] = c[3] end

---The same list for the drawing screen, as plain rows. The finished ceilings come last.
function DpsMaterialList()
    local out, ready = {}, {}
    for i, c in ipairs(DpsCeilings) do ready[i] = { id = c[1], name = c[2], color = '#8d959f', mark = tostring(i) } end
    for i, g in ipairs(DpsMaterials) do
        local items = {}
        for k, m in ipairs(g.items) do items[k] = { id = m[1], name = m[2], color = '#' .. m[3] } end
        out[i] = { name = g.short, on = g.on, items = items }
    end
    out[#out + 1] = { name = 'Finished', on = 'ceiling', set = 'kq', items = ready }
    return out
end
