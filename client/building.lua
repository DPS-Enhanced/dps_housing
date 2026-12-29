-- A home in a real building: the agent marks its doors, then walks its outline.
-- Both are done in the world with the screen closed. The server checks all of it
-- (dps_housing:makeBuilding in server/realtor.lua).

local MARK, PAIR, UNDO, DONE = 38, 47, 177, 191   -- E, G, Backspace, Enter

local function dot(c, r, g, b)
    DrawMarker(28, c.x, c.y, c.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.15, 0.15, 0.15, r, g, b, 180, false, false, 2, false, nil, nil, false)
end

---What a door leaf is: its model, where it is and how it faces.
local function leafOf(entity)
    local c = GetEntityCoords(entity)
    return { model = GetEntityModel(entity), x = c.x, y = c.y, z = c.z, heading = GetEntityHeading(entity) }
end

local function sameLeaf(a, b)
    return a and b and #(vec3(a.x, a.y, a.z) - vec3(b.x, b.y, b.z)) < 0.1
end

---The agent looks at each door and presses E. G adds the other half of a double door to the
---door marked last. Returns the list of doors, the front door first, or nil when left.
---was: the doors marked before, to go on with.
function DpsMarkDoors(was)
    local doors = { table.unpack(was or {}) }
    lib.showTextUI('Doors: look at a closed door, front door first  |  [E] mark  [G] other half of a double door  [Backspace] undo, then back  [Enter] done')
    local left = false
    while true do
        Wait(0)
        local hit, entity, coords = lib.raycast.cam(1 | 16, 4, 12.0)
        local isDoor = hit and entity and entity > 0 and GetEntityType(entity) == 3
        if hit then dot(coords, isDoor and 242 or 120, isDoor and 232 or 120, isDoor and 208 or 120) end
        for i, d in ipairs(doors) do
            dot(vec3(d.x, d.y, d.z + 1.2), i == 1 and 255 or 242, i == 1 and 122 or 232, i == 1 and 69 or 208)
            if d.other then dot(vec3(d.other.x, d.other.y, d.other.z + 1.2), 242, 232, 208) end
        end

        if IsControlJustReleased(0, MARK) or IsControlJustReleased(0, PAIR) then
            local pair = IsControlJustReleased(0, PAIR)
            local l = isDoor and leafOf(entity)
            local dup = false
            for _, d in ipairs(doors) do
                if l and (sameLeaf(d, l) or sameLeaf(d.other, l)) then dup = true end
            end
            if not isDoor then
                lib.notify({ type = 'error', description = 'That is not a door' })
            elseif dup then
                lib.notify({ type = 'error', description = 'That door is already marked' })
            elseif GetResourceState('ox_doorlock') == 'started' and exports.ox_doorlock:getDoorIdFromEntity(entity) then
                lib.notify({ type = 'error', description = 'That door already has a lock' })
            elseif pair then
                local last = doors[#doors]
                if not last then
                    lib.notify({ type = 'error', description = 'Mark the first half with E' })
                elseif last.other then
                    lib.notify({ type = 'error', description = 'That door already has two halves' })
                else
                    last.other = l
                    lib.notify({ type = 'success', description = ('Door %d is a double door'):format(#doors) })
                end
            elseif #doors >= 12 then
                lib.notify({ type = 'error', description = '12 doors at most' })
            else
                doors[#doors + 1] = l
                lib.notify({ type = 'success', description = #doors == 1 and 'Front door marked' or ('Door %d marked'):format(#doors) })
            end
        elseif IsControlJustReleased(0, UNDO) then
            if #doors == 0 then left = true break end
            doors[#doors] = nil
        elseif IsControlJustReleased(0, DONE) then
            if #doors > 0 then break end
            lib.notify({ type = 'error', description = 'Mark the front door first' })
        end
    end
    lib.hideTextUI()
    return not left and doors or nil
end

---The agent walks round the building and presses E at each corner. Returns the corners, or nil.
---@param parts table the property lines. A corner outside them cannot be marked.
---was: the corners marked before, to go on with.
function DpsMarkOutline(parts, was)
    local corners = { table.unpack(was or {}) }
    local left, shown = false, nil
    while true do
        Wait(0)
        local at = GetEntityCoords(cache.ped)
        local outside = not DpsLot.has(parts[1], at.x, at.y, 0.5)
        local text = outside and 'Outline: you are outside the property lines  |  [Backspace] undo, then back  [Enter] done'
            or 'Outline: walk to each corner of the building, in order  |  [E] corner  [Backspace] undo, then back  [Enter] done'
        if text ~= shown then
            shown = text
            lib.showTextUI(text)
        end
        for i, c in ipairs(corners) do
            local n = corners[i + 1] or (#corners > 2 and corners[1])
            dot(vec3(c.x, c.y, c.z), 242, 232, 208)
            if n then DrawLine(c.x, c.y, c.z, n.x, n.y, n.z, 242, 232, 208, 220) end
        end
        if IsControlJustReleased(0, MARK) then
            local c = GetEntityCoords(cache.ped)
            local last = corners[#corners]
            if outside then
                lib.notify({ type = 'error', description = 'Outside the property lines' })
            elseif last and #(vec3(last.x, last.y, last.z) - c) < 1.0 then
                lib.notify({ type = 'error', description = 'Too close to the last corner' })
            elseif #corners >= 40 then
                lib.notify({ type = 'error', description = '40 corners at most' })
            else
                corners[#corners + 1] = { x = c.x, y = c.y, z = c.z }
            end
        elseif IsControlJustReleased(0, UNDO) then
            if #corners == 0 then left = true break end
            corners[#corners] = nil
        elseif IsControlJustReleased(0, DONE) then
            if #corners >= 3 then break end
            lib.notify({ type = 'error', description = 'Three corners at least' })
        end
    end
    lib.hideTextUI()
    return not left and corners or nil
end
