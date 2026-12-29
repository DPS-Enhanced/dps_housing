-- DPS: a first type and description for a shell, read from its model name and pack. Staff
-- correct them under Shell doors while standing inside; what they save is what realtors see.
-- Size and floors are not guessed here: they are measured from the model (see dps_shells).

ShellTypes = {
    'Trailer', 'Cabin', 'Small house', 'Family house', 'Mansion', 'Apartment', 'Loft', 'Motel',
    'Garage', 'Warehouse', 'Office', 'Store', 'Illegal',
}

local rules = {
    { 'caravan', 'Trailer' }, { 'trailer', 'Trailer' },
    { 'cabin', 'Cabin' }, { 'wooden', 'Cabin' },
    { 'mansion', 'Mansion' }, { 'manor', 'Mansion' },
    { 'penthouse', 'Loft' }, { 'loft', 'Loft' }, { 'skyview', 'Loft' },
    { 'garage', 'Garage' }, { 'warehouse', 'Warehouse' }, { 'box_', 'Warehouse' }, { 'container', 'Warehouse' },
    { 'motel', 'Motel' }, { 'hotel', 'Motel' },
    { 'office', 'Office' }, { 'store', 'Store' }, { 'barber', 'Store' }, { 'gunshop', 'Store' },
    { 'meth', 'Illegal' }, { 'coke', 'Illegal' }, { 'trap', 'Illegal' }, { 'weed', 'Illegal' }, { 'stash', 'Illegal' },
    { 'apa', 'Apartment' }, { 'apart', 'Apartment' }, { 'midshell', 'Apartment' }, { 'starter', 'Apartment' },
    { 'cozy', 'Apartment' }, { 'v16', 'Apartment' }, { 'fury_shell', 'Apartment' }, { 'rosewood', 'Apartment' },
    { 'small', 'Small house' }, { 'tier1', 'Small house' }, { 'lester', 'Small house' },
}

---@return string type, string description, boolean? furnished (nil = not known from the name)
function ShellInfo(model, pack)
    local m = model:lower()
    local kind = 'Family house'
    for _, r in ipairs(rules) do
        if m:find(r[1], 1, true) then kind = r[2] break end
    end
    local furnished
    if m:find('empty', 1, true) or m:find('unfurnished', 1, true) or m:match('_u$') then
        furnished = false
    elseif m:find('furn', 1, true) or m:find('full', 1, true) or m:match('_f$') then
        furnished = true
    end
    local bits = { kind }
    local storeys = m:match('(%d)story')
    if storeys then bits[#bits + 1] = storeys .. (storeys == '1' and ' floor' or ' floors') end
    if furnished == true then bits[#bits + 1] = 'furnished' elseif furnished == false then bits[#bits + 1] = 'empty, ready to furnish' end
    local text = table.concat(bits, ', ')
    if pack then text = text .. '. ' .. pack .. '.' end
    local ad = ShellAds[model]
    if ad then return ad.k or kind, ad.d, ad.f end
    return kind, text, furnished
end

---The facts of an ad on one line: 2 bedrooms, 1 bathroom, 920 sq ft, 2 floors, unfurnished.
---f: { bedrooms, bathrooms, sqft, floors, furnished }, each left out when it is not known.
function ShellFactsLine(f)
    local bits = {}
    local function count(n, one, many) if n then bits[#bits + 1] = ('%d %s'):format(n, n == 1 and one or many) end end
    if f.bedrooms == 0 then bits[1] = 'Studio' else count(f.bedrooms, 'bedroom', 'bedrooms') end
    count(f.bathrooms, 'bathroom', 'bathrooms')
    if f.sqft then
        local n = tostring(math.floor(f.sqft)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
        bits[#bits + 1] = n .. ' sq ft'
    end
    count(f.floors, 'floor', 'floors')
    if f.furnished ~= nil then bits[#bits + 1] = f.furnished and 'furnished' or 'unfurnished' end
    return table.concat(bits, ', ')
end

-- The four levels a shell is filed under: use, type, style, tier.
-- Use comes from the type. Style is read from the model name. Tier comes from the floor
-- area, so it is worked out where the measured size is known (the picker).

local uses = {
    ['Trailer'] = 'Home', ['Cabin'] = 'Home', ['Small house'] = 'Home', ['Family house'] = 'Home',
    ['Mansion'] = 'Home', ['Apartment'] = 'Home', ['Loft'] = 'Home', ['Motel'] = 'Home',
    ['Garage'] = 'Storage', ['Warehouse'] = 'Storage',
    ['Office'] = 'Business', ['Store'] = 'Business',
    ['Illegal'] = 'Illegal',
}

function ShellUse(kind)
    return uses[kind] or 'Home'
end

local styles = {
    { 'vwmansion', 'Vinewood' }, { 'vwhouse', 'Vinewood' }, { 'richman', 'Vinewood' }, { 'michael', 'Vinewood' },
    { 'highend', 'High end' }, { 'penthouse', 'High end' }, { 'manor', 'Manor' },
    { 'modern', 'Modern' }, { 'classic', 'Classic' }, { 'ranch', 'Ranch' },
    { 'wooden', 'Rustic' }, { 'cabin', 'Rustic' }, { 'trevor', 'Run down' }, { 'lester', 'Run down' },
    { 'caravan', 'Mobile home' }, { 'trailer', 'Mobile home' },
    { 'box_', 'Bare' }, { 'story_empty', 'Bare' },
    { 'jap', 'Japanese' }, { 'loft', 'Open plan' }, { 'v16', 'City' }, { 'apa', 'City' },
}

---@return string? style, nil when the name does not say
function ShellStyle(model)
    local m = model:lower()
    for _, r in ipairs(styles) do
        if m:find(r[1], 1, true) then return r[2] end
    end
end
