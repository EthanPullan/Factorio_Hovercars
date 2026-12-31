-- Runs after other mods, so that the fusion drive is as fast as the best fuel in the game,
-- at the best quality: legendary nuclear fuel, unless a mod adds something better.

local best_quality = 0
for _, quality in pairs(data.raw["quality"]) do
  best_quality = math.max(best_quality, quality.level)
end

local function is_car_fuel(item)
  for _, category in pairs(item.fuel_categories or {}) do
    if category == "chemical" then return true end
  end
  return false
end

-- A fuel gains 30% of its bonus with each quality level, unless it says otherwise.
local function at_best_quality(multiplier, bonus)
  return multiplier + best_quality * (bonus or 0.3 * math.max(0, multiplier - 1))
end

local reactor = data.raw["item"]["jet-car-fusion-reactor"]
local acceleration, top_speed = 1, 1
for item_type in pairs(defines.prototypes.item) do
  for _, item in pairs(data.raw[item_type] or {}) do
    if is_car_fuel(item) then
      acceleration = math.max(acceleration, at_best_quality(
        item.fuel_acceleration_multiplier or 1, item.fuel_acceleration_multiplier_quality_bonus
      ))
      top_speed = math.max(top_speed, at_best_quality(
        item.fuel_top_speed_multiplier or 1, item.fuel_top_speed_multiplier_quality_bonus
      ))
    end
  end
end
reactor.fuel_acceleration_multiplier = acceleration
reactor.fuel_top_speed_multiplier = top_speed

-- The jet tank's hidden turrets sit on top of it, so a shell or pellet would hit the tank on
-- its way out. Automatic shots use copies of these rounds that fly past the player's own
-- things. control.lua trades the normal ammo for them as it loads the turrets.

local function fly_past_friends(ammo_types)
  local found = false
  local function visit(part)
    if type(part) ~= "table" then return end
    if part.type == "projectile" and data.raw["projectile"][part.projectile] then
      local name = "jet-tank-" .. part.projectile
      if not data.raw["projectile"][name] then
        local projectile = table.deepcopy(data.raw["projectile"][part.projectile])
        projectile.name = name
        projectile.hidden = true
        projectile.force_condition = "not-friend"
        data:extend({projectile})
      end
      part.projectile = name
      found = true
      return
    end
    for _, inner in pairs(part) do visit(inner) end
  end
  visit(ammo_types)
  return found
end

local rounds = {}
for _, ammo in pairs(data.raw["ammo"]) do
  if not ammo.hidden and (ammo.ammo_category == "cannon-shell" or ammo.ammo_category == "shotgun-shell") then
    local round = table.deepcopy(ammo)
    round.name = "jet-tank-round-" .. ammo.name
    round.localised_name = ammo.localised_name or {"item-name." .. ammo.name}
    round.hidden = true
    round.auto_recycle = false
    if fly_past_friends(round.ammo_type) then table.insert(rounds, round) end
  end
end
if rounds[1] then data:extend(rounds) end

-- Tells control.lua about each artillery shot, for the jet tank's effects.
for _, ammo in pairs(data.raw["ammo"]) do
  if ammo.ammo_category == "artillery-shell" then
    local function add_event(part)
      if type(part) ~= "table" then return end
      if part.type == "artillery" and part.projectile then
        local effects = part.source_effects or {}
        if effects.type then effects = {effects} end
        table.insert(effects, {type = "script", effect_id = "jet-tank-artillery"}) -- last, after the game's own flash
        part.source_effects = effects
        return
      end
      for _, inner in pairs(part) do add_event(inner) end
    end
    add_event(ammo.ammo_type)
  end
end
