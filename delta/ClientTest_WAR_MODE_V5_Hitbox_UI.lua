-- Client-test | Delta Android Tablet Touch Panel V5 WAR MODE UI + Hitbox Panel (UI prototype)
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
if not player or not UserInputService.TouchEnabled then return end

local env = (type(getgenv) == "function" and getgenv()) or _G
local KEY = "__CLIENT_TEST_DELTA_TOUCH_PANEL_V5_WAR_MODE"
local old = env[KEY]
if type(old) == "table" and type(old.Stop) == "function" then pcall(old.Stop) end

local S = {alive=true, connections={}, windows={}, positions={}, tool=nil, lastFire=0, crosshairSize=18, crosshairOn=true}
env[KEY] = S

local C = {
    green=Color3.fromRGB(145,205,75),
    orange=Color3.fromRGB(235,132,48),
    yellow=Color3.fromRGB(238,196,74),
    white=Color3.fromRGB(245,247,239),
    dark=Color3.fromRGB(57,67,61),
    greenDark=Color3.fromRGB(91,112,83),
    off=Color3.fromRGB(125,91,78),
    steel=Color3.fromRGB(91,105,108),
    red=Color3.fromRGB(190,67,57),
}
local function track(c) table.insert(S.connections,c); return c end
local function make(class, props, parent)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",{CornerRadius=UDim.new(0,r or 8)},o) end
local function outline(o,color)
    make("UIStroke",{Color=color or C.green,Thickness=1.8,Transparency=0.05},o)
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
    Name="ClientTestDeltaTouchPanelV3",ResetOnSpawn=false,IgnoreGuiInset=true,
    DisplayOrder=10000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling
})
S.gui=gui
local ok=pcall(function() gui.Parent=CoreGui end)
if not ok or not gui.Parent then gui.Parent=player:WaitForChild("PlayerGui") end

local function viewport()
    local cam=workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(900,650)
end
local function clampPos(x,y,w,h)
    local v=viewport()
    return UDim2.fromOffset(math.clamp(x,4,math.max(4,v.X-w-4)),math.clamp(y,4,math.max(4,v.Y-h-4)))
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
    round(card,9); outline(card,accent)
    local head=make("Frame",{
        Name="Header",Size=UDim2.new(1,0,0,25),BackgroundColor3=C.steel,
        BorderSizePixel=0
    },card)
    round(head,8)
    local title=make("TextLabel",{
        Name="DragHandle",Size=UDim2.new(1,-66,1,0),Position=UDim2.fromOffset(6,0),
        Text=label,TextXAlignment=Enum.TextXAlignment.Left,Active=true
    },head)
    textStyle(title,11,C.yellow)
    local lock=make("TextButton",{
        Name="Lock",Size=UDim2.fromOffset(28,21),Position=UDim2.new(1,-59,0,2),
        Text="UN",BackgroundColor3=C.yellow,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(lock,10,C.dark); round(lock,5)
    local hide=make("TextButton",{
        Name="Hide",Size=UDim2.fromOffset(25,21),Position=UDim2.new(1,-28,0,2),
        Text="×",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
    },head)
    textStyle(hide,14,C.white); round(hide,5)

    local action=make("TextButton",{
        Name="Action",Size=UDim2.new(1,-10,1,-31),Position=UDim2.fromOffset(5,28),
        Text=label,BackgroundColor3=C.dark,BorderSizePixel=0,AutoButtonColor=true
    },card)
    textStyle(action,16,C.white); round(action,7); outline(action,accent)

    local win={id=id,frame=card,action=action,lock=lock,hidden=false,locked=false}
    S.windows[id]=win
    track(lock.Activated:Connect(function()
        win.locked=not win.locked
        lock.Text=win.locked and "LK" or "UN"
        lock.BackgroundColor3=win.locked and C.green or C.yellow
    end))
    track(hide.Activated:Connect(function()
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
        card.Position=clampPos(p0.X.Offset+d.X,p0.Y.Offset+d.Y,w,h)
    end))
    track(UserInputService.TouchEnded:Connect(function(i)
        if i==touchInput then
            dragging=false; touchInput=nil; start=nil; p0=nil
        end
    end))
    return win
end

-- Separate, independently movable windows; staggered down the left edge.
local fireW=createWindow("FIRE","FIRE",C.green,12,70,116,82)
local reloadW=createWindow("RELOAD","RELOAD",C.orange,12,160,116,66)
local crossW=createWindow("CROSSHAIR","CROSSHAIR",C.yellow,12,234,116,66)
local sizeDownW=createWindow("SIZE_DOWN","SIZE −",C.green,12,308,82,60)
local sizeUpW=createWindow("SIZE_UP","SIZE +",C.green,102,308,82,60)
local stopW=createWindow("STOP","STOP ALL",C.red,12,376,116,62)
fireW.action.TextSize=22

-- UI prototype only: no character hitbox resizing, combat targeting, or auto firing.
local hitboxW=createWindow("AUTO_HITBOX","AUTO HITBOX",C.yellow,220,70,190,188)
hitboxW.action:Destroy()
hitboxW.action=nil
local hitboxState={enabled=false,size=1.0,teamFilter="ENEMY"}
S.hitboxSettings=hitboxState
local function hitboxButton(name,label,y,color)
    local b=make("TextButton",{Name=name,Size=UDim2.new(1,-14,0,34),Position=UDim2.fromOffset(7,y),BackgroundColor3=C.off,BorderSizePixel=0,AutoButtonColor=true,Text=label},hitboxW.frame)
    round(b,7); outline(b,color); textStyle(b,12,C.white)
    return b
end
local hitboxToggle=hitboxButton("HitboxToggle","AUTO HITBOX  OFF",31,C.yellow)
local hitboxSize=hitboxButton("HitboxSize","DISPLAY SIZE  1.0x",73,C.green)
local hitboxTeam=hitboxButton("EnemyFilter","TEAM FILTER  ENEMY",115,C.orange)
local hitboxNote=make("TextLabel",{Name="PrototypeNote",Size=UDim2.new(1,-12,0,22),Position=UDim2.fromOffset(6,155),BackgroundTransparency=1,Text="UI PREVIEW - NOT CONNECTED",TextWrapped=true},hitboxW.frame)
textStyle(hitboxNote,9,C.yellow)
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

-- Team Display panel: brighter tablet controls; Team 1 and Team 2 are independent ON/OFF toggles.
local teamDisplayW=createWindow("TEAM_DISPLAY","TEAM DISPLAY",C.yellow,12,446,196,178)
teamDisplayW.action:Destroy()
teamDisplayW.action=nil
local displayState={team1=false,team2=false,targetName=true}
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
            if ch then ch:WaitForChild("Head",8) end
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

-- Landscape tablet layout: two columns keep all touch targets visible.
do
    local v=viewport()
    if v.X>v.Y then
        local x1,x2=12,140
        fireW.frame.Position=clampPos(x1,70,116,82)
        reloadW.frame.Position=clampPos(x2,70,116,66)
        crossW.frame.Position=clampPos(x1,144,116,66)
        stopW.frame.Position=clampPos(x2,144,116,62)
        sizeDownW.frame.Position=clampPos(x1,218,82,60)
        sizeUpW.frame.Position=clampPos(x2,218,82,60)
    end
end

-- Restore dock: hidden windows can be shown individually without moving others.
local dock=make("Frame",{
    Name="RestoreDock",Size=UDim2.fromOffset(196,236),Position=UDim2.new(1,-204,0,70),
    BackgroundColor3=C.dark,BorderSizePixel=0,Visible=false
},gui)
round(dock,9); outline(dock,C.yellow)
local dockTitle=make("TextLabel",{
    Size=UDim2.new(1,-8,0,24),Position=UDim2.fromOffset(4,2),Text="RESTORE WINDOWS"
},dock)
textStyle(dockTitle,12,C.yellow)
local restoreButtons={}
local order={"FIRE","RELOAD","CROSSHAIR","SIZE_DOWN","SIZE_UP","STOP","TEAM_DISPLAY","AUTO_HITBOX"}
for i,id in ipairs(order) do
    local b=make("TextButton",{
        Size=UDim2.fromOffset(88,30),
        Position=UDim2.fromOffset(i%2==1 and 6 or 102,28+math.floor((i-1)/2)*34),
        Text=id,BackgroundColor3=C.greenDark,BorderSizePixel=0,AutoButtonColor=true
    },dock)
    textStyle(b,10,C.white); round(b,6); outline(b,C.green)
    restoreButtons[id]=b
    track(b.Activated:Connect(function()
        local win=S.windows[id]
        if win then win.hidden=false; win.frame.Visible=true end
    end))
end
local dockToggle=make("TextButton",{
    Name="WINDOWS",Size=UDim2.fromOffset(86,34),Position=UDim2.new(1,-94,1,-44),
    Text="WINDOWS",BackgroundColor3=C.orange,BorderSizePixel=0,AutoButtonColor=true
},gui)
textStyle(dockToggle,11,C.white); round(dockToggle,7); outline(dockToggle,C.yellow)
track(dockToggle.Activated:Connect(function() dock.Visible=not dock.Visible end))

-- Keep every floating control reachable after orientation or viewport changes.
local function fitObject(obj)
    if not obj or not obj.Parent then return end
    local p=obj.AbsolutePosition
    local s=obj.AbsoluteSize
    obj.Position=clampPos(p.X,p.Y,s.X,s.Y)
end
local function fitAll()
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
