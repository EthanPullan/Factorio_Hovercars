-- The hover car is a copy of the base car with mech armor's flight rules.
-- Copying keeps the base car's graphics, sounds and stats until it has its own.

local collision_masks = data.raw["utility-constants"]["default"].default_collision_masks
local character = data.raw["character"]["character"]

local grid = {
  type = "equipment-grid",
  name = "hover-car-equipment-grid",
  width = 6,
  height = 6,
  equipment_categories = {"armor"}
}

local car = table.deepcopy(data.raw["car"]["car"])
car.name = "hover-car"
car.minable.result = "hover-car"
car.equipment_grid = grid.name
-- Same mask a character has while flying in mech armor: collides with nothing.
car.collision_mask = table.deepcopy(character.flying_collision_mask or collision_masks["character/flying"])
car.terrain_friction_modifier = 0 -- ground type does not change speed
car.friction_force = car.friction_force * 1.25
car.braking_force = car.braking_force * 1.4
car.has_belt_immunity = true
car.track_particle_triggers = nil -- no wheel dust or splashes
car.render_layer = "air-object" -- draw above the buildings it flies over

-- Landing: the game cannot change a car's picture by state, so the shadow is taken
-- off the car and drawn by control.lua, which slides it away in flight and back
-- under the car on landing. Directions become frames, so the script can pick one.
local shadow = {type = "animation", name = "hover-car-shadow", layers = {}}

local function without_shadows(animation)
  local layers = {}
  for _, layer in pairs(animation.layers) do
    if not layer.draw_as_shadow then table.insert(layers, layer) end
  end
  animation.layers = layers
end

for _, layer in pairs(car.animation.layers) do
  if layer.draw_as_shadow then
    local frames = table.deepcopy(layer)
    frames.frame_count = layer.direction_count
    frames.direction_count = nil
    frames.max_advance = nil
    -- The base car lists every sheet twice, once per wheel frame. Keep one of each.
    local seen, stripes = {}, {}
    for _, stripe in pairs(layer.stripes) do
      if not seen[stripe.filename] then
        seen[stripe.filename] = true
        table.insert(stripes, table.deepcopy(stripe))
      end
    end
    frames.stripes = stripes
    table.insert(shadow.layers, frames)
  end
end
without_shadows(car.animation)
without_shadows(car.turret_animation)
data:extend({shadow})

local item = table.deepcopy(data.raw["item-with-entity-data"]["car"])
item.name = "hover-car"
item.place_result = "hover-car"
item.order = "b[personal-transport]-c[hover-car]"
item.weight = 1 * tons -- same as mech armor: one per rocket

local recipe = table.deepcopy(data.raw["recipe"]["mech-armor"])
recipe.name = "hover-car"
recipe.results = {{type = "item", name = "hover-car", amount = 1}}
table.insert(recipe.ingredients, {type = "item", name = "car", amount = 1})

local technology = table.deepcopy(data.raw["technology"]["mech-armor"]) -- keeps its science packs
technology.name = "hover-car"
technology.icon = data.raw["technology"]["automobilism"].icon
technology.icon_size = data.raw["technology"]["automobilism"].icon_size
technology.prerequisites = {"mech-armor", "automobilism"}
technology.effects = {{type = "unlock-recipe", recipe = "hover-car"}}
technology.unit.count = 1000

-- Railgun version: the same car with a second gun, built from a hover car and a railgun.
-- A car's guns are fixed in its prototype, so the upgrade has to be a separate car.

local railgun_car = table.deepcopy(car)
railgun_car.name = "hover-car-railgun"
railgun_car.minable.result = "hover-car-railgun"
table.insert(railgun_car.guns, "railgun")

local railgun_item = table.deepcopy(item)
railgun_item.name = "hover-car-railgun"
railgun_item.place_result = "hover-car-railgun"
railgun_item.order = "b[personal-transport]-d[hover-car-railgun]"
railgun_item.icons = {
  {icon = item.icon},
  {icon = data.raw["gun"]["railgun"].icon, scale = 0.25, shift = {8, 8}}
}
railgun_item.icon = nil
railgun_car.icons = table.deepcopy(railgun_item.icons)
railgun_car.icon = nil

local railgun_recipe = {
  type = "recipe",
  name = "hover-car-railgun",
  enabled = false,
  energy_required = 10,
  ingredients = {
    {type = "item", name = "hover-car", amount = 1},
    {type = "item", name = "railgun", amount = 1}
  },
  results = {{type = "item", name = "hover-car-railgun", amount = 1}}
}
table.insert(data.raw["technology"]["railgun"].effects, {type = "unlock-recipe", recipe = "hover-car-railgun"})

data:extend({grid, car, item, recipe, technology, railgun_car, railgun_item, railgun_recipe})

-- Autonomous targeting: base game gun turrets, invisible and untouchable, that
-- control.lua keeps on top of the car, one for each of its guns.

local turret = table.deepcopy(data.raw["ammo-turret"]["gun-turret"])
local empty = {
  filename = "__core__/graphics/empty.png",
  width = 1,
  height = 1,
  direction_count = 1
}
turret.name = "hover-car-turret"
turret.localised_name = {"entity-name.hover-car"}
turret.hidden = true
turret.flags = {"placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable"}
turret.selectable_in_game = false
turret.minable = nil
turret.fast_replaceable_group = nil
turret.next_upgrade = nil
turret.corpse = nil
turret.dying_explosion = nil
turret.collision_mask = {layers = {}}
turret.is_military_target = false
turret.alert_when_attacking = false
turret.heating_energy = nil -- must not freeze on Aquilo
turret.circuit_connector = nil
turret.circuit_wire_max_distance = nil
turret.water_reflection = nil
turret.preparing_sound = nil
turret.folding_sound = nil
turret.graphics_set = {}
turret.folded_animation = empty
turret.preparing_animation = nil
turret.prepared_animation = nil
turret.attacking_animation = nil
turret.folding_animation = nil
turret.attack_parameters = table.deepcopy(data.raw["gun"]["vehicle-machine-gun"].attack_parameters)

local railgun_turret = table.deepcopy(turret)
railgun_turret.name = "hover-car-railgun-turret"
railgun_turret.localised_name = {"entity-name.hover-car-railgun"}
railgun_turret.attack_parameters = table.deepcopy(data.raw["gun"]["railgun"].attack_parameters)
railgun_turret.attack_parameters.health_penalty = -10 -- like the railgun turret, prefer healthy targets

-- A railgun shot damages everything in its line, which for a turret sitting on the
-- car would include the car. Automatic shots use this round, which only hits enemies.
-- control.lua trades normal railgun ammo for it as it loads the turret.
local railgun_round = table.deepcopy(data.raw["ammo"]["railgun-ammo"])
railgun_round.name = "hover-car-railgun-round"
railgun_round.localised_name = {"item-name.railgun-ammo"}
railgun_round.hidden = true
railgun_round.ammo_type.action.force = "enemy"

local spidertron_technology = data.raw["technology"]["spidertron"]
local targeting = {
  type = "technology",
  name = "hover-car-autonomous-targeting",
  icon = spidertron_technology.icon,
  icon_size = spidertron_technology.icon_size,
  prerequisites = {"hover-car", "spidertron"},
  effects = {
    {type = "nothing", effect_description = {"technology-effect.hover-car-autonomous-targeting"}}
  },
  unit = table.deepcopy(spidertron_technology.unit)
}
targeting.unit.count = 2000
-- Spidertron's science packs, plus any the hover car needs on top.
local has_pack = {}
for _, pack in pairs(targeting.unit.ingredients) do has_pack[pack[1]] = true end
for _, pack in pairs(technology.unit.ingredients) do
  if not has_pack[pack[1]] then table.insert(targeting.unit.ingredients, table.deepcopy(pack)) end
end

data:extend({turret, railgun_turret, railgun_round, targeting})

-- Bigger trunks for higher qualities. The game does not scale a car's inventory, so
-- each quality gets its own hidden car, which control.lua swaps in when one is placed.
-- The growth matches chests: 30% per level.
for _, base in pairs({car, railgun_car}) do
  for _, quality in pairs(data.raw["quality"]) do
    if quality.level > 0 then
      local bigger = table.deepcopy(base)
      local multiplier = quality.inventory_size_multiplier or quality.default_multiplier or 1 + 0.3 * quality.level
      bigger.name = base.name .. "-" .. quality.name
      bigger.localised_name = {"entity-name." .. base.name}
      bigger.localised_description = {"entity-description." .. base.name}
      bigger.inventory_size = math.floor(base.inventory_size * multiplier)
      bigger.placeable_by = {item = base.name, count = 1}
      bigger.hidden = true
      data:extend({bigger})
    end
  end
end
