-- The garage park: garage shells that stand at a fixed spot, far under the map, so a garage
-- script can use one as the inside of a garage. JG Advanced Garages makes an inside from places
-- in the world (an entry point, car spots, exits) and loads no shell of its own.
-- A shell here is only drawn for a player who is at its spot. See client/garage_park.lua.

GaragePark = {
    { model = 'k4_garage1_shell', coords = vec3(1800.0, 3200.0, -120.0) },
}
