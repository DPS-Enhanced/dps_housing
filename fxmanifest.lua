fx_version 'cerulean'

game "gta5"

name 'dps_housing'
author 'DPS Enhanced'
license 'CC-BY-NC-SA-4.0'
version '2.35.0'

repository 'Project-Sloth/ps-housing'

lua54 'yes'

provide 'ps-housing'

ui_page 'html/index.html'

dependency {
  'fivem-freecam',
}

shared_script {
  '@ox_lib/init.lua',
  "shared/config.lua",
  "shared/framework.lua",
  "shared/shell_ads.lua",
  "shared/dps_shell_info.lua",
  "shared/gamerooms.lua",
  "shared/roomfloors.lua",
  "shared/interiors.lua",
  "shared/pictures.lua",
  "shared/garage_park.lua",
  "shared/garage_insides.lua",
  "shared/lots.lua",
  "shared/map_signs.lua",
  "shared/materials.lua",
  "shared/plan.lua",
}

client_script {
  'client/hudaway.lua',
  'client/shell.lua',
  'client/interior.lua',
  'client/roomparts.lua',
  'client/gamerooms.lua',
  'client/pictures.lua',
  'client/apartment.lua',
  'client/cl_property.lua',
  'client/doors.lua',
  'client/garage.lua',
  'client/client.lua',
  'client/modeler.lua',
  'client/migrate.lua',
  'client/dps_shells.lua',
  'client/lots.lua',
  'client/entrance.lua',
  'client/building.lua',
  'client/placesteps.lua',
  'client/realtor.lua',
  'client/signs.lua',
  'client/garage_park.lua',
  'client/materials.lua',
  'client/windows.lua',
  'client/builder.lua',
  'client/dps_cameras.lua'
}

server_script {
  '@oxmysql/lib/MySQL.lua',
  '@qbx_core/modules/lib.lua',
  "server/sv_property.lua",
  "server/doors.lua",
  "server/garage.lua",
  "server/server.lua",
  "server/migrate.lua",
  "server/pictures.lua",
  "server/dps_shells.lua",
  "server/lots.lua",
  "server/plan.lua",
  "server/designs.lua",
  "server/houses.lua",
  "server/realtor.lua",
  "server/rent.lua",
  "server/boxes.lua",
  "server/sold.lua",
  "server/signs.lua",
  "server/record.lua",
  "server/dps_cameras.lua",
}

files {
  'html/**',
  'textures/*.png',
  'stream_enhanced/*.ytyp'
}

-- Fix for "stuck in black loading screen"
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_corporate.rpf/int_corporate.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_industrial.rpf/int_industrial.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_lev_des.rpf/int_lev_des.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_residential.rpf/int_residential.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_retail.rpf/int_retail.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_services.rpf/int_services.ytyp'

data_file 'DLC_ITYP_REQUEST' 'stream_enhanced/*.ytyp'

this_is_a_map 'yes'
