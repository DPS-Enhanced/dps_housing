-- The garage park: garage shells that stand at a fixed spot, far under the map, so a garage
-- script can use one as the inside of a garage. JG Advanced Garages makes an inside from places
-- in the world (an entry point, car spots, exits) and loads no shell of its own.
-- A shell here is only drawn for a player who is at its spot. See client/garage_park.lua.
-- The spots are 300 m apart, so only one shell is ever drawn. A spot must never move once a
-- garage inside has been made in it: add new shells at the end, on a new spot.

GaragePark = {
    { model = 'k4_garage1_shell', coords = vec3(1800.0, 3200.0, -120.0) },
    { model = 'k4_garage2_shell', coords = vec3(1500.0, 3200.0, -120.0) },
    { model = 'k4_garage3_shell', coords = vec3(1200.0, 3200.0, -120.0) },
    { model = 'k4_garage4_shell', coords = vec3(900.0, 3200.0, -120.0) },
    { model = 'k4_garage5_shell', coords = vec3(1800.0, 2900.0, -120.0) },
    { model = 'k4_garage6_shell', coords = vec3(1500.0, 2900.0, -120.0) },
    { model = 'k4_garage7_shell', coords = vec3(1200.0, 2900.0, -120.0) },
    { model = 'k4_garage8_shell', coords = vec3(900.0, 2900.0, -120.0) },
    { model = 'k4_garage9_shell', coords = vec3(1800.0, 2600.0, -120.0) },
    { model = 'k4_garage10_shell', coords = vec3(1500.0, 2600.0, -120.0) },
    { model = 'qs_garage_shell_med_01', coords = vec3(1200.0, 2600.0, -120.0) },
    { model = 'qs_garage_shell_med_02', coords = vec3(900.0, 2600.0, -120.0) },
    { model = 'qs_garage_shell_med_03', coords = vec3(1800.0, 2300.0, -120.0) },
    { model = 'qs_garage_shell_small_01', coords = vec3(1500.0, 2300.0, -120.0) },
    { model = 'qs_garage_shell_small_02', coords = vec3(1200.0, 2300.0, -120.0) },
    { model = 'shell_garagem', coords = vec3(900.0, 2300.0, -120.0) },
}
