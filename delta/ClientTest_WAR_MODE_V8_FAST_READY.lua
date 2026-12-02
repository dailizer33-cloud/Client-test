-- Client-test | Delta Android Tablet Touch Panel V7 HOLD SCREEN (UI prototype)
-- Touch-only controls; no mouse or keyboard drag support. Responsive viewport clamping.
-- Independent floating controls. Execute through Delta as a standalone LocalScript.
-- FIRE delegates to the equipped Tool:Activate(); no game-specific remotes are called.
-- RELOAD is available only if the equipped Tool exposes a BindableEvent named Reload.
-- Each control window has its own drag handle, lock, and hide action.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Teams = game:GetService("Teams")

local player = Players.LocalPlayer
if not player then return end -- Render UI even if the executor reports TouchEnabled=false.

local env = (type(getgenv) == "function" and getgenv()) or _G
local KEY = "__CLIENT_TEST_DELTA_TOUCH_PANEL_V7_HOLD_SCREEN"
local old = env[KEY]
if type(old) == "table" and type(old.Stop) == "function" then pcall(old.Stop) end

local S = {alive=true, connections={}, windows={}, positions={}, tool=nil, lastFire=0, crosshairSize=18, crosshairOn=true, buttonBindings={}, inputBindings={}, bindingErrors={}}
env[KEY] = S

local C = {
    green=Color3.fromRGB(75,255,75),
    orange=Color3.fromRGB(255,153,35),
    yellow=Color3.fromRGB(255,218,65),
    white=Color3.fromRGB(245,250,246),
    dark=Color3.fromRGB(13,19,18),
    greenDark=Color3.fromRGB(24,66,43),
    off=Color3.fromRGB(48,55,54),
    steel=Color3.fromRGB(25,35,34),
    red=Color3.fromRGB(255,48,48),
}
local function track(c)
    if c then table.insert(S.connections,c) end
    return c
end
local function bindButton(button,callback,key)
    if not button or not button:IsA("GuiButton") then
        table.insert(S.bindingErrors,"button missing")
        return nil
    end
    local ok,connection=pcall(function() return button.Activated:Connect(callback) end)
    if not ok or not connection then
        table.insert(S.bindingErrors,button.Name)
        return nil
    end
    local bindingKey=key or button.Name
    S.buttonBindings[bindingKey]=(S.buttonBindings[bindingKey] or 0)+1
    return track(connection)
end
local function bindInput(object,eventName,callback)
    if not object then
        table.insert(S.bindingErrors,"input object missing")
        return nil
    end
    local ok,connection=pcall(function() return object[eventName]:Connect(callback) end)
    if not ok or not connection then
        table.insert(S.bindingErrors,object.Name.."."..eventName)
        return nil
    end
    S.inputBindings[object.Name.."."..eventName]=(S.inputBindings[object.Name.."."..eventName] or 0)+1
    return track(connection)
end
local function make(class, props, parent)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",{CornerRadius=UDim.new(0,r or 6)},o) end
local function outline(o,color)
    make("UIStroke",{Color=color or C.green,Thickness=2,Transparency=0.02},o)
end
local function gradient(o,top,bottom,rotation)
    make("UIGradient",{Rotation=rotation or 90,Color=ColorSequence.new(top,bottom)},o)
end
local function textStyle(o,size,color)
    o.Font=Enum.Font.GothamBold
    o.TextSize=size or 14
    o.TextColor3=color or C.white
    o.TextStrokeColor3=Color3.new(0,0,0)
    o.TextStrokeTransparency=0.15
    o.TextWrapped=true
end

local gui=make("ScreenGui",{
    Name="ClientTestDeltaTouchPanelV7",ResetOnSpawn=false,IgnoreGuiInset=true,
    DisplayOrder=10000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
})
S.gui=gui
-- Delta-friendly GUI parenting: prefer executor UI container, then CoreGui, then PlayerGui.
local guiParented=false
if type(gethui)=="function" then
    local success,container=pcall(gethui)
    if success and container then
        guiParented=pcall(function() gui.Parent=container end) and gui.Parent~=nil
    end
end
if not guiParented then
    local success=pcall(function() gui.Parent=CoreGui end)
    guiParented=success and gui.Parent~=nil
end
if not guiParented then
    local container=player:FindFirstChildOfClass("PlayerGui")
    if container then
        guiParented=pcall(function() gui.Parent=container end) and gui.Parent~=nil
    else
        track(player.ChildAdded:Connect(function(child)
            if child:IsA("PlayerGui") and not guiParented then
                local ok=pcall(function() gui.Parent=child end)
                guiParented=ok and gui.Parent~=nil
                if guiParented and S.Check then task.defer(S.Check) end
            end
        end))
    end
end


local function viewport()
    local cam=workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(900,650)
end
local function clampPos(x,y,w,h)
    local v=viewport()
    return UDim2.fromOffset(math.clamp(x,4,math.max(4,v.X-w-4)),math.clamp(y,4,math.max(4,v.Y-h-4)))
end

-- Match the original TAYJAY main-panel scale reference (700x490 base design).
-- Compact factor keeps the detached V7 controls visually proportional to that main UI.
local function applyMainTayjayScale(object)
    local scaler=make("UIScale",{Name="MainTayjayScale",Scale=0.72},object)
    local function updateScale()
        local v=viewport()
        local responsive=math.clamp(math.min(v.X/850,v.Y/620),0.48,1)
        scaler.Scale=0.72*responsive
    end
    updateScale()
    local cam=workspace.CurrentCamera
    if cam then
        track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end
    return scaler
end

-- V7 tactical identity strip (decorative HUD; no game-state claims).
local brand=make("Frame",{Name="TacticalBrand",Size=UDim2.fromOffset(214,52),Position=UDim2.fromOffset(12,12),BackgroundColor3=Color3.fromRGB(8,15,12),BorderSizePixel=0},gui)
round(brand,6); outline(brand,C.green); gradient(brand,Color3.fromRGB(31,55,39),Color3.fromRGB(5,10,8),90)
applyMainTayjayScale(brand)
local brandTitle=make("TextLabel",{Size=UDim2.new(1,-12,0,27),Position=UDim2.fromOffset(6,2),BackgroundTransparency=1,Text="TAYJAY  -  WAR MODE"},brand)
textStyle(brandTitle,16,C.green)
local brandSub=make("TextLabel",{Size=UDim2.new(1,-12,0,17),Position=UDim2.fromOffset(6,29),BackgroundTransparency=1,Text="V7  •  TACTICAL TOUCH CONTROL"},brand)
textStyle(brandSub,9,C.yellow)
local hudTag=make("TextButton",{Name="HudTag",Size=UDim2.fromOffset(174,26),Position=UDim2.new(0.5,-87,0,12),BackgroundColor3=Color3.fromRGB(9,16,14),BorderSizePixel=0,Text="CHECK READY",AutoButtonColor=true},gui)
round(hudTag,5); outline(hudTag,C.green); textStyle(hudTag,10,C.green)
applyMainTayjayScale(hudTag)

local function equipped()
    local ch=player.Character
    return ch and ch:FindFirstChildOfClass("Tool") or nil
end
local function reloadEvent(tool)
    if not tool then return nil end
    local e=tool:FindFirstChild("Reload",true)
    if e and e:IsA("BindableEvent") then return e end
    return nil
end

local function createWindow(id,label,accent,x,y,w,h)
    local card=make("Frame",{
        Name=id.."Window",Size=UDim2.fromOffset(w,h),Position=clampPos(x,y,w,h),
        BackgroundColor3=C.dark,BorderSizePixel=0,Active=true
    },gui)
    round(card,8); outline(card,accent); gradient(card,Color3.fromRGB(29,39,37),Color3.fromRGB(7,11,11),90)
    applyMainTayjayScale(card)
    local head=make("Frame",{
        Name="Header",Size=UDim2.new(1,0,0,36),BackgroundColor3=C.steel,
        BorderSizePixel=0
    },card)
    round(head,8)
    local title=make("TextLabel",{
        Name="DragHandle",Size=UDim2.new(1,-78,1,0),Position=UDim2.fromOffset(9,0),
        Text=label,TextXAlignment=Enum.TextXAlignment.Left,Active=true
    },head)
    textStyle(title,12,accent)
    local lock=make("TextButton",{
        Name="Lock",Size=UDim2.fromOffset(34,30),Position=UDim2.new(1,-73,0,3),
        Text="UN",BackgroundColor3=C.yellow,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(lock,10,C.dark); round(lock,5)
    local hide=make("TextButton",{
        Name="Hide",Size=UDim2.fromOffset(32,30),Position=UDim2.new(1,-35,0,3),
        Text="×",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(hide,14,C.white); round(hide,5)

    local action=make("TextButton",{
        Name="Action",Size=UDim2.new(1,-12,1,-44),Position=UDim2.fromOffset(6,40),
        Text=label,BackgroundColor3=Color3.fromRGB(24,35,31),BorderSizePixel=0,AutoButtonColor=true
    },card)
    textStyle(action,16,C.white); round(action,6); outline(action,accent); gradient(action,Color3.fromRGB(38,57,47),Color3.fromRGB(10,16,15),90)

    local win={id=id,frame=card,action=action,lock=lock,hidden=false,locked=false,width=w,height=h}
    S.windows[id]=win
    bindButton(lock,function()
        win.locked=not win.locked
        lock.Text=win.locked and "LK" or "UN"
        lock.BackgroundColor3=win.locked and C.green or C.yellow
    end))
    bindButton(hide,function()
        win.hidden=true; card.Visible=false
    end))

    local dragging,touchInput,start,p0=false,nil,nil,nil
    track(title.InputBegan:Connect(function(i)
        if win.locked or i.UserInputType~=Enum.UserInputType.Touch then return end
        if dragging then return end
        dragging=true; touchInput=i; start=Vector2.new(i.Position.X,i.Position.Y); p0=card.Position
    end))
    track(UserInputService.TouchMoved:Connect(function(i)
        if not dragging or win.locked or i~=touchInput or not start or not p0 then return end
        local now=Vector2.new(i.Position.X,i.Position.Y)
        local d=now-start
        card.Position=clampPos(p0.X.Offset+d.X,p0.Y.Offset+d.Y,win.width,win.height)
    end))
    track(UserInputService.TouchEnded:Connect(function(i)
        if i==touchInput then
            dragging=false; touchInput=nil; start=nil; p0=nil
        end
    end))
    return win
end

-- Separate, independently movable windows; staggered down the left edge.
local fireW=createWindow("FIRE","TACTICAL FIRE",C.green,12,78,132,86)
local reloadW=createWindow("RELOAD","RELOAD",C.orange,12,172,132,70)
local crossW=createWindow("CROSSHAIR","CROSSHAIR",C.yellow,12,250,132,70)
local sizeDownW=createWindow("SIZE_DOWN","SIGHT SIZE −",C.green,12,328,96,64)
local sizeUpW=createWindow("SIZE_UP","SIGHT SIZE +",C.green,116,328,96,64)
local stopW=createWindow("STOP","STOP ALL",C.red,12,400,132,68)
fireW.action.TextSize=22
fireW.action.BackgroundColor3=Color3.fromRGB(32,18,17)
outline(fireW.action,C.red)

-- UI prototype only: no character hitbox resizing, combat targeting, or auto firing.
local hitboxW=createWindow("AUTO_HITBOX","AUTO HITBOX • CONTROL",C.green,220,78,286,244)
hitboxW.action:Destroy()
hitboxW.action=nil
local hitboxState={enabled=false,size=1.0,teamFilter="ENEMY"}
S.hitboxSettings=hitboxState
local function hitboxButton(name,label,y,color)
    local b=make("TextButton",{Name=name,Size=UDim2.new(1,-18,0,44),Position=UDim2.fromOffset(9,y),BackgroundColor3=Color3.fromRGB(24,34,31),BorderSizePixel=0,AutoButtonColor=true,Text=label},hitboxW.frame)
    round(b,5); outline(b,color); gradient(b,Color3.fromRGB(37,53,45),Color3.fromRGB(12,18,17),90); textStyle(b,13,C.white)
    return b
end
local hitboxToggle=hitboxButton("HitboxToggle","◉  AUTO HITBOX     OFF",40,C.green)
local hitboxSize=hitboxButton("HitboxSize","⌖  HITBOX DISPLAY SIZE   1.0x",92,C.yellow)
local hitboxTeam=hitboxButton("EnemyFilter","♙  TEAM FILTER     ENEMY",144,C.orange)
local hitboxNote=make("TextLabel",{Name="PrototypeNote",Size=UDim2.new(1,-18,0,34),Position=UDim2.fromOffset(9,196),BackgroundColor3=Color3.fromRGB(20,29,26),BorderSizePixel=0,Text="TARGET STATUS  •  VISUAL PREVIEW ONLY\nNO TARGET LOCK OR AUTO FIRE",TextWrapped=true},hitboxW.frame)
round(hitboxNote,5); outline(hitboxNote,C.steel); textStyle(hitboxNote,9,C.yellow)
bindButton(hitboxToggle,function()
    hitboxState.enabled=not hitboxState.enabled
    hitboxToggle.Text="AUTO HITBOX  "..(hitboxState.enabled and "ON" or "OFF")
    hitboxToggle.BackgroundColor3=hitboxState.enabled and C.green or C.off
end))
bindButton(hitboxSize,function()
    hitboxState.size=hitboxState.size+0.25
    if hitboxState.size>2.5 then hitboxState.size=0.5 end
    hitboxSize.Text=string.format("DISPLAY SIZE  %.2fx",hitboxState.size)
end))
local teamFilterOptions={"ENEMY","ALLY","ALL"}
bindButton(hitboxTeam,function()
    local current=table.find(teamFilterOptions,hitboxState.teamFilter) or 1
    current=(current%#teamFilterOptions)+1
    hitboxState.teamFilter=teamFilterOptions[current]
    hitboxTeam.Text="TEAM FILTER  "..hitboxState.teamFilter
end))

-- Hold Screen: press-and-hold touch pad to temporarily take camera control.
-- This only rotates the local camera while the touch is held; it does not target or affect other players.
local holdW=createWindow("HOLD_SCREEN","HOLD SCREEN • TOUCH",C.yellow,220,340,286,142)
holdW.action:Destroy()
holdW.action=nil

local holdState={enabled=false,active=false,touch=nil,camera=nil,oldType=nil,oldSubject=nil,baseCFrame=nil,start=nil}
S.holdSettings=holdState

local holdToggle=make("TextButton",{
    Name="HoldOn",Size=UDim2.new(1,-18,0,44),Position=UDim2.fromOffset(9,38),
    BackgroundColor3=C.off,BorderSizePixel=0,Text="HOLD ON  •  OFF"
},holdW.frame)
round(holdToggle,6); outline(holdToggle,C.green); textStyle(holdToggle,13,C.white)

local holdPad=make("TextButton",{
    Name="PressAndHold",Size=UDim2.new(1,-18,0,50),Position=UDim2.fromOffset(9,90),
    BackgroundColor3=Color3.fromRGB(38,48,43),BorderSizePixel=0,
    Text="PRESS & HOLD  ↔  DRAG VIEW"
},holdW.frame)
round(holdPad,6); outline(holdPad,C.yellow); textStyle(holdPad,12,C.white)

local function finishHold()
    if not holdState.active then return end
    holdState.active=false
    holdState.touch=nil
    local camera=holdState.camera
    if camera and camera.Parent then
        pcall(function()
            camera.CameraType=holdState.oldType or Enum.CameraType.Custom
            if holdState.oldSubject then camera.CameraSubject=holdState.oldSubject end
        end)
    end
    holdState.camera=nil
    holdState.oldType=nil
    holdState.oldSubject=nil
    holdState.baseCFrame=nil
    holdState.start=nil
    holdPad.Text="PRESS & HOLD  ↔  DRAG VIEW"
    holdPad.BackgroundColor3=Color3.fromRGB(38,48,43)
end

bindButton(holdToggle,function()
    holdState.enabled=not holdState.enabled
    if not holdState.enabled then finishHold() end
    holdToggle.Text="HOLD ON  •  "..(holdState.enabled and "ON" or "OFF")
    holdToggle.BackgroundColor3=holdState.enabled and C.greenDark or C.off
end))

bindInput(holdPad,"InputBegan",function(input)
    if not holdState.enabled or holdState.active then return end
    if input.UserInputType~=Enum.UserInputType.Touch then return end
    local camera=workspace.CurrentCamera
    if not camera then return end
    holdState.active=true
    holdState.touch=input
    holdState.camera=camera
    holdState.oldType=camera.CameraType
    holdState.oldSubject=camera.CameraSubject
    holdState.baseCFrame=camera.CFrame
    holdState.start=Vector2.new(input.Position.X,input.Position.Y)
    camera.CameraType=Enum.CameraType.Scriptable
    holdPad.Text="HOLDING  •  MOVE FINGER TO LOOK"
    holdPad.BackgroundColor3=C.greenDark
end))

track(UserInputService.TouchMoved:Connect(function(input)
    if not holdState.active or input~=holdState.touch then return end
    local camera=holdState.camera
    if not camera or not camera.Parent or not holdState.baseCFrame or not holdState.start then
        finishHold()
        return
    end
    local now=Vector2.new(input.Position.X,input.Position.Y)
    local delta=now-holdState.start
    local sensitivity=0.004
    local pitch=math.clamp(-delta.Y*sensitivity,-1.25,1.25)
    local yaw=-delta.X*sensitivity
    camera.CFrame=holdState.baseCFrame*CFrame.Angles(pitch,yaw,0)
end))

track(UserInputService.TouchEnded:Connect(function(input)
    if holdState.active and input==holdState.touch then finishHold() end
end))

-- Team Display panel: brighter tablet controls; Team 1 and Team 2 are independent ON/OFF toggles.
local teamDisplayW=createWindow("TEAM_DISPLAY","SQUAD VISIBILITY",C.yellow,12,478,220,188)
teamDisplayW.action:Destroy()
teamDisplayW.action=nil
local displayState={team1=false,team2=false,targetName=true}
S.displaySettings=displayState
local refreshTeamVisuals
local function makeDisplayButton(key,label,color,y)
    local on=displayState[key]
    local b=make("TextButton",{
        Name=key,Size=UDim2.new(1,-14,0,44),Position=UDim2.fromOffset(7,y),
        BackgroundColor3=on and color or C.off,BorderSizePixel=0,
        AutoButtonColor=false,Text=label.."  "..(on and "ON" or "OFF")
    },teamDisplayW.frame)
    round(b,8); outline(b,color)
    textStyle(b,13,C.white)
    local gradient=make("UIGradient",{
        Rotation=90,
        Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,on and color or C.off),
            ColorSequenceKeypoint.new(1,on and color:Lerp(C.dark,0.18) or C.dark)
        })
    },b)
    local function refresh()
        local enabled=displayState[key]
        b.Text=label.."  "..(enabled and "ON" or "OFF")
        b.BackgroundColor3=enabled and color or C.off
        gradient.Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,enabled and color or C.off),
            ColorSequenceKeypoint.new(1,enabled and color:Lerp(C.dark,0.18) or C.dark)
        })
    end
    bindButton(b,function()
        displayState[key]=not displayState[key]
        refresh()
        if refreshTeamVisuals then refreshTeamVisuals() end
    end))
    return b
end
local team1Button=makeDisplayButton("team1","TEAM 1 AURA",C.green,31)
local team2Button=makeDisplayButton("team2","TEAM 2 AURA",C.orange,80)
makeDisplayButton("targetName","TARGET NAME",C.yellow,129)

-- Automatically map the first two actual game teams (alphabetical by name).
-- If Teams service is empty, derive the list from current players' Team properties.
local function getOrderedTeams()
    local found={}
    for _,t in ipairs(Teams:GetTeams()) do
        if t and not table.find(found,t) then table.insert(found,t) end
    end
    if #found<2 then
        for _,p in ipairs(Players:GetPlayers()) do
            local t=p.Team
            if t and not table.find(found,t) then table.insert(found,t) end
        end
    end
    table.sort(found,function(a,b) return string.lower(a.Name)<string.lower(b.Name) end)
    return found
end

local teamAuraColor={[1]=C.green,[2]=C.orange}
local teamList=getOrderedTeams()
local teamIndex={}
local visualObjects={}
local playerVisualConnections={}
local function rebuildTeamIndex()
    teamList=getOrderedTeams()
    teamIndex={}
    for i,t in ipairs(teamList) do
        if i<=2 then teamIndex[t]=i end
    end
    team1Button.Text="TEAM 1 • "..(teamList[1] and teamList[1].Name or "NOT FOUND").."  "..(displayState.team1 and "ON" or "OFF")
    team2Button.Text="TEAM 2 • "..(teamList[2] and teamList[2].Name or "NOT FOUND").."  "..(displayState.team2 and "ON" or "OFF")
end

local function clearPlayerVisuals(p)
    local oldVisual=visualObjects[p]
    if oldVisual then
        for _,obj in ipairs(oldVisual) do
            if obj and obj.Parent then pcall(function() obj:Destroy() end) end
        end
    end
    visualObjects[p]=nil
end

local function applyPlayerVisuals(p)
    clearPlayerVisuals(p)
    if not S.alive or p.Parent~=Players then return end
    local index=teamIndex[p.Team]
    if not index then return end
    local auraEnabled=(index==1 and displayState.team1) or (index==2 and displayState.team2)
    local nameEnabled=displayState.targetName
    if not auraEnabled and not nameEnabled then return end

    local character=p.Character
    if not character then return end
    local head=character:FindFirstChild("Head")
    if not head then return end
    local color=teamAuraColor[index]
    local created={}

    if auraEnabled then
        local h=Instance.new("Highlight")
        h.Name="ClientTestTeamAura"
        h.Adornee=character
        h.FillColor=color
        h.OutlineColor=color
        h.FillTransparency=0.72
        h.OutlineTransparency=0.05
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent=character
        table.insert(created,h)
    end

    if nameEnabled then
        local billboard=Instance.new("BillboardGui")
        billboard.Name="ClientTestTeamName"
        billboard.Adornee=head
        billboard.Size=UDim2.fromOffset(164,28)
        billboard.StudsOffset=Vector3.new(0,2.65,0)
        billboard.AlwaysOnTop=true
        billboard.MaxDistance=100
        billboard.Parent=gui

        local label=Instance.new("TextLabel")
        label.Name="Name"
        label.Size=UDim2.fromScale(1,1)
        label.BackgroundTransparency=1
        label.BorderSizePixel=0
        label.Text=p.DisplayName.."  ["..(p.Team and p.Team.Name or "TEAM").."]"
        label.TextColor3=color
        label.TextStrokeColor3=Color3.new(0,0,0)
        label.TextStrokeTransparency=0
        label.Font=Enum.Font.GothamBlack
        label.TextSize=14
        label.TextTruncate=Enum.TextTruncate.AtEnd
        label.Parent=billboard
        table.insert(created,billboard)
    end
    visualObjects[p]=created
end

refreshTeamVisuals=function()
    rebuildTeamIndex()
    for _,p in ipairs(Players:GetPlayers()) do
        applyPlayerVisuals(p)
    end
end

local function watchPlayer(p)
    if playerVisualConnections[p] then return end
    playerVisualConnections[p]={}
    local function addConnection(c)
        table.insert(playerVisualConnections[p],c)
        track(c)
    end
    addConnection(p.CharacterAdded:Connect(function()
        task.defer(function()
            if not S.alive then return end
            local ch=p.Character
            if ch then
                addConnection(ch.ChildAdded:Connect(function(child)
                    if child.Name=="Head" and S.alive then refreshTeamVisuals() end
                end))
            end
            if S.alive then refreshTeamVisuals() end
        end)
    end))
    addConnection(p:GetPropertyChangedSignal("Team"):Connect(function()
        if S.alive then refreshTeamVisuals() end
    end))
    if p.Character then
        task.defer(function()
            if S.alive then refreshTeamVisuals() end
        end)
    end
end

for _,p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
track(Players.PlayerAdded:Connect(function(p)
    watchPlayer(p)
    task.defer(function() if S.alive then refreshTeamVisuals() end end)
end))
track(Players.PlayerRemoving:Connect(function(p)
    clearPlayerVisuals(p)
    local list=playerVisualConnections[p]
    if list then
        for _,c in ipairs(list) do
            if c.Connected then pcall(function() c:Disconnect() end) end
        end
    end
    playerVisualConnections[p]=nil
    task.defer(function() if S.alive then refreshTeamVisuals() end end)
end))
track(Teams.ChildAdded:Connect(function()
    if S.alive then refreshTeamVisuals() end
end))
track(Teams.ChildRemoved:Connect(function()
    if S.alive then refreshTeamVisuals() end
end))
refreshTeamVisuals()

-- Responsive tablet layout: touch targets stay separated in both orientations.
-- Reflow only when orientation changes; manual dragging remains respected otherwise.
local lastLandscape=nil
local function resizeWindow(win,w,h)
    win.width,win.height=w,h
    win.frame.Size=UDim2.fromOffset(w,h)
    if win.action and win.action.Parent then
        win.action.Size=UDim2.new(1,-12,1,-44)
    end
end
local function layoutTablet()
    local v=viewport()
    local landscape=v.X>v.Y
    lastLandscape=landscape

    local smallW=148
    local smallH=90
    local x1,x2=12,170
    local panelW=math.clamp(math.floor(v.X*0.31),240,286)
    local panelX=x2+smallW+12
    local teamX=panelX+panelW+12
    local teamW=math.clamp(v.X-teamX-8,180,220)

    resizeWindow(fireW,smallW,92)
    resizeWindow(reloadW,smallW,smallH)
    resizeWindow(crossW,smallW,smallH)
    resizeWindow(stopW,smallW,smallH)
    resizeWindow(sizeDownW,112,90)
    resizeWindow(sizeUpW,112,90)
    resizeWindow(hitboxW,panelW,246)
    resizeWindow(holdW,panelW,150)
    resizeWindow(teamDisplayW,teamW,196)

    fireW.frame.Position=clampPos(x1,78,smallW,92)
    reloadW.frame.Position=clampPos(x2,78,smallW,smallH)
    crossW.frame.Position=clampPos(x1,174,smallW,smallH)
    stopW.frame.Position=clampPos(x2,174,smallW,smallH)
    sizeDownW.frame.Position=clampPos(x1,276,112,90)
    sizeUpW.frame.Position=clampPos(x1+120,276,112,90)

    if landscape then
        hitboxW.frame.Position=clampPos(panelX,78,panelW,246)
        holdW.frame.Position=clampPos(panelX,340,panelW,150)
        teamDisplayW.frame.Position=clampPos(teamX,78,teamW,196)
    else
        -- Portrait tablets retain the same three-column touch layout where width allows.
        hitboxW.frame.Position=clampPos(panelX,78,panelW,244)
        holdW.frame.Position=clampPos(panelX,340,panelW,142)
        teamDisplayW.frame.Position=clampPos(teamX,78,teamW,188)
    end
end
layoutTablet()

-- Restore dock: hidden windows can be shown individually without moving others.
local dock=make("Frame",{
    Name="RestoreDock",Size=UDim2.fromOffset(208,236),Position=UDim2.new(1,-216,0,70),
    BackgroundColor3=C.dark,BorderSizePixel=0,Visible=false
},gui)
round(dock,7); outline(dock,C.yellow); gradient(dock,Color3.fromRGB(28,40,36),Color3.fromRGB(7,12,11),90)
applyMainTayjayScale(dock)
local dockTitle=make("TextLabel",{
    Size=UDim2.new(1,-8,0,24),Position=UDim2.fromOffset(4,2),Text="RESTORE WINDOWS"
},dock)
textStyle(dockTitle,12,C.yellow)
local restoreButtons={}
local order={"FIRE","RELOAD","CROSSHAIR","SIZE_DOWN","SIZE_UP","STOP","TEAM_DISPLAY","AUTO_HITBOX","HOLD_SCREEN"}
for i,id in ipairs(order) do
    local b=make("TextButton",{
        Size=UDim2.fromOffset(88,30),
        Position=UDim2.fromOffset(i%2==1 and 6 or 102,28+math.floor((i-1)/2)*34),
        Text=id,BackgroundColor3=C.greenDark,BorderSizePixel=0,AutoButtonColor=true
    },dock)
    textStyle(b,10,C.white); round(b,5); outline(b,C.green); gradient(b,Color3.fromRGB(33,59,42),Color3.fromRGB(10,20,15),90)
    restoreButtons[id]=b
    track(b.Activated:Connect(function()
        local win=S.windows[id]
        if win then win.hidden=false; win.frame.Visible=true end
    end))
end
local dockToggle=make("TextButton",{
    Name="WINDOWS",Size=UDim2.fromOffset(104,38),Position=UDim2.new(1,-112,1,-48),
    Text="☷  WINDOWS",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
},gui)
textStyle(dockToggle,11,C.white); round(dockToggle,5); outline(dockToggle,C.yellow); gradient(dockToggle,Color3.fromRGB(255,169,45),Color3.fromRGB(109,45,12),90)
applyMainTayjayScale(dockToggle)
bindButton(dockToggle,function() dock.Visible=not dock.Visible end))

-- Keep every floating control reachable after orientation or viewport changes.
local function fitObject(obj)
    if not obj or not obj.Parent then return end
    local p=obj.AbsolutePosition
    local s=obj.AbsoluteSize
    obj.Position=clampPos(p.X,p.Y,s.X,s.Y)
end
local function fitAll()
    local v=viewport()
    local landscape=v.X>v.Y
    if lastLandscape~=nil and landscape~=lastLandscape then layoutTablet() end
    for _,win in pairs(S.windows) do fitObject(win.frame) end
    fitObject(dock)
    fitObject(dockToggle)
end
local cameraViewportConnection
local function bindCamera()
    if cameraViewportConnection then
        pcall(function() cameraViewportConnection:Disconnect() end)
        cameraViewportConnection=nil
    end
    local cam=workspace.CurrentCamera
    if cam then
        cameraViewportConnection=track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitAll))
    end
    task.defer(fitAll)
end
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera))
bindCamera()

local cross=make("Frame",{
    Name="Crosshair",Size=UDim2.fromOffset(S.crosshairSize,S.crosshairSize),
    Position=UDim2.new(0.5,-S.crosshairSize/2,0.5,-S.crosshairSize/2),
    BackgroundTransparency=1,BorderSizePixel=0
},gui)
applyMainTayjayScale(cross)
local function drawCrosshair()
    for _,c in ipairs(cross:GetChildren()) do c:Destroy() end
    local n=S.crosshairSize
    make("Frame",{Size=UDim2.fromOffset(2,n),Position=UDim2.new(0.5,-1,0,0),BackgroundColor3=C.yellow,BorderSizePixel=0},cross)
    make("Frame",{Size=UDim2.fromOffset(n,2),Position=UDim2.new(0,0,0.5,-1),BackgroundColor3=C.yellow,BorderSizePixel=0},cross)
    cross.Size=UDim2.fromOffset(n,n)
    cross.Position=UDim2.new(0.5,-n/2,0.5,-n/2)
end
drawCrosshair()

local function status(w,msg,color)
    if w and w.action and w.action.Parent then
        w.action.Text=msg
        w.action.TextColor3=color or C.white
    end
end
local function fire()
    local tool=equipped()
    if not tool then status(fireW,"NO TOOL",C.orange); return end
    if os.clock()-S.lastFire<0.16 then status(fireW,"WAIT",C.yellow); return end
    S.lastFire=os.clock()
    local success=pcall(function() tool:Activate() end)
    status(fireW,success and "FIRE SENT" or "FIRE ERROR",success and C.green or C.orange)
end
local function reload()
    local event=reloadEvent(equipped())
    if not event then status(reloadW,"NOT SUPPORTED",C.yellow); return end
    local success=pcall(function() event:Fire() end)
    status(reloadW,success and "RELOAD SENT" or "RELOAD ERROR",success and C.green or C.orange)
end
bindButton(fireW.action,fire,"FIRE_ACTION")
bindButton(reloadW.action,reload,"RELOAD_ACTION")
bindButton(crossW.action,function()
    S.crosshairOn=not S.crosshairOn; cross.Visible=S.crosshairOn
    status(crossW,S.crosshairOn and "CROSSHAIR ON" or "CROSSHAIR OFF",C.yellow)
end,"CROSSHAIR_ACTION")
bindButton(sizeDownW.action,function()
    S.crosshairSize=math.clamp(S.crosshairSize-2,10,36); drawCrosshair()
    status(sizeDownW,"SIZE "..S.crosshairSize,C.green)
end,"SIZE_DOWN_ACTION")
bindButton(sizeUpW.action,function()
    S.crosshairSize=math.clamp(S.crosshairSize+2,10,36); drawCrosshair()
    status(sizeUpW,"SIZE "..S.crosshairSize,C.green)
end,"SIZE_UP_ACTION")

local function refreshTool()
    S.tool=equipped()
    if S.tool then
        status(fireW,"FIRE • "..S.tool.Name,C.green)
        local canReload=reloadEvent(S.tool)~=nil
        reloadW.action.Active=canReload
        status(reloadW,canReload and "RELOAD READY" or "NO RELOAD HOOK",canReload and C.green or C.yellow)
    else
        status(fireW,"NO EQUIPPED TOOL",C.orange)
        reloadW.action.Active=false
        status(reloadW,"NO TOOL",C.orange)
    end
end
track(player.CharacterAdded:Connect(function(ch)
    task.defer(function()
        if not S.alive then return end
        refreshTool()
    end)
end))
track(RunService.Heartbeat:Connect(function()
    if not S.alive then return end
    if equipped()~=S.tool then refreshTool() end
end))

function S.Stop()
    if not S.alive then return end
    finishHold()
    S.alive=false
    for i=#S.connections,1,-1 do
        local c=S.connections[i]
        if c and c.Connected then pcall(function() c:Disconnect() end) end
        S.connections[i]=nil
    end
    for p in pairs(visualObjects) do clearPlayerVisuals(p) end
    for p,list in pairs(playerVisualConnections) do
        for _,c in ipairs(list) do
            if c.Connected then pcall(function() c:Disconnect() end) end
        end
        playerVisualConnections[p]=nil
    end
    if S.gui then pcall(function() S.gui:Destroy() end); S.gui=nil end
    if env[KEY]==S then env[KEY]=nil end
end
bindButton(stopW.action,S.Stop,"STOP_ACTION")
refreshTool()

-- FAST READY: verify constructed controls and their actual event bindings, without startup sleeps.
local function runReadinessCheck()
    local checks={}
    local function add(name,ok,detail)
        table.insert(checks,{name=name,ok=ok==true,detail=detail or ""})
    end
    add("GUI PARENT",guiParented and gui.Parent~=nil,"ScreenGui parented")
    add("WINDOWS",S.windows.FIRE~=nil and S.windows.RELOAD~=nil and S.windows.CROSSHAIR~=nil and S.windows.STOP~=nil,"Core windows exist")
    add("FIRE",S.buttonBindings.FIRE_ACTION==1,"Fire action binding")
    add("RELOAD",S.buttonBindings.RELOAD_ACTION==1,"Reload action binding")
    add("STOP ALL",S.buttonBindings.STOP_ACTION==1,"Stop action binding")
    add("HITBOX UI",S.buttonBindings.HitboxToggle==1 and S.buttonBindings.HitboxSize==1 and S.buttonBindings.EnemyFilter==1,"Hitbox controls bound")
    add("HOLD ON",S.buttonBindings.HoldOn==1,"Hold toggle bound")
    add("HOLD TOUCH",S.inputBindings["PressAndHold.InputBegan"] and S.inputBindings["PressAndHold.InputBegan"]>=1,"Press and hold input bound")
    add("TEAM DISPLAY",S.buttonBindings.team1==1 and S.buttonBindings.team2==1 and S.buttonBindings.targetName==1,"Team display controls bound")
    add("RESTORE DOCK",S.buttonBindings.WINDOWS==1,"Window restore button bound")
    add("CROSSHAIR",S.buttonBindings.CROSSHAIR_ACTION==1,"Crosshair action binding")
    add("SIGHT SIZE",S.buttonBindings.SIZE_DOWN_ACTION==1 and S.buttonBindings.SIZE_UP_ACTION==1,"Sight size controls bound")
    add("CAMERA",workspace.CurrentCamera~=nil,"Camera available")
    add("BIND ERRORS",#S.bindingErrors==0,table.concat(S.bindingErrors,", "))
    local passed=0
    for _,item in ipairs(checks) do if item.ok then passed=passed+1 end end
    S.Readiness={passed=passed,total=#checks,checks=checks,ready=passed==#checks,checkedAt=os.clock()}
    hudTag.Text=(passed==#checks and "READY " or "CHECK ")..passed.."/"..#checks
    hudTag.BackgroundColor3=passed==#checks and C.greenDark or C.orange
    hudTag.TextColor3=C.white
    for _,item in ipairs(checks) do
        if not item.ok then warn("[TAYJAY CHECK] FAIL "..item.name.." "..item.detail) end
    end
    print("[TAYJAY CHECK] "..passed.."/"..#checks.." checks passed")
    return S.Readiness.ready,S.Readiness
end
S.Check=runReadinessCheck
bindButton(hudTag,runReadinessCheck)

runReadinessCheck()
