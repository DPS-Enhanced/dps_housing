-- DPS: the agent record. Every listing an agent makes and every sale and lease an agent closes is
-- kept in dps_housing_agent_record, with what the agent and the agency earned from it.
-- An agent sees their own record on /realestate. A boss of the agency sees every agent's totals.
-- Agents are kept by citizen ID, so the record follows the person, not the seat.

local KINDS = { sale = true, lease = true, listing = true }

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_agent_record (
        id INT NOT NULL AUTO_INCREMENT,
        agent VARCHAR(50) NOT NULL,
        agent_name VARCHAR(100) DEFAULT NULL,
        agency VARCHAR(50) DEFAULT NULL,
        kind VARCHAR(8) NOT NULL,
        property_id INT NOT NULL,
        street VARCHAR(100) DEFAULT NULL,
        amount INT NOT NULL DEFAULT 0,
        agent_part INT NOT NULL DEFAULT 0,
        agency_part INT NOT NULL DEFAULT 0,
        at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (id),
        KEY agent (agent),
        KEY agency (agency))]])
end)

---Writes one line of an agent's record. agent: the agent's player. amount: the price or the rent.
function DpsAgentRecord(agent, kind, propertyId, street, amount, agentPart, agencyPart)
    if not agent or not KINDS[kind] then return end
    local pd = agent.PlayerData
    local job = pd.job
    local ci = pd.charinfo
    MySQL.insert([[INSERT INTO dps_housing_agent_record
        (agent, agent_name, agency, kind, property_id, street, amount, agent_part, agency_part)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)]],
        { pd.citizenid, ci and ('%s %s'):format(ci.firstname, ci.lastname) or nil,
            job and job.type == 'realestate' and job.name or nil, kind, tonumber(propertyId) or 0, street,
            math.floor(tonumber(amount) or 0), math.floor(tonumber(agentPart) or 0), math.floor(tonumber(agencyPart) or 0) })
end

local TOTALS = [[SELECT agent, MAX(agent_name) AS name,
    SUM(kind = 'sale') AS sales, SUM(kind = 'lease') AS leases, SUM(kind = 'listing') AS listings,
    SUM(agent_part) AS earned, SUM(agency_part) AS agency_earned
    FROM dps_housing_agent_record WHERE %s GROUP BY agent ORDER BY earned DESC LIMIT 50]]

local function totals(where, args)
    local rows = MySQL.query.await(TOTALS:format(where), args) or {}
    for _, r in ipairs(rows) do
        r.sales, r.leases, r.listings = tonumber(r.sales) or 0, tonumber(r.leases) or 0, tonumber(r.listings) or 0
        r.earned, r.agency_earned = tonumber(r.earned) or 0, tonumber(r.agency_earned) or 0
        r.agent = nil
    end
    return rows
end

---The record for the real estate screen: the agent's own, and for a boss the whole agency's.
lib.callback.register('dps_housing:screen:record', function(src)
    local ok, agency = CanMakeProperty(src)
    local player = QBCore.Functions.GetPlayer(src)
    if not ok or not player then return nil end
    local cid = player.PlayerData.citizenid
    local staff = agency == 'staff'
    local grade = tonumber(player.PlayerData.job.grade.level) or 0
    local boss = staff or grade >= (Config.RealtorGrades.delete or 99)

    local out = { mine = totals('agent = ?', { cid })[1], boss = boss }
    out.recent = MySQL.query.await([[SELECT kind, street, amount, agent_part, DATE_FORMAT(at, '%e %b %Y') AS day
        FROM dps_housing_agent_record WHERE agent = ? ORDER BY id DESC LIMIT 15]], { cid }) or {}
    if staff then
        out.agents = totals('1 = 1', {})
    elseif boss then
        out.agents = totals('agency = ?', { agency })
    end
    return out
end)
