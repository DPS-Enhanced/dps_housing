fx_version 'cerulean'

game "gta5"

name 'dps_housing'
author 'DPS Enhanced. A port of ps-housing by Xirvin and Project Sloth.'
license 'CC-BY-NC-SA-4.0'
version '2.7.0'

repository 'Project-Sloth/ps-housing'

lua54 'yes'

ui_page 'html/index.html'

dependency {
  'fivem-freecam',
}

shared_script {
  '@ox_lib/init.lua',
  "shared/config.lua",
  "shared/framework.lua",
  "shared/dps_shell_info.lua",
  "shared/garage_park.lua",
}

client_script {
  'client/shell.lua',
  'client/apartment.lua',
  'client/cl_property.lua',
  'client/client.lua',
  'client/modeler.lua',
  'client/migrate.lua',
  'client/dps_shells.lua',
  'client/building.lua',
  'client/realtor.lua',
  'client/signs.lua',
  'client/garage_park.lua',
  'client/dps_cameras.lua'
}

server_script {
  '@oxmysql/lib/MySQL.lua',
  "server/sv_property.lua",
  "server/server.lua",
  "server/migrate.lua",
  "server/dps_shells.lua",
  "server/realtor.lua",
  "server/rent.lua",
  "server/signs.lua",
  "server/record.lua",
  "server/dps_cameras.lua",
}

files {
  'html/**',
  'stream_enhanced/starter_shells_k4mb1.ytyp',
  'stream_enhanced/*.ytyp'
}

-- Fix for "stuck in black loading screen"
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_corporate.rpf/int_corporate.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_industrial.rpf/int_industrial.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_lev_des.rpf/int_lev_des.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_residential.rpf/int_residential.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_retail.rpf/int_retail.ytyp'
data_file 'DLC_ITYP_REQUEST' 'x64c:/levels/gta5/interiors/int_props/int_services.rpf/int_services.ytyp'

data_file 'DLC_ITYP_REQUEST' 'stream_enhanced/starter_shells_k4mb1.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream_enhanced/*.ytyp'

this_is_a_map 'yes'
