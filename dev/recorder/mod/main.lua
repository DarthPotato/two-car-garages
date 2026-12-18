-- Two-Car Garages 0.2.0.
--
-- 0.2.0: records where car #2 should park in each of the game's 1-car garages ("Record car #2 spot"), for the data
-- mod that makes them real 2-car garages (see the repository README). The stand-in below is off unless turned on.
--
-- The stand-in (0.1.0): each 1-car garage you add keeps a second car.
-- How the game's 1-car garages work (seen in game, 2026-12-16): the garage is an area, and the last car you get out
-- of inside it is "the parked car". A second car isn't kept. This mod copies that rule and keeps the car that was
-- parked before it, called car #2. It saves car #2's model and every part, and puts it back when you come back. The
-- game keeps looking after its own car as before.
--
-- Uses only ViceHook's public Lua API (docs/lua-api.md). The fall-through watch is adapted from ViceHook's
-- examples/garage (MIT, Ethan Aldrich).

local FILE = "twocar.txt"
local FORMAT = 1
local MAX_NAME = 40
local CHECK_EVERY = 250  -- ms between looks at the player
local NEAR = 60          -- m: car #2 comes back once you're this close and the ground around you has loaded
local FAR = 150          -- m: "you went away"; see waitAway
local Z_RANGE = 4        -- m: a car is in a garage when it's within its size across and this much above or below
local SIZES = {4, 6, 8, 10, 12, 15}
local DEFAULT_SIZE = 6
local SAME_SPOT = 3      -- m: a car of the right model this close to a spot is the car that belongs there
local BLOCKED_RADIUS = 2 -- m: another car this close to car #2's spot means the spot is taken
local TRIES = 5          -- spawn tries while the spot is taken, 1 s apart
local PED_HEIGHT = 1.0   -- m: a standing ped's position is about this far above the floor

-- A car: {model, x, y, z, h, parts = {ids}, full}. A garage: {name, x, y, z, r, spot = {x, y, z, h} or nil,
-- game = car or nil (the car the game keeps there), extra = car or nil (car #2)}. These are only valid for this
-- run of the game: gameEnt and extraEnt (the entities, when known), waitAway (don't spawn car #2 until you have been
-- FAR away, because it may still be standing there and couldn't be found), tries and retryAt.
local garages = {}
local notifyOn = true    -- testing messages on screen (always in ViceHook.log)
local standin = false    -- the 0.1.0 stand-in car #2 (off since 0.2.0: the data mod does it for real)
local savedSession       -- vh.session() when the file was last written
local keep = {}          -- lines this version doesn't understand: written back as they were
local readOnly = false   -- the file is from a newer version: never written over

local function say(fmt, ...)
  local text = "Two-Car: " .. string.format(fmt, ...)
  if notifyOn then vh.notify(text) else vh.log(text) end
end

-- ---- the save file -------------------------------------------------------------------------------------------

local function cleanName(s)
  s = tostring(s or ""):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if #s > MAX_NAME then s = s:sub(1, MAX_NAME):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") end
  return s
end

-- Part lists as in ViceHook's Garage: "=" first marks the full list read from the game; "-" is none.
local function partsText(p, full)
  local t = {}
  for i, id in ipairs(p) do t[i] = tostring(id) end
  return (full and "=" or "") .. (#p == 0 and "-" or table.concat(t, ","))
end
local function readParts(s)
  local p, full = {}, s:sub(1, 1) == "="
  if full then s = s:sub(2) end
  if s ~= "-" then
    for id in s:gmatch("[^,]+") do
      local n = math.tointeger(tonumber(id))
      if not n then return nil end
      p[#p + 1] = n
    end
  end
  return p, full
end

local function carText(c)
  return string.format("0x%X %.3f %.3f %.3f %.4f %s", c.model, c.x, c.y, c.z, c.h, partsText(c.parts, c.full))
end
local function readCar(s)
  local m, x, y, z, h, p = s:match("^(0[xX]%x+) (%S+) (%S+) (%S+) (%S+) (%S+)$")
  if not m then return nil end
  local model = math.tointeger(tonumber(m))
  x, y, z, h = tonumber(x), tonumber(y), tonumber(z), tonumber(h)
  local parts, full = readParts(p)
  if not (model and model ~= 0 and x and y and z and h and parts) then return nil end
  return {model = model, x = x, y = y, z = z, h = h, parts = parts, full = full}
end

local function save()
  if readOnly then return end
  savedSession = vh.session()
  local out = {"# Two-Car Garages save file. Format " .. FORMAT .. ".", "version=" .. FORMAT,
    "notify=" .. (notifyOn and 1 or 0), "standin=" .. (standin and 1 or 0), "session=" .. savedSession}
  for i, g in ipairs(garages) do
    local spot = g.spot and string.format("%.3f,%.3f,%.3f,%.4f", g.spot.x, g.spot.y, g.spot.z, g.spot.h) or "-"
    out[#out + 1] = string.format("garage=%.3f %.3f %.3f %d %s %s", g.x, g.y, g.z, g.r, spot, g.name)
    if g.game then out[#out + 1] = "game=" .. i .. " " .. carText(g.game) end
    if g.extra then out[#out + 1] = "extra=" .. i .. " " .. carText(g.extra) end
  end
  for _, l in ipairs(keep) do out[#out + 1] = l end
  vh.write_file(FILE, table.concat(out, "\n") .. "\n")
end

local KNOWN = {version = true, notify = true, standin = true, session = true, garage = true, game = true, extra = true}

local function load()
  local text = vh.read_file(FILE)
  if not text then return end
  local version = tonumber(text:match("^version=(%d+)") or text:match("\nversion=(%d+)")) or FORMAT
  if version > FORMAT then
    readOnly = true
    vh.notify("Two-Car: " .. FILE .. " is from a newer version (format " .. version .. "): read, but not written over")
  end
  local bad = 0
  for line in text:gmatch("[^\r\n]+") do
    local k, v = line:match("^(%w[%w_]*)=(.*)$")
    local ok = true
    if line:find("^#") or k == "version" then
    elseif k == "notify" then notifyOn = v == "1"
    elseif k == "standin" then standin = v == "1"
    elseif k == "session" then savedSession = math.tointeger(tonumber(v))
    elseif k == "garage" then
      local x, y, z, r, spot, name = v:match("^(%S+) (%S+) (%S+) (%S+) (%S+) (.+)$")
      x, y, z, r = tonumber(x), tonumber(y), tonumber(z), tonumber(r)
      local g = x and y and z and r and r > 0 and {name = cleanName(name), x = x, y = y, z = z, r = r}
      if g and spot ~= "-" then
        local sx, sy, sz, sh = spot:match("^([^,]+),([^,]+),([^,]+),([^,]+)$")
        sx, sy, sz, sh = tonumber(sx), tonumber(sy), tonumber(sz), tonumber(sh)
        if sx and sy and sz and sh then g.spot = {x = sx, y = sy, z = sz, h = sh} else g = nil end
      end
      if g then garages[#garages + 1] = g else ok = false end
    elseif k == "game" or k == "extra" then
      local i, car = v:match("^(%d+) (.+)$")
      local g = garages[tonumber(i or "")]
      car = car and readCar(car)
      if g and car then g[k] = car else ok = false end
    else ok = false end
    if not ok then
      keep[#keep + 1] = line
      if not k or KNOWN[k] then bad = bad + 1 end  -- a key of a later version is no fault
    end
  end
  if bad > 0 then vh.notify("Two-Car: " .. bad .. " lines of " .. FILE .. " not understood (kept as they are)") end
end

-- ---- the game --------------------------------------------------------------------------------------------------

local function me() return vh.native("PLAYER::PLAYER_PED_ID") end
local function myVehicle() return vh.native("PED::GET_VEHICLE_PED_IS_USING", me(), false) end
local function exists(e) return e ~= nil and vh.native("ENTITY::DOES_ENTITY_EXIST", e) end
local function posOf(e) return vh.native("ENTITY::GET_ENTITY_COORDS", e, true) end
local function headingOf(e) return vh.native("ENTITY::GET_ENTITY_HEADING", e) end
local function dist2(a, b)
  local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
  return dx * dx + dy * dy + dz * dz
end
local function inside(g, p)
  local dx, dy = p.x - g.x, p.y - g.y
  return dx * dx + dy * dy <= g.r * g.r and math.abs(p.z - g.z) <= Z_RANGE
end
local function garageAt(p)
  for _, g in ipairs(garages) do if inside(g, p) then return g end end
end
local function carName(c) return vh.model_name(c.model) or string.format("model 0x%X", c.model) end

-- A car's record as it stands now: model, place, heading and every part.
local function record(v)
  local p = posOf(v)
  local parts, full = vh.vehicle_parts(v)
  return {model = vh.model_key(v), x = p.x, y = p.y, z = p.z, h = headingOf(v), parts = parts, full = full}
end

-- The vehicle within RADIUS of AT (of MODEL when given), or nil. GET_CLOSEST_VEHICLE is only "corroborated" in
-- natives.h, so the answer is checked (model and distance), and an error counts as "none found".
local function findVehicle(at, radius, model)
  local good, v = pcall(vh.native, "VEHICLE::GET_CLOSEST_VEHICLE", {x = at.x, y = at.y, z = at.z}, radius + 0.0, 0, 70)
  vh.log(string.format("Two-Car: closest vehicle within %.0f m of %.1f, %.1f, %.1f: %s", radius, at.x, at.y, at.z,
    good and tostring(v) or "error " .. tostring(v)))
  if not good or not exists(v) then return nil end
  if model and vh.model_key(v) ~= model then return nil end
  if dist2(posOf(v), at) > (radius + 1) ^ 2 then return nil end
  return v
end

-- Puts CAR's parts on V. A full list makes V exactly that car: parts the model came with that the car didn't have are
-- taken off first (as ViceHook's Garage does).
local function putParts(v, car)
  if car.full then
    local want = {}
    for _, id in ipairs(car.parts) do want[id] = true end
    for _, id in ipairs((vh.vehicle_parts(v))) do
      if not want[id] then vh.remove_part(v, id) end
    end
  end
  local missing = 0
  for _, id in ipairs(car.parts) do
    if not vh.add_part(v, id) then missing = missing + 1 end
  end
  if missing > 0 then say("%d parts of %s are not in this game: left off", missing, carName(car)) end
end

-- A car put back where the floor hasn't loaded yet can fall through (ViceHook's Garage saw it under larp). For 10 s
-- it's watched: if it drops more than 2 m it's put back and held still for 2 s, up to 5 times.
local WATCH, DROP, HOLD, FALLS = 10000, 2, 2000, 5
local watched = {}  -- {v, at, h, till, held, tries}
local function watch(v, at, h)
  watched[#watched + 1] = {v = v, at = at, h = h, till = vh.ticks() + WATCH, tries = FALLS}
end
local function watchAll(now)
  for i = #watched, 1, -1 do
    local w = watched[i]
    if not exists(w.v) then table.remove(watched, i)
    elseif w.held then
      if now >= w.held then
        vh.native("ENTITY::FREEZE_ENTITY_POSITION", w.v, false)
        w.held = nil
      end
    else
      local p = posOf(w.v)
      if w.at.z - p.z > DROP and w.tries > 0 then
        w.tries = w.tries - 1
        vh.native("ENTITY::SET_ENTITY_COORDS", w.v, w.at, false, false, false, false, -1.0)
        vh.native("ENTITY::SET_ENTITY_HEADING", w.v, w.h)
        vh.native("ENTITY::FREEZE_ENTITY_POSITION", w.v, true)
        w.held, w.till = now + HOLD, now + HOLD + WATCH
        vh.log(string.format("Two-Car: car #2 fell %.1f m; put back and held %d s", w.at.z - p.z, HOLD // 1000))
      elseif now > w.till then
        table.remove(watched, i)
      end
    end
  end
end

-- ---- what happens in the garages -------------------------------------------------------------------------------

-- Car #2 comes back: at the garage's car #2 spot when it has one, else where it was left.
local function spawnExtra(g, now)
  local c = g.extra
  local at = g.spot or c
  local spot = {x = at.x, y = at.y, z = at.z}
  local there = findVehicle(spot, SAME_SPOT, c.model) or (g.spot and findVehicle(c, SAME_SPOT, c.model))
  if there then  -- still standing there (the game kept it, or it was never gone)
    g.extraEnt = there
    vh.log("Two-Car: car #2 (" .. carName(c) .. ") is still in " .. g.name)
    return
  end
  local blocker = findVehicle(spot, BLOCKED_RADIUS)
  if blocker and blocker ~= myVehicle() then
    g.tries = (g.tries or 0) + 1
    g.retryAt = now + 1000
    if g.tries >= TRIES then
      g.waitAway = true
      say("car #2's spot in %s is taken by another car. Put car #2 somewhere free in the garage, then use Set car #2 spot", g.name)
    end
    return
  end
  local v = vh.spawn_vehicle(c.model, {x = spot.x, y = spot.y, z = spot.z + 0.5}, at.h)
  if not v then
    g.waitAway = true
    say("the game refused car #2 (%s) in %s; ViceHook.log says why", carName(c), g.name)
    return
  end
  putParts(v, c)
  g.extraEnt, g.tries = v, 0
  watch(v, {x = spot.x, y = spot.y, z = spot.z + 0.5}, at.h)
  say("car #2 (%s) is back in %s", carName(c), g.name)
end

-- You got in V: if it's a garage's car (the right model, in the garage) and the mod hadn't found it yet, it is now.
local function gotIn(v)
  local p = posOf(v)
  local model = vh.model_key(v)
  for _, g in ipairs(garages) do
    if inside(g, p) then
      if g.extra and not exists(g.extraEnt) and g.extra.model == model
          and (dist2(g.extra, p) <= SAME_SPOT ^ 2 or g.spot and dist2(g.spot, p) <= SAME_SPOT ^ 2) then
        g.extraEnt = v
      elseif g.game and not exists(g.gameEnt) and g.game.model == model and v ~= g.extraEnt then
        g.gameEnt = v
      end
    end
  end
end

-- You got out of V inside garage G. The game now keeps V there. The car it kept before becomes car #2, if it's
-- still in the garage. Car #2 before that is pushed out: a garage holds two.
local function parkedIn(g, v)
  local car = record(v)
  local prev, prevEnt = g.game, g.gameEnt
  g.game, g.gameEnt = car, v
  local swapped = v == g.extraEnt
  if swapped then g.extra, g.extraEnt = nil, nil end
  if not prev or prevEnt == v then return end
  local demoted, demotedEnt
  if exists(prevEnt) then
    if inside(g, posOf(prevEnt)) then demoted, demotedEnt = record(prevEnt), prevEnt end
  elseif not (prev.model == car.model and dist2(prev, car) <= SAME_SPOT ^ 2) then
    -- the game's car from before this run, which you never got in: it should still be standing where it was
    demotedEnt = findVehicle(prev, SAME_SPOT, prev.model)
    demoted = demotedEnt and record(demotedEnt) or prev
    if not demotedEnt then g.waitAway = true end  -- not found: don't put a second copy next to it
  end
  if not demoted then return end
  if g.extra then say("%s is full: %s is no longer kept", g.name, carName(g.extra)) end
  g.extra, g.extraEnt, g.tries = demoted, demotedEnt, 0
  say("%s: %s is parked, %s is car #2", g.name, carName(car), carName(demoted))
end

local function gotOut(v)
  local p = posOf(v)
  local here = garageAt(p)
  for _, g in ipairs(garages) do  -- a garage's car left somewhere else has left that garage
    if g ~= here then
      if v == g.extraEnt then
        say("car #2 (%s) left %s", carName(g.extra), g.name)
        g.extra, g.extraEnt = nil, nil
      end
      if v == g.gameEnt then g.game, g.gameEnt = nil, nil end
    end
  end
  if here then parkedIn(here, v) end
  save()
end

-- ---- car #2 spots for the data mod ----------------------------------------------------------------------------

-- The game's 1-car garages: property id, name, and where the game parks its car (slotid_vehicle_0 in
-- realestate_data.zmt, build 1.0.2.1: x, y, z, heading). Names as Save Garage (NotHGM) and the game's text give them.
local REAL = {
  {0xD11302F8, "7th Ave Garage", -1407.621, -694.612, 2.171, -2.960},
  {0x3CE76600, "Mitchel Auto Center", -5445.065, 3592.782, 67.417, 1.340},
  {0x4035403B, "Vela Rota Drive Garage", -6840.233, 16.116, 8.111, -1.450},
  {0x846AE545, "Persistence Road Garage", -1710.078, 2638.140, 12.812, -2.980},
  {0x7223969A, "Wyatt Motors", -2684.348, 4031.105, 23.474, -1.090},
  {0x1D2920C4, "Bonita Court Garage", 1508.762, 2056.435, 5.144, -2.570},
  {0x25797657, "Atlantic Court Garage", 1820.591, 1020.641, 3.274, -1.568},
  {0x4B6DC92F, "Garage 4B6DC92F", -2924.005, 4213.855, 22.624, 2.050},
  {0xBA1CA319, "Garage BA1CA319", -1824.667, 442.135, 2.912, -1.430},
  {0x03A8C82A, "Del Rio Boulevard Garage", -978.617, 1378.794, 3.827, -0.060},
  {0x6A1E2FA5, "Southside Storage", -1412.628, -1285.579, 2.521, -0.370},
  {0x82398B06, "Shore Court Garage", 1947.081, 862.625, 3.628, -1.690},
  {0xA5E222D4, "Crosstown Garage", -673.322, 1382.460, 2.494, -0.680},
  {0x6B73F22B, "Port Gellhorn Station Garage", -6627.934, 3659.412, 4.500, -2.840},
  {0x3A65E599, "Paradise Garage", -3989.463, -3001.864, 4.374, -2.990},
  {0x242F09FB, "Garage 242F09FB", -1369.251, -379.580, 3.000, -1.150},
  {0x54B80379, "Garage 54B80379", -2345.033, -3426.887, 8.569, 1.586},
  {0x5F5294A6, "Garage 5F5294A6", -2325.730, -5705.730, 3.259, 0.350},
}
local SPOTS_FILE = "spots.txt"
local REAL_RANGE = 15     -- m: you're in a garage when your car is this close to where the game parks
local SIDE_ROOM = 2.3     -- m: side by side, car centres closer than this will likely touch
local LENGTH_ROOM = 4.6   -- m: nose to tail, car centres closer than this will likely touch
-- property id -> {x, y, z, h}: where car #1 and car #2 go. Car #1's spot replaces the game's own (slotid_vehicle_0)
-- in the data mod, so both can sit side by side where they fit; without one, the game's own spot stays.
local spots1, spots = {}, {}
local lastResult          -- the last recording's result, shown on the menu page too (not every screen shows notes)

local function realAt(p)
  local best, bestD
  for _, r in ipairs(REAL) do
    local d = math.sqrt(dist2({x = r[3], y = r[4], z = r[5]}, p))
    if d <= REAL_RANGE and (not bestD or d < bestD) then best, bestD = r, d end
  end
  return best, bestD
end

local function saveSpots()
  local out = {"# Spots for the Two-Car Garages data mod: car1= (replaces the game's own spot) and spot= (car #2),",
    "# <property> <x> <y> <z> <heading> <name>: the car's position as the game gives it."}
  for _, r in ipairs(REAL) do
    local s1, s2 = spots1[r[1]], spots[r[1]]
    if s1 then out[#out + 1] = string.format("car1=0x%08X %.3f %.3f %.3f %.4f %s", r[1], s1.x, s1.y, s1.z, s1.h, r[2]) end
    if s2 then out[#out + 1] = string.format("spot=0x%08X %.3f %.3f %.3f %.4f %s", r[1], s2.x, s2.y, s2.z, s2.h, r[2]) end
  end
  vh.write_file(SPOTS_FILE, table.concat(out, "\n") .. "\n")
end

local function loadSpots()
  local text = vh.read_file(SPOTS_FILE)
  if not text then return end
  for key, id, x, y, z, h in text:gmatch("(%w+)=0x(%x+) (%S+) (%S+) (%S+) (%S+)") do
    id, x, y, z, h = tonumber(id, 16), tonumber(x), tonumber(y), tonumber(z), tonumber(h)
    local t = key == "car1" and spots1 or key == "spot" and spots
    if t and id and x and y and z and h then t[id] = {x = x, y = y, z = z, h = h} end
  end
end

local function spotCount()
  local n = 0
  for _ in pairs(spots) do n = n + 1 end
  return n
end

-- How far B stands from A, beside it and along it, by A's heading (forward is (-sin h, cos h), as
-- GET_ENTITY_FORWARD_VECTOR gives it).
local function apart(a, b)
  local dx, dy = b.x - a.x, b.y - a.y
  return math.abs(dx * math.cos(a.h) + dy * math.sin(a.h)), math.abs(-dx * math.sin(a.h) + dy * math.cos(a.h))
end

-- Sitting in car #1 or car #2 where it should park: its place and heading become that car's spot in this garage.
local function recordSpot(which)
  local v = myVehicle()
  if not v then
    lastResult = "Sit in car #" .. which .. " first, parked where it should go"
    return vh.notify("Two-Car: " .. lastResult)
  end
  local p = posOf(v)
  local r = realAt(p)
  if not r then
    lastResult = "Not in one of the game's 1-car garages (none within 15 m)"
    return vh.notify("Two-Car: " .. lastResult)
  end
  local here = {x = p.x, y = p.y, z = p.z, h = headingOf(v)}
  local game = {x = r[3], y = r[4], z = r[5], h = r[6]}
  if which == 1 then spots1[r[1]] = here else spots[r[1]] = here end
  saveSpots()
  local one, two = spots1[r[1]] or game, spots[r[1]]
  local against = spots1[r[1]] and "car #1's spot" or "the game's spot"
  if not two then
    lastResult = string.format("%s: car #1 spot saved. Now sit in car #2 and record it", r[2])
  else
    local side, along = apart(one, two)
    vh.log(string.format("Two-Car: %s (0x%08X): car #2 %.2f m beside and %.2f m along %s", r[2], r[1], side, along, against))
    if side < SIDE_ROOM and along < LENGTH_ROOM then
      lastResult = string.format("%s: saved, but car #2 is only %.1f m beside %s: they may touch%s", r[2], side, against,
        spots1[r[1]] and "" or ". Record car #1 too")
    else
      lastResult = string.format("%s: saved, car #2 is %.1f m beside and %.1f m along %s. Good", r[2], side, along, against)
    end
  end
  vh.log(string.format("Two-Car: car #%d spot for %s (0x%08X): %.3f %.3f %.3f %.4f", which, r[2], r[1], p.x, p.y, p.z, here.h))
  vh.notify("Two-Car: " .. lastResult)
end

-- ---- the menu ---------------------------------------------------------------------------------------------------

local page = vh.page("Two-Car Garages")
local garagePage = vh.page("Garage")
local build, showGarage

local function sizeIndex(r)
  for i, s in ipairs(SIZES) do if s >= r then return i end end
  return #SIZES
end

function showGarage(g)
  garagePage:clear()
  garagePage:title(g.name)
  garagePage:choice("Size across (m)", SIZES, sizeIndex(g.r), function(i)
    g.r = SIZES[i]
    save()
  end)
  -- Best on foot: getting out of a car inside the garage makes the game park that car there.
  garagePage:action("Set car #2 spot here (on foot)", function()
    local v = myVehicle()
    local e = v or me()
    local p = posOf(e)
    if not inside(g, p) then return say("that spot is outside %s; stand inside it", g.name) end
    local z = v and p.z or p.z - PED_HEIGHT
    g.spot = {x = p.x, y = p.y, z = z, h = headingOf(e)}
    save()
    if v then
      say("car #2 will come back here in %s. Getting out here makes the game park this car", g.name)
    else
      say("car #2 will come back here in %s, facing the way you face", g.name)
    end
  end)
  garagePage:action("Clear car #2 spot (use where it was left)", function()
    g.spot = nil
    save()
    say("car #2 comes back where it was left in %s", g.name)
  end)
  garagePage:action("Forget car #2", function()
    if not g.extra then return say("%s has no car #2", g.name) end
    say("%s: %s is no longer kept", g.name, carName(g.extra))
    g.extra, g.extraEnt = nil, nil
    save()
    showGarage(g)
  end)
  garagePage:action("Rename", function()
    vh.ask_text("Rename " .. g.name, g.name, function(text)
      text = cleanName(text)
      if text == "" then return say("a name needs a letter") end
      g.name = text
      save()
      build()
      showGarage(g)
    end)
  end)
  garagePage:action("Delete garage", function()
    for i, o in ipairs(garages) do if o == g then table.remove(garages, i) break end end
    save()
    build()
    vh.back()
    say("deleted %s", g.name)
  end)
  garagePage:info("Parked (the game's): " .. (g.game and carName(g.game) or "nothing yet"))
  garagePage:info("Car #2: " .. (g.extra and carName(g.extra) or "empty"))
  garagePage:info("Car #2 spot: " .. (g.spot and "set" or "where it was left"))
  garagePage:info(string.format("Middle: %.1f, %.1f, %.1f", g.x, g.y, g.z))
  garagePage:open()
end

local function addGarage()
  local v = myVehicle()
  local at = posOf(v or me())
  local already = garageAt(at)
  if already then return say("you're already in %s", already.name) end
  vh.ask_text("Name this garage", "Garage " .. (#garages + 1), function(text)
    text = cleanName(text)
    if text == "" then text = "Garage " .. (#garages + 1) end
    local g = {name = text, x = at.x, y = at.y, z = at.z, r = DEFAULT_SIZE}
    garages[#garages + 1] = g
    -- the car already parked here counts as the game's car
    local parked = findVehicle(at, DEFAULT_SIZE)
    if parked and parked ~= v and inside(g, posOf(parked)) then
      g.game, g.gameEnt = record(parked), parked
      say("added %s; %s counts as its parked car", g.name, carName(g.game))
    else
      say("added %s. Get in and out of the car parked here once, so it counts as the parked car", g.name)
    end
    save()
    build()
  end)
end

local spotsPage = vh.page("Spots")

local function buildSpots()
  spotsPage:clear()
  for _, r in ipairs(REAL) do
    local s1, s2 = spots1[r[1]], spots[r[1]]
    spotsPage:info(r[2] .. ": " .. (s1 and "car #1 set" or "car #1 the game's") .. ", " .. (s2 and "car #2 set" or "car #2 not yet"))
  end
end

function build()
  page:clear()
  page:action("Record car #1 spot (sit in car #1)", function() recordSpot(1) build() buildSpots() end)
  page:action("Record car #2 spot (sit in car #2)", function() recordSpot(2) build() buildSpots() end)
  if lastResult then page:info("Last: " .. lastResult) end
  page:info(string.format("Car #2 spots recorded: %d of %d garages (PAGEUP records car #2 too)", spotCount(), #REAL))
  page:link("Spots", spotsPage)
  page:action("Show my position", function()
    local e = myVehicle() or me()
    local p = posOf(e)
    vh.notify(string.format("Two-Car: %.2f, %.2f, %.2f, heading %.2f", p.x, p.y, p.z, headingOf(e)))
    vh.log(string.format("Two-Car: position %.3f %.3f %.3f %.4f", p.x, p.y, p.z, headingOf(e)))
  end)
  page:toggle("Show what happens (for testing)", notifyOn, function(on)
    notifyOn = on
    save()
  end)
  page:toggle("Stand-in car #2 (the 0.1 way)", standin, function(on)
    standin = on
    save()
    build()
  end)
  if not standin then return end
  page:action("Add this garage (stand in the middle)", addGarage)
  if #garages == 0 then page:info("No garages yet: drive into a 1-car garage and add it") end
  for _, g in ipairs(garages) do
    page:action(g.name .. (g.extra and " (2 cars)" or g.game and " (1 car)" or ""), function() showGarage(g) end)
  end
  page:info(#garages .. (#garages == 1 and " garage" or " garages") .. "; car #2 comes back when you return")
end
-- ---- every frame ------------------------------------------------------------------------------------------------

local driving, nextCheck = nil, 0
vh.on_frame(function()
  local now = vh.ticks()
  if now < nextCheck then return end
  nextCheck = now + CHECK_EVERY
  if not standin then return end
  local p = me()
  if not p then return end
  local v = myVehicle()
  if v ~= driving then
    if driving and exists(driving) then gotOut(driving) end
    if v then gotIn(v) end
    driving = v
    build()
  end
  local at = posOf(p)
  local loaded
  for _, g in ipairs(garages) do
    local d2 = dist2(g, at)
    if d2 > FAR * FAR then g.waitAway, g.tries = false, 0 end
    if g.extra and not g.waitAway and d2 <= NEAR * NEAR and (g.retryAt or 0) <= now and not exists(g.extraEnt) then
      if loaded == nil then loaded = vh.native("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY", p) end
      if loaded then spawnExtra(g, now) end
    end
  end
  if #watched > 0 then watchAll(now) end
end)

load()
loadSpots()
if savedSession == vh.session() then
  -- "Reload Lua mods" in the same run: car #2 may be standing there already, so wait until you've been away
  for _, g in ipairs(garages) do g.waitAway = true end
end
build()
buildSpots()
vh.hotkey("PAGEUP", function() recordSpot(2) build() buildSpots() end)
