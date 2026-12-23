local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Request = Remotes:WaitForChild("Request")
local DataUpdate = Remotes:WaitForChild("DataUpdate")
local TraderOpen = Remotes:WaitForChild("TraderOpen")

local Exchange=require(Shared:WaitForChild("KiExchange"))
local p=Players.LocalPlayer
local pg=p:WaitForChild("PlayerGui")
local screen=Instance.new("ScreenGui")
screen.Name="TraderUI" screen.DisplayOrder=40 screen.ResetOnSpawn=false screen.Enabled=false screen.Parent=pg
local rgb=Color3.fromHex
local cream="FFF5D9" local gold="FFCD58" local ink="091629" local mint="56F9C3"
local function rect(parent,name,x,y,w,h,tone,button)
 local v=Instance.new(button and "TextButton" or "Frame")
 v.Name=name v.Position=UDim2.fromOffset(x,y) v.Size=UDim2.fromOffset(w,h)
 v.BackgroundColor3=rgb(tone) v.BorderSizePixel=0
 if button then v.Text="" end
 v.Parent=parent
 Instance.new("UICorner",v).CornerRadius=UDim.new(0,11)
 local stroke=Instance.new("UIStroke",v) stroke.Color=rgb(ink) stroke.Thickness=2.5 stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
 return v
end
local function label(parent,s,x,y,w,h,tone,size,left)
 local v=Instance.new("TextLabel")
 v.Text=s v.Font=Enum.Font.FredokaOne v.TextColor3=rgb(tone) v.TextSize=size
 v.TextXAlignment=left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
 v.Position=UDim2.fromOffset(x,y) v.Size=UDim2.fromOffset(w,h) v.BackgroundTransparency=1 v.Parent=parent
 local line=Instance.new("UIStroke",v) line.Color=rgb(ink) line.Thickness=size>=20 and 1.85 or 1.25
 v.TextTruncate=Enum.TextTruncate.AtEnd
 return v
end
local function button(parent,name,x,y,w,h,tone,txt)
 local b=rect(parent,name,x,y,w,h,tone,true)
 local gr=Instance.new("UIGradient",b) gr.Rotation=90 gr.Color=ColorSequence.new(Color3.new(1,1,1),Color3.new(.7,.75,.86))
 local l=label(b,txt,3,0,w-6,h,"FFFFFF",21)
 return b,l
end
local panel=rect(screen,"Exchange",0,0,572,456,"172B48")
panel.AnchorPoint=Vector2.new(.5,.5) panel.Position=UDim2.fromScale(.5,.5)
local scale=Instance.new("UIScale",panel)
local function resize()
 local v=workspace.CurrentCamera.ViewportSize
 scale.Scale=math.min(1,(v.X-20)/572,(v.Y-68)/456)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
local header=rect(panel,"Header",0,0,572,57,"079C87")
label(header,"KI EXCHANGE",20,1,395,54,"FFFFFF",30,true)
local close=button(header,"Close",521,8,41,41,"F45456","X")
local fighters=button(panel,"Fighters",15,69,265,42,"19BB9A","Fighters")
local capsules=button(panel,"Capsules",292,69,265,42,"39547C","Capsules")
local tip=label(panel,"",17,116,538,25,"BDDDF5",16)
local list=Instance.new("ScrollingFrame")
list.Name="Offers" list.Position=UDim2.fromOffset(14,147) list.Size=UDim2.fromOffset(544,222)
list.BackgroundTransparency=1 list.BorderSizePixel=0 list.ScrollBarThickness=5 list.ScrollBarImageColor3=rgb(mint)
list.CanvasSize=UDim2.new() list.Parent=panel
local empty=label(panel,"",20,158,532,192,cream,20) empty.TextWrapped=true empty.TextTruncate=Enum.TextTruncate.None
local totalLabel=label(panel,"",18,381,280,33,gold,24,true)
local hint=label(panel,"",18,416,289,23,"C0E9FF",15,true)
local sell,sellText=button(panel,"Sell",312,385,243,55,"10BF92","Review")
local data,mode={}, "Fighters"
local chosen,entries={},{}
local busy,checking=false,false
local fmt=Config.FormatKi or Config.FormatNumber
local function selection()
 local total,order=0,{}
 for _,r in entries do
  if chosen[r.uid] then total+=r.value table.insert(order,r) end
 end
 return order,total
end
local function summary()
 local order,total=selection()
 totalLabel.Text=fmt(total).." Ki"
 hint.Text=checking and "Tap again to sell permanently" or (#order.." selected")
 sellText.Text=busy and "Selling..." or checking and "Confirm sale" or "Review sale"
 sell.BackgroundColor3=rgb(checking and "E87238" or (#order==0 and "405875" or "13B58C"))
end
local function show()
 for _,v in list:GetChildren() do v:Destroy() end
 local isF=mode=="Fighters"
 fighters.BackgroundColor3=rgb(isF and "18C69E" or "435C7C")
 capsules.BackgroundColor3=rgb(not isF and "18C69E" or "435C7C")
 tip.Text=isF and "Only unplaced, unarmed E-rank fighters without traits or Zenkai." or "Unopened capsules sell for half their shop price."
 entries=Exchange.list(data,mode)
 empty.Visible=#entries==0
 empty.Text=isF and "No spare fighters yet.\nYour active team stays on the farm." or "No unopened capsules.\nVisit Capsule Market to pick one up."
 list.CanvasSize=UDim2.fromOffset(0,math.max(0,#entries*61+4))
 for i,r in entries do
  local row=rect(list,"Offer",4,4+(i-1)*61,529,53,chosen[r.uid] and "137B70" or "263E60",true)
  local check=label(row,chosen[r.uid] and "✓" or "+",5,0,38,53,mint,26)
  label(row,r.name,49,2,310,28,cream,20,true)
  label(row,r.sub,49,29,300,20,"B7DAF9",15,true)
  label(row,fmt(r.value).." Ki",361,0,155,53,gold,20)
  row.Activated:Connect(function()
   if busy then return end
   checking=false
   chosen[r.uid]=not chosen[r.uid]
   row.BackgroundColor3=rgb(chosen[r.uid] and "137B70" or "263E60")
   check.Text=chosen[r.uid] and "✓" or "+"
   summary()
  end)
 end
 summary()
end
local function switch(tab)
 if busy then return end
 mode=tab chosen={} checking=false
 list.CanvasPosition=Vector2.zero
 show()
end
fighters.Activated:Connect(function() switch("Fighters") end)
capsules.Activated:Connect(function() switch("Capsules") end)
close.Activated:Connect(function() screen.Enabled=false checking=false end)
sell.Activated:Connect(function()
 if busy then return end
 local order,total=selection()
 if #order<1 or #order>100 then hint.Text="Select 1 to 100 items" return end
 if not checking then checking=true summary() return end
 busy=true summary()
 local ok,res=pcall(Request.InvokeServer,Request,"ExchangeSelection",mode,order,total)
 busy=false checking=false chosen={}
 show()
 if ok and res and res.ok then
  totalLabel.Text="+"..fmt(res.value).." Ki"
  hint.Text="Sold "..res.sold
 else
  tip.Text=ok and res and res.msg or "Try again in a moment."
 end
end)
TraderOpen.OnClientEvent:Connect(function()
 resize() switch("Fighters") screen.Enabled=true
end)
local lastKiMult=1
local function signature(d)
 local a={}
 for _,r in Exchange.list(d,mode) do table.insert(a,table.concat({r.uid,r.id,r.name,r.sub,r.value},"/")) end
 return table.concat(a,"|")
end
DataUpdate.OnClientEvent:Connect(function(d)
 if type(d)~="table" or not d.Inventory then return end
 local mult=Config.KiMult()
 local changed=screen.Enabled and not busy and (signature(data)~=signature(d) or mult~=lastKiMult)
 lastKiMult=mult
 data=d
 if changed then switch(mode) end
end)
