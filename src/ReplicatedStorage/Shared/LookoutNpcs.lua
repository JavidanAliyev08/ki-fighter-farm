-- Resolve the two attendants from the place's own fighter catalog.
local sh=game.ReplicatedStorage.Shared
local builder=require(sh:WaitForChild("FighterBuilder"))
local look=require(game.ReplicatedStorage:WaitForChild("FighterLookPatch"))
local function rosterModel(key)
 local model=assert(builder.Build(key,1,CFrame.identity),key)
 model:RemoveTag("KFF_Fighter")
 look.Enhance(model)
 model:SetAttribute("RosterSource",key)
 for _,key in {"FighterId","Rig","KiColor"} do model:SetAttribute(key,nil) end
 for _,v in model:GetChildren() do
  if v:IsA("LayerCollector") or v.Name=="RarityRing" or v.Name=="Aura" then v:Destroy()
  elseif v:IsA("BasePart") then
   v.Anchored=true v.CanCollide=false v.CanTouch=false v.CanQuery=false
  end
 end
 model:ScaleTo(1) model:PivotTo(CFrame.identity)
 return model
end

local Npcs={}
Npcs.List={
 Piccolo={name="Piccolo",title="Fusion Master",color=Color3.fromRGB(168,244,125),scale=1.17,float=.6,lotus=true,source="ZarkonFinal"},
 Gohan={name="Gohan",title="Lookout Guide",color=Color3.fromRGB(255,204,117),scale=1.02,source="FlameDivineVexar"},
}
function Npcs.Build(id)
 return rosterModel(Npcs.List[id].source)
end
return Npcs
