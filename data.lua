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
