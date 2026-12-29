-- lua5.4 tests/ads.lua    Every shell ad is whole, short enough to save, and says nothing it should not.
dofile('shared/shell_ads.lua')
dofile('shared/dps_shell_info.lua')
local bad, n, titles = 0, 0, {}
local function check(name, ok) if not ok then bad = bad + 1 print('FAIL ' .. name) end end
local kinds = {}
for _, k in ipairs(ShellTypes) do kinds[k] = true end
for model, a in pairs(ShellAds) do
    n = n + 1
    check(model .. ' title', type(a.t) == 'string' and #a.t > 5 and #a.t <= 60)
    check(model .. ' has its own title', not titles[a.t])
    titles[a.t] = true
    check(model .. ' text', type(a.d) == 'string' and #a.d > 60 and #a.d <= 300)
    check(model .. ' size', math.type(a.s) == 'integer' and a.s >= 100 and a.s < 60000)
    check(model .. ' furnished', type(a.f) == 'boolean')
    check(model .. ' counts', (not a.b or a.b >= 0 and a.b < 10) and (not a.ba or a.ba > 0 and a.ba < 10) and (not a.fl or a.fl > 0 and a.fl < 5))
    check(model .. ' type', not a.k or kinds[a.k])
    local all = (a.t .. ' ' .. a.d):lower()
    for _, w in ipairs({ 'k4', 'mb1', 'quasar', 'ajd', 'shell', 'vinewood', 'los santos', 'paleto', 'sandy', '—', '<', '>' }) do
        check(model .. ' says ' .. w, not all:find(w, 1, true))
    end
end
check('286 ads', n == 286)
local kind, text, furnished = ShellInfo('k4_classic1_shell', 'a pack')
check('the ad is the first text', kind == 'Family house' and text == ShellAds.k4_classic1_shell.d and furnished == false)
kind, text = ShellInfo('new_garage_empty', 'a pack')
check('a new shell still gets a first text', kind == 'Garage' and text == 'Garage, empty, ready to furnish. a pack.')
local line = ShellFactsLine({ bedrooms = 2, bathrooms = 1, sqft = 12500, floors = 1, furnished = false })
check('facts line: ' .. line, line == '2 bedrooms, 1 bathroom, 12,500 sq ft, 1 floor, unfurnished')
line = ShellFactsLine({ bedrooms = 0, sqft = 490 })
check('facts line: ' .. line, line == 'Studio, 490 sq ft')
print(bad == 0 and ('ALL PASS, %d ads'):format(n) or bad .. ' failed')
os.exit(bad == 0)
