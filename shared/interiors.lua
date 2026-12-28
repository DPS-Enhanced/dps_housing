-- Interiors on the map: real rooms in a building that have no door of their own. A home made in one
-- has a front door on the street and takes people to the room. There is one of each room, so one home
-- can be made in it. Nothing is built for it: the home's own things are placed from `at`, a fixed spot
-- in the room, the way a shell's are placed from its middle.
--   pack   the map the room is in
--   at     a spot in the room, from which everything in the home is measured. Never change it once a home is there
--   door   where people come in, from `at`. The agent can set another for the home
local interiors = {
    ['Little Italy Loft'] = {
        pack = 'ykn_little_italy',
        at = vector3(739.80, -765.08, 30.34),
        door = { x = 1.74, y = -0.27, z = -0.70, h = 90.0, width = 1.5 },
        type = 'Loft',
        furnished = true,
        description = 'A furnished loft over the streets of Little Italy. One big room with a high ceiling, a kitchen, a desk, a bed and tall windows.',
    },
}

for label, i in pairs(interiors) do
    Config.Shells[label] = {
        label = label, type = i.type, description = i.description, furnished = i.furnished,
        doorOffset = i.door,
        interior = { pack = i.pack, at = i.at },
        stash = { maxweight = 200000, slots = 25 },
        imgs = {},
    }
end

-- The game's own closed rooms (shared/gamerooms.lua). They have no way in of their own: the agent sets it.
for _, r in ipairs(DpsGameRooms) do
    Config.Shells[r.label] = {
        label = r.label, type = r.type, description = '', furnished = true,
        interior = r,
        stash = { maxweight = 200000, slots = 25 },
        imgs = {},
    }
end

---True when a room on the map may be offered as a place: not kept for jobs, not shut (shared/gamerooms.lua), and a game room has a floor we measured.
function DpsRoomOffered(label)
    local r = Config.Shells[label] and Config.Shells[label].interior
    return r ~= nil and not r.jobs and not r.shut and (r.maps == nil or DpsRoomFloors[label] ~= nil)
end

---The room on the map a home is in, or nil when its inside is a shell or a building.
function DpsInteriorOf(shell)
    local s = shell and Config.Shells[shell]
    return s and s.interior or nil
end
