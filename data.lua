-- The jet car is a copy of the base car with mech armor's flight rules.
-- Copying keeps the base car's gun, lights, sounds and stats.

local collision_masks = data.raw["utility-constants"]["default"].default_collision_masks
local character = data.raw["character"]["character"]

local grid = {
  type = "equipment-grid",
  name = "jet-car-equipment-grid",
  width = 6,
  height = 6,
  equipment_categories = {"armor"}
}

local car = table.deepcopy(data.raw["car"]["car"])
car.name = "jet-car"
car.minable.result = "jet-car"
car.equipment_grid = grid.name
car.max_health = 1000 -- the game adds 30% per quality level
-- Same mask a character has while flying in mech armor: collides with nothing.
car.collision_mask = table.deepcopy(character.flying_collision_mask or collision_masks["character/flying"])
car.terrain_friction_modifier = 0 -- ground type does not change speed
car.friction_force = car.friction_force * 1.25
car.braking_force = car.braking_force * 1.4
car.has_belt_immunity = true
car.track_particle_triggers = nil -- no wheel dust or splashes
car.render_layer = "air-object" -- draw above the buildings it flies over

-- Pictures. Frame sizes and shifts are listed in graphics/jet-car-sheets.json. Every
-- sheet has 8 columns and starts facing north, turning clockwise.
local GRAPHICS = "__jet-car__/graphics/jet-car-"

local function sheet(name, width, height, shift)
  return {
    filename = GRAPHICS .. name .. ".png",
    priority = "low",
    width = width,
    height = height,
    scale = 0.5,
    shift = shift,
    line_length = 8
  }
end

-- Landing: the game cannot change a car's picture by state, so the shadow is taken
-- off the car and drawn by control.lua, which slides it away in flight and back
-- under the car on landing. Directions become frames, so the script can pick one.
local shadow = {type = "animation", name = "jet-car-shadow", layers = {}}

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
local turret_layers = {}
for _, layer in pairs(car.turret_animation.layers) do
  if not layer.draw_as_shadow then table.insert(turret_layers, layer) end
end
car.turret_animation.layers = turret_layers

local hull = sheet("hull", 211, 175, util.by_pixel(2.25, -8.75))
local hull_mask = sheet("hull-mask", 186, 148, util.by_pixel(2, -2))
hull_mask.apply_runtime_tint = true
for _, layer in pairs({hull, hull_mask}) do
  layer.direction_count = 64
  layer.repeat_count = 2 -- the car's lights need the same number of frames
end
car.animation = {layers = {hull, hull_mask}}
car.icon = GRAPHICS .. "icon.png"
car.icon_size = 64

-- Moving parts, also drawn by control.lua, which picks the frame:
--   gear and its colour mask: 8 steps for each direction, from folded to wheels down
--   glow of the jet and rings: 4 flickering frames for each direction
-- An animation can have 255 frames at most, so each part is split into four, with 16
-- directions each. There are two of those in a file.
local function moving_part(name, width, height, shift, frames_per_direction)
  local frame_count = 16 * frames_per_direction
  for quarter = 0, 3 do
    local animation = sheet(name .. "-" .. math.floor(quarter / 2) + 1, width, height, shift)
    animation.type = "animation"
    animation.name = "jet-car-" .. name .. "-" .. quarter
    animation.frame_count = frame_count
    animation.y = quarter % 2 * frame_count / animation.line_length * height
    if name == "glow" then
      animation.blend_mode = "additive"
      animation.draw_as_glow = true
    end
    data:extend({animation})
  end
end

data:extend({shadow})
moving_part("gear", 229, 179, util.by_pixel(2.25, -4.25), 8)
moving_part("gear-mask", 225, 173, util.by_pixel(2.25, -4.25), 8)
moving_part("glow", 337, 239, util.by_pixel(2.25, -8.25), 4)

local item = table.deepcopy(data.raw["item-with-entity-data"]["car"])
item.name = "jet-car"
item.icon = car.icon
item.icon_size = car.icon_size
item.place_result = "jet-car"
item.order = "b[personal-transport]-c[jet-car]"
item.weight = 1 * tons -- same as mech armor: one per rocket

local recipe = table.deepcopy(data.raw["recipe"]["mech-armor"])
recipe.name = "jet-car"
recipe.results = {{type = "item", name = "jet-car", amount = 1}}
table.insert(recipe.ingredients, {type = "item", name = "car", amount = 1})

local technology = table.deepcopy(data.raw["technology"]["mech-armor"]) -- keeps its science packs
technology.name = "jet-car"
technology.icon = GRAPHICS .. "technology.png"
technology.icon_size = 256
technology.prerequisites = {"mech-armor", "automobilism"}
technology.effects = {{type = "unlock-recipe", recipe = "jet-car"}}
technology.unit.count = 1000

-- Railgun version: the same car with a second gun, built from a jet car and a railgun.
-- A car's guns are fixed in its prototype, so the upgrade has to be a separate car.

local railgun_car = table.deepcopy(car)
railgun_car.name = "jet-car-railgun"
railgun_car.minable.result = "jet-car-railgun"
table.insert(railgun_car.guns, "railgun")

local railgun_item = table.deepcopy(item)
railgun_item.name = "jet-car-railgun"
railgun_item.place_result = "jet-car-railgun"
railgun_item.order = "b[personal-transport]-d[jet-car-railgun]"
railgun_item.icons = {
  {icon = item.icon},
  {icon = data.raw["gun"]["railgun"].icon, scale = 0.25, shift = {8, 8}}
}
railgun_item.icon = nil
railgun_car.icons = table.deepcopy(railgun_item.icons)
railgun_car.icon = nil

local railgun_recipe = {
  type = "recipe",
  name = "jet-car-railgun",
  enabled = false,
  energy_required = 10,
  ingredients = {
    {type = "item", name = "jet-car", amount = 1},
    {type = "item", name = "railgun", amount = 1}
  },
  results = {{type = "item", name = "jet-car-railgun", amount = 1}}
}

-- A technology picture made of the car's with a smaller one in its corner.
local function car_icons(technology_name)
  local corner = data.raw["technology"][technology_name]
  return {
    {icon = technology.icon, icon_size = technology.icon_size},
    {icon = corner.icon, icon_size = corner.icon_size, scale = 0.25, shift = {32, 32}}
  }
end

local railgun_technology = {
  type = "technology",
  name = "jet-car-railgun",
  icons = car_icons("railgun"),
  prerequisites = {"jet-car", "railgun"},
  effects = {{type = "unlock-recipe", recipe = "jet-car-railgun"}},
  unit = table.deepcopy(data.raw["technology"]["railgun"].unit)
}
railgun_technology.unit.count = 1000

data:extend({
  grid, car, item, recipe, technology,
  railgun_car, railgun_item, railgun_recipe, railgun_technology
})

-- Autonomous targeting: base game gun turrets, invisible and untouchable, that
-- control.lua keeps on top of the car, one for each of its guns.

local turret = table.deepcopy(data.raw["ammo-turret"]["gun-turret"])
local empty = {
  filename = "__core__/graphics/empty.png",
  width = 1,
  height = 1,
  direction_count = 1
}
turret.name = "jet-car-turret"
turret.localised_name = {"entity-name.jet-car"}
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
railgun_turret.name = "jet-car-railgun-turret"
railgun_turret.localised_name = {"entity-name.jet-car-railgun"}
railgun_turret.attack_parameters = table.deepcopy(data.raw["gun"]["railgun"].attack_parameters)
railgun_turret.attack_parameters.health_penalty = -10 -- like the railgun turret, prefer healthy targets

-- A railgun shot damages everything in its line, which for a turret sitting on the
-- car would include the car. Automatic shots use this round, which only hits enemies.
-- control.lua trades normal railgun ammo for it as it loads the turret.
local railgun_round = table.deepcopy(data.raw["ammo"]["railgun-ammo"])
railgun_round.name = "jet-car-railgun-round"
railgun_round.localised_name = {"item-name.railgun-ammo"}
railgun_round.hidden = true
railgun_round.ammo_type.action.force = "enemy"

local spidertron_technology = data.raw["technology"]["spidertron"]
local targeting = {
  type = "technology",
  name = "jet-car-autonomous-targeting",
  icons = car_icons("gun-turret"),
  prerequisites = {"jet-car", "spidertron"},
  effects = {
    {type = "nothing", effect_description = {"technology-effect.jet-car-autonomous-targeting"}}
  },
  unit = table.deepcopy(spidertron_technology.unit)
}
targeting.unit.count = 2000
-- Spidertron's science packs, plus any the jet car needs on top.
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

-- Remote control: the game's own spidertron remote, which control.lua also answers for
-- jet cars. Its button normally waits for the spidertron research, so this adds one
-- that comes with the jet car's. The custom inputs report the remote's mouse buttons.
local spidertron_remote = data.raw["spidertron-remote"]["spidertron-remote"]

local remote_technology = {
  type = "technology",
  name = "jet-car-remote",
  icons = {
    {icon = technology.icon, icon_size = technology.icon_size},
    {icon = spidertron_remote.icon, icon_size = 64, scale = 1, shift = {32, 32}}
  },
  prerequisites = {"jet-car"},
  effects = {
    {type = "nothing", effect_description = {"technology-effect.jet-car-remote"}}
  },
  unit = table.deepcopy(technology.unit)
}
remote_technology.unit.count = 500

local shortcut = table.deepcopy(data.raw["shortcut"]["give-spidertron-remote"])
shortcut.name = "jet-car-remote"
shortcut.localised_name = {"shortcut-name.jet-car-remote"}
shortcut.technology_to_unlock = "jet-car-remote"

local function mouse_button(name, control)
  return {type = "custom-input", name = name, key_sequence = "", linked_game_control = control}
end

data:extend({
  remote_technology, shortcut,
  mouse_button("jet-car-select", "select-for-blueprint"),
  mouse_button("jet-car-send", "use-item"),
  mouse_button("jet-car-send-next", "alternative-use-item")
})
