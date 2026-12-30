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

local technology = table.deepcopy(data.raw["technology"]["mech-armor"]) -- keeps the research cost
technology.name = "hover-car"
technology.icon = data.raw["technology"]["automobilism"].icon
technology.icon_size = data.raw["technology"]["automobilism"].icon_size
technology.prerequisites = {"mech-armor", "automobilism"}
technology.effects = {{type = "unlock-recipe", recipe = "hover-car"}}

data:extend({grid, car, item, recipe, technology})
