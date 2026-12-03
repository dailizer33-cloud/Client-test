-- Client-test | Delta Android Tablet Touch Panel V9.1 RESIZABLE + AURA FIX
-- Touch-only controls. Independent windows support drag, lock, hide, and resize.
-- Layout is saved with executor file APIs when available; otherwise cached for this session.
-- FIRE delegates to the equipped Tool:Activate(); no game-specific remotes are called.
-- RELOAD is available only if the equipped Tool exposes a BindableEvent named Reload.
-- Each control window has its own drag handle, lock, and hide action.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Teams = game:GetService("Teams")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
if not player then return end -- Render UI even if the executor reports TouchEnabled=false.

local env = (type(getgenv) == "function" and getgenv()) or _G
local LEGACY_KEY = "__CLIENT_TEST_DELTA_TOUCH_PANEL_V8_RESPONSIVE"
local KEY = "__CLIENT_TEST_DELTA_TOUCH_PANEL_V9_RESIZABLE"
for _, oldKey in ipairs({LEGACY_KEY, KEY}) do
    local old = env[oldKey]
    if type(old) == "table" and type(old.Stop) == "function" then pcall(old.Stop) end
end

local S = {alive=true, connections={}, windows={}, positions={}, tool=nil, lastFire=0, crosshairSize=18, crosshairOn=true}
env[KEY] = S

-- Layout persistence is optional. Missing executor file APIs must never stop the UI.
local CONFIG_PATH = "ClientTest_WAR_MODE_V9_LAYOUT.json"
local CACHE_KEY = "__CLIENT_TEST_WAR_MODE_V9_LAYOUT_CACHE"
local function executorFunction(name)
    local fn = env[name]
    if type(fn) ~= "function" then
        local ok, candidate = pcall(function() return _G[name] end)
        if ok then fn = candidate end
    end
    return type(fn) == "function" and fn or nil
end
local readFile = executorFunction("readfile")
local writeFile = executorFunction("writefile")
local layoutConfig = {version=1, layouts={}}
local function loadLayoutConfig()
    local cached = env[CACHE_KEY]
    if type(cached) == "table" and type(cached.layouts) == "table" then
        layoutConfig = cached
        return
    end
    if not readFile then return end
    local ok, raw = pcall(readFile, CONFIG_PATH)
    if not ok or type(raw) ~= "string" or raw == "" then return end
    local decodedOk, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if decodedOk and type(decoded) == "table" and decoded.version == 1 and type(decoded.layouts) == "table" then
        layoutConfig = decoded
        env[CACHE_KEY] = decoded
    end
end
loadLayoutConfig()
S.persistence = (readFile and writeFile) and "file" or "session"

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
local function track(c) table.insert(S.connections,c); return c end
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
    Name="ClientTestDeltaTouchPanelV9",ResetOnSpawn=false,IgnoreGuiInset=true,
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
    local success,container=pcall(function() return player:WaitForChild("PlayerGui",10) end)
    if success and container then
        guiParented=pcall(function() gui.Parent=container end) and gui.Parent~=nil
    end
end
if not guiParented then
    warn("[CLIENT TEST V9] UI parent failed: gethui/CoreGui/PlayerGui unavailable")
    return
end


-- V7 tactical identity strip (decorative HUD; no game-state claims).
local brand=make("Frame",{Name="TacticalBrand",Size=UDim2.fromOffset(214,52),Position=UDim2.fromOffset(12,12),BackgroundColor3=Color3.fromRGB(8,15,12),BorderSizePixel=0},gui)
round(brand,6); outline(brand,C.green); gradient(brand,Color3.fromRGB(31,55,39),Color3.fromRGB(5,10,8),90)
local brandTitle=make("TextLabel",{Size=UDim2.new(1,-12,0,27),Position=UDim2.fromOffset(6,2),BackgroundTransparency=1,Text="TAYJAY  /  WAR MODE"},brand)
textStyle(brandTitle,16,C.green)
local brandSub=make("TextLabel",{Size=UDim2.new(1,-12,0,17),Position=UDim2.fromOffset(6,29),BackgroundTransparency=1,Text="V9  •  RESIZABLE AUTO-SAVE CONTROL"},brand)
textStyle(brandSub,9,C.yellow)
local hudTag=make("TextLabel",{Name="HudTag",Size=UDim2.fromOffset(174,26),Position=UDim2.new(0.5,-87,0,12),BackgroundColor3=Color3.fromRGB(9,16,14),BorderSizePixel=0,Text="FIELD CONTROL  //  READY"},gui)
round(hudTag,5); outline(hudTag,C.green); textStyle(hudTag,10,C.green)

local function viewport()
    local cam=workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(900,650)
end
local function clampPos(x,y,w,h)
    local v=viewport()
    return UDim2.fromOffset(math.clamp(x,4,math.max(4,v.X-w-4)),math.clamp(y,4,math.max(4,v.Y-h-4)))
end

local function layoutOrientation()
    local v=viewport()
    return v.X>=v.Y and "landscape" or "portrait"
end

local saveTicket=0
local function saveCurrentLayout()
    local v=viewport()
    local bucket={}
    for id,win in pairs(S.windows) do
        if win and win.frame and win.frame.Parent then
            local p=win.frame.AbsolutePosition
            local z=win.frame.AbsoluteSize
            bucket[id]={
                x=math.clamp(p.X/math.max(v.X,1),0,1),
                y=math.clamp(p.Y/math.max(v.Y,1),0,1),
                w=math.max(80,z.X),
                h=math.max(52,z.Y),
                hidden=not win.frame.Visible,
                locked=win.locked==true
            }
        end
    end
    layoutConfig.layouts[layoutOrientation()]=bucket
    env[CACHE_KEY]=layoutConfig
    local ok, encoded=pcall(function() return HttpService:JSONEncode(layoutConfig) end)
    if ok and type(encoded)=="string" and readFile and writeFile then
        local written=pcall(writeFile,CONFIG_PATH,encoded)
        S.persistence=written and "file" or "session"
    else
        S.persistence="session"
    end
end

local function scheduleLayoutSave()
    saveTicket=saveTicket+1
    local ticket=saveTicket
    task.delay(0.35,function()
        if S.alive and ticket==saveTicket then saveCurrentLayout() end
    end)
end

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
    local head=make("Frame",{
        Name="Header",Size=UDim2.new(1,0,0,31),BackgroundColor3=C.steel,
        BorderSizePixel=0
    },card)
    round(head,8)
    local title=make("TextLabel",{
        Name="DragHandle",Size=UDim2.new(1,-72,1,0),Position=UDim2.fromOffset(9,0),
        Text=label,TextXAlignment=Enum.TextXAlignment.Left,Active=true
    },head)
    textStyle(title,12,accent)
    local lock=make("TextButton",{
        Name="Lock",Size=UDim2.fromOffset(30,25),Position=UDim2.new(1,-65,0,3),
        Text="UN",BackgroundColor3=C.yellow,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(lock,10,C.dark); round(lock,5)
    local hide=make("TextButton",{
        Name="Hide",Size=UDim2.fromOffset(27,25),Position=UDim2.new(1,-31,0,3),
        Text="×",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(hide,14,C.white); round(hide,5)

    local action=make("TextButton",{
        Name="Action",Size=UDim2.new(1,-12,1,-39),Position=UDim2.fromOffset(6,35),
        Text=label,BackgroundColor3=Color3.fromRGB(24,35,31),BorderSizePixel=0,AutoButtonColor=true
    },card)
    textStyle(action,16,C.white); round(action,6); outline(action,accent); gradient(action,Color3.fromRGB(38,57,47),Color3.fromRGB(10,16,15),90)

    local grip=make("TextButton",{
        Name="ResizeGrip",Size=UDim2.fromOffset(18,18),AnchorPoint=Vector2.new(1,1),
        Position=UDim2.new(1,-3,1,-3),Text="◢",TextSize=11,
        TextColor3=C.white,TextStrokeTransparency=0.2,
        BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
    },card)
    round(grip,4); outline(grip,accent)

    local minW=w>=250 and 220 or (w>=200 and 160 or 88)
    local minH=h>=220 and 228 or (h>=180 and 156 or (h>=120 and 116 or 52))
    local win={id=id,frame=card,action=action,lock=lock,grip=grip,
        hidden=false,locked=false,minW=minW,minH=minH}
    S.windows[id]=win
    track(lock.Activated:Connect(function()
        win.locked=not win.locked
        lock.Text=win.locked and "LK" or "UN"
        lock.BackgroundColor3=win.locked and C.green or C.yellow
        scheduleLayoutSave()
    end))
    track(hide.Activated:Connect(function()
        win.hidden=true; card.Visible=false
        scheduleLayoutSave()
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
        card.Position=clampPos(p0.X.Offset+d.X,p0.Y.Offset+d.Y,card.AbsoluteSize.X,card.AbsoluteSize.Y)
    end))
    track(UserInputService.TouchEnded:Connect(function(i)
        if i==touchInput then
            dragging=false; touchInput=nil; start=nil; p0=nil
            scheduleLayoutSave()
        end
    end))

    local resizing,resizeTouch,resizeStart,resizeSize=false,nil,nil,nil
    track(grip.InputBegan:Connect(function(i)
        if win.locked or i.UserInputType~=Enum.UserInputType.Touch or resizing then return end
        resizing=true
        resizeTouch=i
        resizeStart=Vector2.new(i.Position.X,i.Position.Y)
        resizeSize=card.AbsoluteSize
    end))
    track(UserInputService.TouchMoved:Connect(function(i)
        if not resizing or i~=resizeTouch or not resizeStart or not resizeSize then return end
        local delta=Vector2.new(i.Position.X,i.Position.Y)-resizeStart
        local v=viewport()
        local maxW=math.max(80,v.X-8)
        local maxH=math.max(52,v.Y-8)
        local nextW=math.clamp(resizeSize.X+delta.X,math.min(win.minW,maxW),maxW)
        local nextH=math.clamp(resizeSize.Y+delta.Y,math.min(win.minH,maxH),maxH)
        card.Size=UDim2.fromOffset(math.floor(nextW),math.floor(nextH))
        card.Position=clampPos(card.Position.X.Offset,card.Position.Y.Offset,nextW,nextH)
    end))
    track(UserInputService.TouchEnded:Connect(function(i)
        if i==resizeTouch then
            resizing=false; resizeTouch=nil; resizeStart=nil; resizeSize=nil
            scheduleLayoutSave()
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
    local b=make("TextButton",{Name=name,Size=UDim2.new(1,-18,0,39),Position=UDim2.fromOffset(9,y),BackgroundColor3=Color3.fromRGB(24,34,31),BorderSizePixel=0,AutoButtonColor=true,Text=label},hitboxW.frame)
    round(b,5); outline(b,color); gradient(b,Color3.fromRGB(37,53,45),Color3.fromRGB(12,18,17),90); textStyle(b,13,C.white)
    return b
end
local hitboxToggle=hitboxButton("HitboxToggle","◉  AUTO HITBOX     OFF",42,C.green)
local hitboxSize=hitboxButton("HitboxSize","⌖  HITBOX DISPLAY SIZE   1.0x",91,C.yellow)
local hitboxTeam=hitboxButton("EnemyFilter","♙  TEAM FILTER     ENEMY",140,C.orange)
local hitboxNote=make("TextLabel",{Name="PrototypeNote",Size=UDim2.new(1,-18,0,34),Position=UDim2.fromOffset(9,188),BackgroundColor3=Color3.fromRGB(20,29,26),BorderSizePixel=0,Text="TARGET STATUS  •  VISUAL PREVIEW ONLY\nNO TARGET LOCK / AUTO FIRE",TextWrapped=true},hitboxW.frame)
round(hitboxNote,5); outline(hitboxNote,C.steel); textStyle(hitboxNote,9,C.yellow)
track(hitboxToggle.Activated:Connect(function()
    hitboxState.enabled=not hitboxState.enabled
    hitboxToggle.Text="AUTO HITBOX  "..(hitboxState.enabled and "ON" or "OFF")
    hitboxToggle.BackgroundColor3=hitboxState.enabled and C.green or C.off
end))
track(hitboxSize.Activated:Connect(function()
    hitboxState.size=hitboxState.size+0.25
    if hitboxState.size>2.5 then hitboxState.size=0.5 end
    hitboxSize.Text=string.format("DISPLAY SIZE  %.2fx",hitboxState.size)
end))
local teamFilterOptions={"ENEMY","ALLY","ALL"}
track(hitboxTeam.Activated:Connect(function()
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
    Name="HoldOn",Size=UDim2.new(1,-18,0,38),Position=UDim2.fromOffset(9,40),
    BackgroundColor3=C.off,BorderSizePixel=0,Text="HOLD ON  •  OFF"
},holdW.frame)
round(holdToggle,6); outline(holdToggle,C.green); textStyle(holdToggle,13,C.white)

local holdPad=make("TextButton",{
    Name="PressAndHold",Size=UDim2.new(1,-18,0,46),Position=UDim2.fromOffset(9,84),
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

track(holdToggle.Activated:Connect(function()
    holdState.enabled=not holdState.enabled
    if not holdState.enabled then finishHold() end
    holdToggle.Text="HOLD ON  •  "..(holdState.enabled and "ON" or "OFF")
    holdToggle.BackgroundColor3=holdState.enabled and C.greenDark or C.off
end))

track(holdPad.InputBegan:Connect(function(input)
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
local displayState={team1=false,team2=false,targetName=false}
S.displaySettings=displayState
local refreshTeamVisuals
local function makeDisplayButton(key,label,color,y)
    local on=displayState[key]
    local b=make("TextButton",{
        Name=key,Size=UDim2.new(1,-14,0,38),Position=UDim2.fromOffset(7,y),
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
    track(b.Activated:Connect(function()
        displayState[key]=not displayState[key]
        refresh()
        if refreshTeamVisuals then refreshTeamVisuals() end
    end))
    return b
end
local team1Button=makeDisplayButton("team1","TEAM 1 AURA",C.green,31)
local team2Button=makeDisplayButton("team2","TEAM 2 AURA",C.orange,75)
makeDisplayButton("targetName","TARGET NAME",C.yellow,119)

-- Resolve native Team objects first, then fall back to TeamColor when the
-- experience assigns teams without populating Player.Team / Teams service.
local function getOrderedTeams()
    local found, seenTeams = {}, {}
    local function addTeam(team)
        if team and team:IsA("Team") and not seenTeams[team] then
            seenTeams[team] = true
            table.insert(found, {
                team=team,
                name=team.Name,
                colorNumber=team.TeamColor and team.TeamColor.Number
            })
        end
    end

    for _, team in ipairs(Teams:GetTeams()) do addTeam(team) end
    for _, p in ipairs(Players:GetPlayers()) do addTeam(p.Team) end

    if #found < 2 then
        local colorGroups = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if not p.Team and p.Neutral == false then
                local color = p.TeamColor
                local colorNumber = color and color.Number
                if colorNumber and not colorGroups[colorNumber] then
                    colorGroups[colorNumber] = {
                        colorNumber=colorNumber,
                        name=color.Name
                    }
                end
            end
        end
        for _, entry in pairs(colorGroups) do
            table.insert(found, entry)
        end
    end

    table.sort(found, function(a,b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    return found
end

local teamAuraColor={[1]=C.green,[2]=C.orange}
local teamList=getOrderedTeams()
local teamIndex={}
local teamColorIndex={}
local visualObjects={}
local playerVisualConnections={}

local function rebuildTeamIndex()
    teamList=getOrderedTeams()
    teamIndex={}
    teamColorIndex={}
    for i, entry in ipairs(teamList) do
        if i<=2 then
            if entry.team then teamIndex[entry.team]=i end
            if entry.colorNumber then teamColorIndex[entry.colorNumber]=i end
        end
    end
    team1Button.Text="TEAM 1 • "..(teamList[1] and teamList[1].name or "NO TEAM DATA").."  "..(displayState.team1 and "ON" or "OFF")
    team2Button.Text="TEAM 2 • "..(teamList[2] and teamList[2].name or "NO TEAM DATA").."  "..(displayState.team2 and "ON" or "OFF")
end

local function getPlayerTeamIndex(p)
    local index = p.Team and teamIndex[p.Team]
    if index then return index end
    if p.Neutral == false and p.TeamColor then
        return teamColorIndex[p.TeamColor.Number]
    end
    return nil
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
    local index=getPlayerTeamIndex(p)
    if not index then return end
    local auraEnabled=(index==1 and displayState.team1) or (index==2 and displayState.team2)
    local nameEnabled=displayState.targetName
    if not auraEnabled and not nameEnabled then return end

    local character=p.Character
    if not character then return end
    -- Highlight belongs to the Character Model and does not need a Head.
    -- NameTags alone wait for the Head part.
    local head=character:FindFirstChild("Head")
    local color=teamAuraColor[index]
    local created={}

    if auraEnabled then
        local h=Instance.new("Highlight")
        h.Name="ClientTestTeamAura"
        h.Adornee=character
        h.FillColor=color
        h.OutlineColor=color
        h.FillTransparency=0.58
        h.OutlineTransparency=0
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent=character
        table.insert(created,h)
    end

    if nameEnabled and head then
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
        local teamName=p.Team and p.Team.Name or (p.Neutral==false and p.TeamColor.Name) or "TEAM"
        label.Text=p.DisplayName.."  ["..teamName.."]"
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

-- Full refreshes are coalesced so bursts of Team/Teams events do not
-- repeatedly destroy and recreate every player's visual objects.
local fullRefreshPending=false
local function scheduleFullAuraRefresh()
    if fullRefreshPending or not S.alive then return end
    fullRefreshPending=true
    task.delay(0.12,function()
        fullRefreshPending=false
        if not S.alive then return end
        rebuildTeamIndex()
        for _,p in ipairs(Players:GetPlayers()) do
            applyPlayerVisuals(p)
        end
    end)
end

refreshTeamVisuals=function()
    if not S.alive then return end
    rebuildTeamIndex()
    for _,p in ipairs(Players:GetPlayers()) do
        applyPlayerVisuals(p)
    end
end

local function schedulePlayerRefresh(p)
    task.defer(function()
        if not S.alive or p.Parent~=Players then return end
        local character=p.Character
        if not character then
            applyPlayerVisuals(p)
            return
        end

        -- Apply Aura immediately; do not block on Head availability.
        applyPlayerVisuals(p)

        -- NameTag can be added after Head streams in, without delaying Aura.
        if displayState.targetName and not character:FindFirstChild("Head") then
            local head=character:WaitForChild("Head",5)
            if head and S.alive and p.Parent==Players and p.Character==character then
                applyPlayerVisuals(p)
            end
        end
    end)
end

local function watchPlayer(p)
    if playerVisualConnections[p] then return end
    playerVisualConnections[p]={}
    local function addConnection(c)
        table.insert(playerVisualConnections[p],c)
        track(c)
    end
    addConnection(p.CharacterAdded:Connect(function()
        schedulePlayerRefresh(p)
    end))
    for _,property in ipairs({"Team","TeamColor","Neutral"}) do
        addConnection(p:GetPropertyChangedSignal(property):Connect(function()
            if S.alive then scheduleFullAuraRefresh() end
        end))
    end
    if p.Character then schedulePlayerRefresh(p) end
end

for _,p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
track(Players.PlayerAdded:Connect(function(p)
    watchPlayer(p)
    scheduleFullAuraRefresh()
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
    scheduleFullAuraRefresh()
end))
track(Teams.ChildAdded:Connect(function()
    scheduleFullAuraRefresh()
end))
track(Teams.ChildRemoved:Connect(function()
    scheduleFullAuraRefresh()
end))
refreshTeamVisuals()

-- Landscape tablet layout: two columns keep all touch targets visible.
do
    local v=viewport()
    if v.X>v.Y then
        local x1,x2=12,154
        fireW.frame.Position=clampPos(x1,78,132,86)
        reloadW.frame.Position=clampPos(x2,78,132,70)
        crossW.frame.Position=clampPos(x1,174,132,70)
        stopW.frame.Position=clampPos(x2,174,132,68)
        sizeDownW.frame.Position=clampPos(x1,254,96,64)
        sizeUpW.frame.Position=clampPos(x2,254,96,64)
    end
end

-- Restore dock: hidden windows can be shown individually without moving others.
local dock=make("Frame",{
    Name="RestoreDock",Size=UDim2.fromOffset(208,240),Position=UDim2.new(1,-216,0,70),
    BackgroundColor3=C.dark,BorderSizePixel=0,Visible=false
},gui)
round(dock,7); outline(dock,C.yellow); gradient(dock,Color3.fromRGB(28,40,36),Color3.fromRGB(7,12,11),90)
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
        if win then
            if viewport().X<viewport().Y and (id=="AUTO_HITBOX" or id=="HOLD_SCREEN" or id=="TEAM_DISPLAY") then
                for _,otherId in ipairs({"AUTO_HITBOX","HOLD_SCREEN","TEAM_DISPLAY"}) do
                    local other=S.windows[otherId]
                    if other then other.hidden=true; other.frame.Visible=false end
                end
                local w,h=win.frame.AbsoluteSize.X,win.frame.AbsoluteSize.Y
                win.frame.Position=clampPos(6,76,w,h)
            end
            win.hidden=false
            win.frame.Visible=true
            scheduleLayoutSave()
        end
    end))
end
local resetLayoutButton=make("TextButton",{
    Name="ResetLayout",Size=UDim2.new(1,-12,0,28),Position=UDim2.fromOffset(6,205),
    Text="RESET LAYOUT",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
},dock)
textStyle(resetLayoutButton,11,C.white); round(resetLayoutButton,5); outline(resetLayoutButton,C.yellow)
local dockToggle=make("TextButton",{
    Name="WINDOWS",Size=UDim2.fromOffset(104,38),Position=UDim2.new(1,-112,1,-48),
    Text="☷  WINDOWS",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
},gui)
textStyle(dockToggle,11,C.white); round(dockToggle,5); outline(dockToggle,C.yellow); gradient(dockToggle,Color3.fromRGB(255,169,45),Color3.fromRGB(109,45,12),90)
track(dockToggle.Activated:Connect(function() dock.Visible=not dock.Visible end))

-- V8 responsive layout: organize independent windows into non-overlapping columns.
-- Landscape is the primary tablet mode. Portrait keeps panels independently draggable
-- and places them in a single scroll-like vertical sequence without forcing overlaps.
local function fitObject(obj)
    if not obj or not obj.Parent then return end
    local p=obj.AbsolutePosition
    local s=obj.AbsoluteSize
    obj.Position=clampPos(p.X,p.Y,s.X,s.Y)
end
local function applyResponsiveDefaults()
    local v=viewport()
    local landscape=v.X>=v.Y
    local compact=v.X<760 or v.Y<560
    local gap=8
    if landscape then
        -- Action strip: six large, separated touch targets.
        local leftX=8
        local y=68
        local actionOrder={"FIRE","RELOAD","CROSSHAIR","SIZE_DOWN","SIZE_UP","STOP"}
        for _,id in ipairs(actionOrder) do
            local win=S.windows[id]
            if win then
                local h=win.frame.AbsoluteSize.Y
                win.frame.Position=clampPos(leftX,y,win.frame.AbsoluteSize.X,h)
                y=y+h+gap
            end
        end
        -- Configuration panels form a separate right-side column.
        local rightX=compact and 158 or math.max(300,math.floor(v.X*0.38))
        local rightY=68
        local panelOrder={"AUTO_HITBOX","HOLD_SCREEN","TEAM_DISPLAY"}
        local parked=false
        for _,id in ipairs(panelOrder) do
            local win=S.windows[id]
            if win then
                local w=win.frame.AbsoluteSize.X
                local h=win.frame.AbsoluteSize.Y
                if parked or rightY+h>v.Y-4 then
                    parked=true
                    win.hidden=true
                    win.frame.Visible=false
                    dock.Visible=true
                else
                    win.hidden=false
                    win.frame.Visible=true
                    win.frame.Position=clampPos(rightX,rightY,w,h)
                    rightY=rightY+h+gap
                end
            end
        end
    else
        -- Portrait: keep the six primary controls in two columns. Large panels are
        -- parked in the restore dock so they cannot overlap the primary touch targets.
        local colW=132
        local x1=6
        local x2=math.max(144,math.floor(v.X*0.5))
        local actionOrder={{"FIRE", "RELOAD"},{"CROSSHAIR","STOP"},{"SIZE_DOWN","SIZE_UP"}}
        local y=66
        for _,row in ipairs(actionOrder) do
            for col,id in ipairs(row) do
                local win=S.windows[id]
                if win then
                    local x=col==1 and x1 or x2
                    local w=win.frame.AbsoluteSize.X
                    local h=win.frame.AbsoluteSize.Y
                    win.frame.Position=clampPos(x,y,w,h)
                end
            end
            local first=S.windows[row[1]]
            local second=S.windows[row[2]]
            y=y+math.max(first and first.frame.AbsoluteSize.Y or 64,second and second.frame.AbsoluteSize.Y or 64)+gap
        end
        for _,id in ipairs({"AUTO_HITBOX","HOLD_SCREEN","TEAM_DISPLAY"}) do
            local win=S.windows[id]
            if win then
                win.hidden=true
                win.frame.Visible=false
            end
        end
        dock.Visible=true
    end
end

local function applySavedLayout(key)
    local bucket=layoutConfig.layouts[key]
    if type(bucket)~="table" then return false end
    local v=viewport()
    for id,entry in pairs(bucket) do
        local win=S.windows[id]
        if win and type(entry)=="table" then
            local maxW=math.max(80,v.X-8)
            local maxH=math.max(52,v.Y-8)
            local minW=math.min(win.minW,maxW)
            local minH=math.min(win.minH,maxH)
            local w=math.clamp(tonumber(entry.w) or win.frame.AbsoluteSize.X,minW,maxW)
            local h=math.clamp(tonumber(entry.h) or win.frame.AbsoluteSize.Y,minH,maxH)
            local x=(tonumber(entry.x) or 0)*v.X
            local y=(tonumber(entry.y) or 0)*v.Y
            win.frame.Size=UDim2.fromOffset(math.floor(w),math.floor(h))
            win.frame.Position=clampPos(x,y,w,h)
            if type(entry.hidden)=="boolean" then
                win.hidden=entry.hidden
                win.frame.Visible=not entry.hidden
            end
            if type(entry.locked)=="boolean" then
                win.locked=entry.locked
                win.lock.Text=win.locked and "LK" or "UN"
                win.lock.BackgroundColor3=win.locked and C.green or C.yellow
            end
        end
    end
    return true
end

local function layoutWindows()
    applyResponsiveDefaults()
    applySavedLayout(layoutOrientation())
    fitObject(dock)
    fitObject(dockToggle)
end

track(resetLayoutButton.Activated:Connect(function()
    layoutConfig.layouts={}
    applyResponsiveDefaults()
    fitObject(dock)
    fitObject(dockToggle)
    scheduleLayoutSave()
end))

local function fitAll()
    layoutWindows()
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
track(UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(function() task.defer(layoutWindows) end))
bindCamera()
task.defer(layoutWindows)

local cross=make("Frame",{
    Name="Crosshair",Size=UDim2.fromOffset(S.crosshairSize,S.crosshairSize),
    Position=UDim2.new(0.5,-S.crosshairSize/2,0.5,-S.crosshairSize/2),
    BackgroundTransparency=1,BorderSizePixel=0
},gui)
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
track(fireW.action.Activated:Connect(fire))
track(reloadW.action.Activated:Connect(reload))
track(crossW.action.Activated:Connect(function()
    S.crosshairOn=not S.crosshairOn; cross.Visible=S.crosshairOn
    status(crossW,S.crosshairOn and "CROSSHAIR ON" or "CROSSHAIR OFF",C.yellow)
end))
track(sizeDownW.action.Activated:Connect(function()
    S.crosshairSize=math.clamp(S.crosshairSize-2,10,36); drawCrosshair()
    status(sizeDownW,"SIZE "..S.crosshairSize,C.green)
end))
track(sizeUpW.action.Activated:Connect(function()
    S.crosshairSize=math.clamp(S.crosshairSize+2,10,36); drawCrosshair()
    status(sizeUpW,"SIZE "..S.crosshairSize,C.green)
end))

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
        ch:WaitForChild("Humanoid",8)
        refreshTool()
    end)
end))
track(RunService.Heartbeat:Connect(function()
    if not S.alive then return end
    if equipped()~=S.tool then refreshTool() end
end))

function S.Stop()
    if not S.alive then return end
    saveCurrentLayout()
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
track(stopW.action.Activated:Connect(S.Stop))
refreshTool()
