-- Unlock the railgun hover car in saves that already researched railguns.
for _, force in pairs(game.forces) do
  force.reset_technology_effects()
end
