-- Script: ServerScriptService/GolemSkills (yalnız server)
-- Meteor Golem skill döngüsünü işə salır (Modules/GolemSkills).
local GolemSkills = require(script.Parent:WaitForChild("Modules"):WaitForChild("GolemSkills"))
GolemSkills.Init()
