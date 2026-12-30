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
