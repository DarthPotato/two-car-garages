-- Tests for mod/main.lua, run offline: lua tools/test.lua

local MAIN = "Two-Car Garages"
local CAR_A, CAR_B, CAR_C = 0x1001, 0x1002, 0x1003
local GARAGE = {x = 100, y = 200, z = 10}

-- The fake GET_CLOSEST_VEHICLE: the nearest vehicle in the world within the radius (not deleted).
local function closestVehicles()
  fake.natives["VEHICLE::GET_CLOSEST_VEHICLE"] = function(at, radius)
    local best, bestD
    for _, e in ipairs(fake.entities) do
      if e.kind == "vehicle" and not e.deleted then
        local dx, dy, dz = e.pos.x - at.x, e.pos.y - at.y, e.pos.z - at.z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d <= radius and (not bestD or d < bestD) then best, bestD = e, d end
      end
    end
    return best
  end
end

local function models()
  fake.models[CAR_A] = {name = "alpha", kind = "vehicle", parts = {1, 2}}
  fake.models[CAR_B] = {name = "bravo", kind = "vehicle", parts = {3}}
  fake.models[CAR_C] = {name = "charlie", kind = "vehicle", parts = {}}
  closestVehicles()
end

-- The stand-in tests: the 0.1 stand-in turned on (off by default since 0.2.0).
local function setup()
  models()
  fake.files["twocar.txt"] = "version=1\nstandin=1\n"
  fake.load("mod")
end

local function hasLabel(text)
  for _, l in ipairs(fake.labels(MAIN)) do if l:find(text, 1, true) then return true end end
  return false
end

local function at(dx, dy, dz) return {x = GARAGE.x + (dx or 0), y = GARAGE.y + (dy or 0), z = GARAGE.z + (dz or 0)} end
local function moveTo(pos) fake.player.pos = {x = pos.x, y = pos.y, z = pos.z} end
local function wait(ms) fake.frame(math.ceil((ms or 300) / fake.frame_ms) + 1) end

-- Drive V to POS and get out there.
local function park(v, pos)
  moveTo(v.pos)
  fake.enter(v)
  wait()
  v.pos = {x = pos.x, y = pos.y, z = pos.z}
  moveTo(pos)
  wait()
  fake.enter(nil)
  wait()
end

local function addGarage(name)
  moveTo(GARAGE)
  fake.select(MAIN, "Add this garage (stand in the middle)")
  fake.answer(name or "Home")
end

local function goAway() moveTo(at(1000, 0, 0)); wait() end
local function comeBack() moveTo(at(20, 0, 0)); wait() end
local function spawnedOf(model)
  local t = {}
  for _, e in ipairs(fake.spawned) do if e.model == model then t[#t + 1] = e end end
  return t
end

test("adding a garage saves it, and the car parked there counts as the game's", function()
  setup()
  fake.vehicle(CAR_A, at(1, 0, 0), 0, {1, 2})
  addGarage("Port Gellhorn")
  ok(fake.noted("added Port Gellhorn; alpha counts as its parked car"), "note")
  ok(fake.files["twocar.txt"]:find("garage=100.000 200.000 10.000 6 %- Port Gellhorn"), "garage line")
  ok(fake.files["twocar.txt"]:find("game=1 0x1001 101.000 200.000"), "game car line")
  ok(hasLabel("Port Gellhorn (1 car)"), "listed")
end)

test("a second car parked makes the first one car #2, and car #2 comes back after you leave", function()
  setup()
  addGarage()
  local a = fake.vehicle(CAR_A, at(50, 0, 0), 0, {1, 2, 7})
  local b = fake.vehicle(CAR_B, at(60, 0, 0), 0, {3})
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  ok(fake.noted("Home: bravo is parked, alpha is car #2"), "the swap note")
  ok(fake.files["twocar.txt"]:find("extra=1 0x1001 98.500 200.000 10.000 0.0000 =1,2,7"), "car #2 saved with parts")
  -- the game clears both away while you're gone; car #2 comes back where it was left, with its parts
  a.deleted, b.deleted = true, true
  goAway()
  comeBack()
  local back = spawnedOf(CAR_A)
  eq(#back, 1, "car #2 spawned once")
  eq(back[1].pos.x, 98.5, "x")
  eq(back[1].pos.z, 10.5, "a little above the floor")
  table.sort(back[1].parts)
  eq(table.concat(back[1].parts, ","), "1,2,7", "parts")
  ok(fake.noted("car #2 (alpha) is back in Home"), "note")
  wait(2000)
  eq(#spawnedOf(CAR_A), 1, "still once")
end)

test("car #2 waits for the ground to load", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  a.deleted = true
  goAway()
  fake.collision = false
  comeBack()
  eq(#spawnedOf(CAR_A), 0, "not before the ground loads")
  fake.collision = true
  wait()
  eq(#spawnedOf(CAR_A), 1, "after")
end)

test("a car #2 that's still standing there isn't spawned twice", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  goAway()
  comeBack()
  eq(#spawnedOf(CAR_A), 0, "a is still there")
end)

test("car #2 comes back at the garage's car #2 spot when it has one", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  moveTo(at(0, -2.5, 1))          -- standing there: a ped's position is about 1 m up
  fake.player.heading = 1.25
  fake.select(MAIN, "Home (2 cars)")
  fake.select("Home", "Set car #2 spot here (on foot)")
  ok(fake.noted("car #2 will come back here in Home, facing the way you face"), "note")
  a.deleted = true
  goAway()
  comeBack()
  local back = spawnedOf(CAR_A)[1]
  ok(back, "spawned")
  eq(back.pos.y, 197.5, "at the spot")
  eq(back.pos.z, 10.5, "on the floor, plus a little")
  eq(back.heading, 1.25, "facing the spot's way")
end)

test("setting the spot from a car warns that getting out parks it", function()
  setup()
  addGarage()
  local c = fake.vehicle(CAR_C, at(0, -2.5, 0))
  moveTo(c.pos)
  fake.enter(c)
  wait()
  fake.select(MAIN, "Home")
  fake.select("Home", "Set car #2 spot here (on foot)")
  ok(fake.noted("Getting out here makes the game park this car"), "warned")
  ok(fake.files["twocar.txt"]:find(" 100.000,197.500,10.000,0.0000 Home"), "the car's own place")
end)

test("a car standing on car #2's spot holds it back, and you're told after 5 tries", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  a.deleted = true
  goAway()
  b.pos = at(-1.0, 0, 0)  -- the game puts its own car back right where car #2 stood
  comeBack()
  wait(6000)
  eq(#spawnedOf(CAR_A), 0, "not on top of it")
  ok(fake.noted("car #2's spot in Home is taken by another car"), "told")
end)

test("getting in car #2 and out again in the garage swaps which car is which", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  park(a, at(-1.6, 0.5, 0))   -- shuffle car #2 a little
  ok(fake.noted("Home: alpha is parked, bravo is car #2"), "swapped")
  ok(fake.files["twocar.txt"]:find("game=1 0x1001"), "a is the game's")
  ok(fake.files["twocar.txt"]:find("extra=1 0x1002"), "b is car #2")
  ok(not fake.noted("is full"), "nothing pushed out")
end)

test("driving car #2 away empties its place", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  park(a, at(300, 0, 0))
  ok(fake.noted("car #2 (alpha) left Home"), "note")
  ok(not fake.files["twocar.txt"]:find("extra="), "no car #2")
  ok(fake.files["twocar.txt"]:find("game=1 0x1002"), "b still the game's")
end)

test("a third car pushes the oldest out", function()
  setup()
  addGarage()
  local a, b, c = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0)), fake.vehicle(CAR_C, at(70, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  park(c, at(0, 2, 0))
  ok(fake.noted("Home is full: alpha is no longer kept"), "note")
  ok(fake.files["twocar.txt"]:find("game=1 0x1003"), "c is the game's")
  ok(fake.files["twocar.txt"]:find("extra=1 0x1002"), "b is car #2")
end)

test("after a restart, car #2 comes back, and the game's car (never touched) is pushed to car #2 correctly", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  fake.restart()   -- a new run: the world is empty; the game puts its own car (b) back itself
  local b2 = fake.vehicle(CAR_B, at(1.5, 0, 0))
  comeBack()
  eq(#spawnedOf(CAR_A), 1, "car #2 back after the restart")
  -- park a new car c: b (the game's, which the mod never saw get in) becomes car #2, a is pushed out
  local c = fake.vehicle(CAR_C, at(30, 0, 0))
  park(c, at(0, 2.5, 0))
  ok(fake.noted("Home: charlie is parked, bravo is car #2"), "b is car #2")
  ok(fake.noted("Home is full: alpha is no longer kept"), "a pushed out")
  b2.deleted = true
  goAway()
  comeBack()
  eq(#spawnedOf(CAR_B), 1, "b comes back as car #2")
end)

test("the game's car can't be found: no second copy until you've been away", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  fake.restart()
  fake.natives["VEHICLE::GET_CLOSEST_VEHICLE"] = function() return nil end  -- the native doesn't work
  local b2 = fake.vehicle(CAR_B, at(1.5, 0, 0))
  comeBack()
  -- without the native, a counts as gone: it comes back (once)
  eq(#spawnedOf(CAR_A), 1, "spawned without a check")
  local c = fake.vehicle(CAR_C, at(30, 0, 0))
  park(c, at(0, 2.5, 0))
  wait(3000)
  eq(#spawnedOf(CAR_B), 0, "b is standing there: no copy while you're here")
  b2.deleted = true
  goAway()
  comeBack()
  eq(#spawnedOf(CAR_B), 1, "after you've been away it comes back")
end)

test("Reload Lua mods doesn't put a second car #2 next to the first", function()
  setup()
  addGarage()
  local a, b = fake.vehicle(CAR_A, at(50, 0, 0)), fake.vehicle(CAR_B, at(60, 0, 0))
  park(a, at(-1.5, 0, 0))
  park(b, at(1.5, 0, 0))
  fake.natives["VEHICLE::GET_CLOSEST_VEHICLE"] = function() return nil end
  fake.reload()
  wait(3000)
  eq(#spawnedOf(CAR_A), 0, "no copy")
end)

test("the save file survives a restart, and odd lines are kept", function()
  setup()
  addGarage("Shed")
  fake.files["twocar.txt"] = fake.files["twocar.txt"] .. "future=1\n"
  fake.restart()
  ok(hasLabel("Shed"), "garage back")
  fake.select(MAIN, "Show what happens (for testing)")
  ok(fake.files["twocar.txt"]:find("future=1"), "kept")
  ok(fake.files["twocar.txt"]:find("notify=0"), "toggle saved")
end)

test("a car #2 spot outside the garage is refused", function()
  setup()
  addGarage()
  moveTo(at(30, 0, 0))
  fake.select(MAIN, "Home")
  fake.select("Home", "Set car #2 spot here (on foot)")
  ok(fake.noted("that spot is outside Home"), "refused")
  ok(fake.files["twocar.txt"]:find(" %- Home"), "no spot saved")
end)

-- ---- 0.2.0: car #2 spots for the data mod ----

local SEVENTH = {x = -1407.621, y = -694.612, z = 2.171}   -- 7th Ave Garage, the game's spot

test("the stand-in is off by default: parking two cars does nothing", function()
  models()
  fake.load("mod")
  ok(not hasLabel("Add this garage"), "no stand-in items")
  local a = fake.vehicle(CAR_A, at(50, 0, 0))
  park(a, at(0, 0, 0))
  eq(fake.files["twocar.txt"], nil, "nothing saved")
end)

test("recording car #2's spot in 7th Ave Garage saves it for the data mod", function()
  models()
  fake.load("mod")
  local b = fake.vehicle(CAR_B, {x = SEVENTH.x + 2.6 * math.cos(-2.96), y = SEVENTH.y + 2.6 * math.sin(-2.96), z = 2.77}, 0.12)
  moveTo(b.pos)
  fake.enter(b)
  wait()
  ok(fake.press("PAGEUP"), "hotkey")
  ok(fake.noted("7th Ave Garage: saved, car #2 is 2.6 m beside and 0.0 m along the game's spot. Good"), fake.last_note())
  ok(fake.files["spots.txt"]:find("spot=0xD11302F8 %-1410.178 %-695.082 2.770 0.1200 7th Ave Garage"), fake.files["spots.txt"])
  ok(hasLabel("Car #2 spots recorded: 1 of 18"), "count on the page")
  ok(hasLabel("Last: 7th Ave Garage: saved"), "the result on the page")
  fake.restart()
  ok(hasLabel("Car #2 spots recorded: 1 of 18"), "kept after a restart")
end)

test("car #2 too close to the game's spot: saved, with a warning to record car #1 too", function()
  models()
  fake.load("mod")
  -- where you squeezed the hustler on 2026-12-17: 1.9 m beside, 1.5 m along
  local b = fake.vehicle(CAR_B, {x = -1406.032, y = -692.812, z = 2.555}, 0.1254)
  moveTo(b.pos)
  fake.enter(b)
  wait()
  fake.select(MAIN, "Record car #2 spot (sit in car #2)")
  ok(fake.noted("only 1.9 m beside the game's spot: they may touch. Record car #1 too"), fake.last_note())
end)

test("both cars recorded where they fit: car #1's spot replaces the game's, and the gap is between the two", function()
  models()
  fake.load("mod")
  -- Port Gellhorn Station Garage, 2026-12-17: car #2 1.3 m from the game's spot; car #1 on the other side
  local two = fake.vehicle(CAR_B, {x = -6628.901, y = 3658.276, z = 4.649}, 3.2716)
  local one = fake.vehicle(CAR_A, {x = -6626.60, y = 3660.30, z = 4.65}, 3.2716)
  moveTo(two.pos); fake.enter(two); wait()
  fake.select(MAIN, "Record car #2 spot (sit in car #2)")
  ok(fake.noted("Record car #1 too"), fake.last_note())
  fake.enter(nil); wait()
  moveTo(one.pos); fake.enter(one); wait()
  fake.select(MAIN, "Record car #1 spot (sit in car #1)")
  ok(fake.last_note():find("Port Gellhorn Station Garage: saved, car #2 is 2.%d m beside and %d.%d m along car #1's spot. Good"), fake.last_note())
  ok(fake.files["spots.txt"]:find("car1=0x6B73F22B %-6626.600 3660.300 4.650 3.2716 Port Gellhorn Station Garage"), fake.files["spots.txt"])
  ok(fake.files["spots.txt"]:find("spot=0x6B73F22B %-6628.901 3658.276"), "car #2 kept")
  fake.restart()
  ok(fake.page("Spots").items[14].label:find("Port Gellhorn Station Garage: car #1 set, car #2 set", 1, true), "both on the Spots page")
end)

test("recording needs a car, in one of the game's garages", function()
  models()
  fake.load("mod")
  moveTo(SEVENTH)
  fake.press("PAGEUP")
  ok(fake.noted("Sit in car #2 first"), "on foot")
  local b = fake.vehicle(CAR_B, {x = 0, y = 0, z = 0})
  moveTo(b.pos)
  fake.enter(b)
  wait()
  fake.press("PAGEUP")
  ok(fake.noted("Not in one of the game's 1-car garages"), "elsewhere")
  eq(fake.files["spots.txt"], nil, "nothing saved")
end)
