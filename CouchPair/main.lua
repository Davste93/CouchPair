-- CouchPair. Standalone solo only.
local H = require("UEHelpers")
local added, previous
local function log(message) print("[CouchPair] " .. tostring(message) .. "\n") end
local function valid(obj) return obj and obj:IsValid() end
local function startRoute(H,log,valid,path)
 local state,active,handle={},true,nil
 local seq,stamp,prevWorld
 local function read(now)
    local f=io.open(path,"rb")
    if not f then return end
    local d=f:read(36)
    f:close()
    if not d or #d~=36 then return end
    local id,time=string.unpack("<I4I4",d)
    if id~=string.unpack("<I4",d,33) or math.abs(os.time()-time)>1 then return end
    if seq~=id then seq,stamp=id,now end
    if not stamp or now-stamp>0.25 or now<stamp then return end
    return d
 end
 local function axis(i)
    local v=i/32768
    if math.abs(v)<0.21 then return 0 end
    return (v-(v<0 and -0.21 or 0.21))/0.79
 end
 local function event(p,name,num,key)
    local fn=p["InpActEvt_"..name.."_K2Node_InputActionEvent_"..num]
    fn(p,{KeyName=FName(key)})
 end
 local function play(p,kind,old,buttons,lt,rt,x,y,rx,ry)
    local bits=buttons | (lt>55 and 65536 or 0) | (rt>55 and 131072 or 0)
    local down=bits & (~old.bits)
    local up=old.bits & (~bits)
    old.bits=bits
    if kind=="BP_RaccoonSpectator_C" then
        if down & 4096~=0 then event(p,"Jump",1,"Gamepad_FaceButton_Bottom") end
        return
    end
    if kind~="BP_Raccoon_C" then return end
    if x~=0 or y~=0 then
        p:InpAxisEvt_MoveForward_K2Node_InputAxisEvent_79(axis(y))
        p:InpAxisEvt_MoveRight_K2Node_InputAxisEvent_90(axis(x))
    end
    if math.abs(rx)>6500 then p:InpAxisEvt_TurnRate_K2Node_InputAxisEvent_3(axis(rx)) end
    if math.abs(ry)>6500 then p:InpAxisEvt_LookUpRate_K2Node_InputAxisEvent_2(axis(ry)) end
    if down & 4096~=0 then event(p,"Jump",9,"Gamepad_FaceButton_Bottom") end
    if up & 4096~=0 then event(p,"Jump",10,"Gamepad_FaceButton_Bottom") end
    if down & 32768~=0 then event(p,"Bark",8,"Gamepad_FaceButton_Top") end
    if down & 65536~=0 then event(p,"Sprint",5,"Gamepad_LeftTrigger") end
    if up & 65536~=0 then event(p,"Sprint",6,"Gamepad_LeftTrigger") end
    if down & 131072~=0 then event(p,"Pickup Item / Stand",3,"Gamepad_RightTrigger") end
    if up & 131072~=0 then event(p,"Pickup Item / Stand",4,"Gamepad_RightTrigger") end
    if down & 8192~=0 then event(p,"Detach From Wall",1,"Gamepad_FaceButton_Right") end
    if down & 512~=0 then event(p,"Drop Hat",7,"Gamepad_RightShoulder") end
    if down & 256~=0 then event(p,"Emote Wheel",0,"Gamepad_LeftShoulder") end
    if down & 16384~=0 then event(p,"Interact",2,"Gamepad_FaceButton_Left") end
 end
 local function tick()
    local w=H.GetWorld()
    if not valid(w) or not H.GetKismetSystemLibrary():IsStandalone(w) then return end
    local g=H.GetGameplayStatics()
    if g:GetNumLocalPlayerControllers(w)~=2 or g:GetNumPlayerControllers(w)~=2 then return end
    if prevWorld~=w:GetAddress() then prevWorld=w:GetAddress() state={} seq=nil end
    local d=read(g:GetRealTimeSeconds(w))
    for i=0,1 do
        local pc=g:GetPlayerController(w,i)
        local p=g:GetPlayerPawn(w,i)
        if valid(pc) and valid(p) then
            local old=state[i]
            if not old or old.addr~=p:GetAddress() then
                old={addr=p:GetAddress(),bits=0,kind=p:GetClass():GetFName():ToString()}
                state[i]=old
                log("Route P"..(i+1).." "..old.kind)
            end
            if (old.kind=="BP_Raccoon_C" or old.kind=="BP_RaccoonSpectator_C") then
                if d and not old.redirect then p:DisableInput(pc) old.redirect=true end
                if not d and old.redirect then
                    play(p,old.kind,old,0,0,0,0,0,0,0)
                    p:EnableInput(pc) old.redirect=false
                end
                if d and not g:IsGamePaused(w) then play(p,old.kind,old,string.unpack("<I2BBi2i2i2i2",d,9+i*12)) end
            end
        end
    end
 end
 local function stop()
    active=false
    if handle then CancelDelayedAction(handle) handle=nil end
    local w=H.GetWorld()
    if valid(w) and H.GetKismetSystemLibrary():IsStandalone(w) then
        local g=H.GetGameplayStatics()
        for i=0,1 do
            local p=g:GetPlayerPawn(w,i)
            if valid(p) and state[i] and state[i].addr==p:GetAddress() and state[i].redirect then p:EnableInput(g:GetPlayerController(w,i)) end
        end
    end
 end
 handle=LoopInGameThreadAfterFrames(1,function()
    if not active then return true end
    local ok,e=pcall(tick)
    if not ok then log("Router stopped: "..tostring(e)) pcall(stop) return true end
    return false
 end)
 return stop
end


local function startObjectiveHUD(H, log, valid)
    local worldAddress
    local panels={}
    local hidden, originalOpacity, preferred
    local refresh=0
    local active=true

    local function onScreen(widget)
        if not valid(widget) then return false end
        local visibility=widget:GetVisibility()
        return visibility~=1 and visibility~=2
    end

    local function restore()
        if valid(hidden) and hidden:GetRenderOpacity()==0 then
            hidden:SetRenderOpacity(originalOpacity)
        end
        hidden,originalOpacity=nil,nil
    end

    local function refreshPanels(g,w)
        panels={}
        for _,hud in ipairs(FindAllOf("UI_PlayerStatsHUD_C") or {}) do
            if valid(hud) and hud:IsInViewport() and onScreen(hud) then
                local list=hud.UI_ToDoListParent
                if valid(list) then
                    local owner=hud:GetOwningPlayer()
                    local primary=g:GetPlayerController(w,0)
                    local isPrimary=valid(owner) and valid(primary) and owner:GetAddress()==primary:GetAddress()
                    panels[#panels+1]={hud=hud,list=list,primary=isPrimary}
                end
            end
        end
    end

    local function listDraws(panel)
        if not (onScreen(panel.hud) and onScreen(panel.list)) then return false end
        local list=panel.list
        return panel.hud:GetRenderOpacity()>0 and
            (list:GetRenderOpacity()>0 or valid(hidden) and list:GetAddress()==hidden:GetAddress())
    end

    local function taskProgress(list)
        local box=list.TaskContainer
        if not valid(box) then return end
        local count=box:GetChildrenCount()
        if count<0 or count>24 then return end
        local values={}
        for i=0,count-1 do
            local row=box:GetChildAt(i)
            if not valid(row) or not valid(row.TaskText) or not valid(row.TaskProgress) then return end
            local title=row.TaskText:GetText():ToString()
            if title=="" or values[title]~=nil then return end
            local bar=tonumber(row.TaskProgress.Percent)
            if not bar then return end
            values[title]=bar
        end
        return values,count
    end


    local function duplicate(first,second)
        local a,an=taskProgress(first.list)
        local b,bn=taskProgress(second.list)
        if not a or not b then return end
        local firstAddress=first.list:GetAddress()
        local secondAddress=second.list:GetAddress()
        if an==0 or bn==0 then
            if an==0 and bn>0 and preferred==firstAddress then return second.list end
            if bn==0 and an>0 and preferred==secondAddress then return first.list end
            return
        end

        local aBehind,bBehind,aOnly,bOnly=false,false,false,false
        for title,progress in pairs(a) do
            local other=b[title]
            if other==nil then
                aOnly=true
            else
                if progress+0.001<other then aBehind=true end
                if other+0.001<progress then bBehind=true end
            end
        end
        for title in pairs(b) do
            if a[title]==nil then bOnly=true end
        end
        if aBehind and bBehind or aOnly and bOnly then return end

        -- The live HUD removes each finished objective. A stale copy retains its row.
        if (bOnly or bBehind) and not aBehind and not aOnly then
            preferred=firstAddress
            return second.list
        end
        if (aOnly or aBehind) and not bBehind and not bOnly then
            preferred=secondAddress
            return first.list
        end
        if aOnly or bOnly or aBehind or bBehind then return end
        if valid(hidden) and (hidden:GetAddress()==firstAddress or hidden:GetAddress()==secondAddress) then return hidden end
        if second.primary and not first.primary then return first.list end
        return second.list
    end

    local function tick()
        local w=H.GetWorld()
        if not valid(w) or not H.GetKismetSystemLibrary():IsStandalone(w) then
            restore()
            return
        end
        local g=H.GetGameplayStatics()
        if g:GetNumLocalPlayerControllers(w)~=2 or g:GetNumPlayerControllers(w)~=2 then
            restore()
            panels={}
            refresh=0
            return
        end
        if worldAddress~=w:GetAddress() then
            restore()
            worldAddress=w:GetAddress()
            preferred=nil
            refresh=0
        end
        if refresh<=0 then
            refreshPanels(g,w)
            refresh=4
        end
        refresh=refresh-1
        local first,second=panels[1],panels[2]
        if #panels~=2 or not (valid(first.hud) and valid(second.hud)) or
            not (first.hud:IsInViewport() and second.hud:IsInViewport()) or
            not (listDraws(first) and listDraws(second)) then
            restore()
            return
        end
        local target=duplicate(first,second)
        if not valid(target) then
            restore()
            return
        end
        if not valid(hidden) or hidden:GetAddress()~=target:GetAddress() then
            restore()
            hidden=target
            originalOpacity=target:GetRenderOpacity()
            log("Keeping one shared mission To Do panel")
        end
        local opacity=target:GetRenderOpacity()
        if opacity~=0 then
            originalOpacity=opacity
            target:SetRenderOpacity(0)
        end
    end

    LoopInGameThreadAfterFrames(30,function()
        if not active then return true end
        local ok,err=pcall(tick)
        if not ok then
            pcall(restore)
            log("Shared mission To Do panel unavailable: "..tostring(err))
            return true
        end
        return false
    end)

    return function()
        active=false
        pcall(restore)
    end
end




local function startPlayerPrompts(H,log,valid,initialWorld)
    local g=H.GetGameplayStatics()
    local game=g:GetGameInstance(initialWorld)
    local system=H.GetKismetSystemLibrary()
    local active=true
    local currentWorld,first,second
    local moved,pending
    local frame=0

    local function restore()
        local entry=moved
        moved,pending=nil,nil
        if entry and valid(entry.slot) then
            entry.slot:SetAnchors(entry.anchors)
            entry.slot:SetOffsets(entry.offsets)
        end
    end

    local function canvasSlot(popup)
        if popup:GetClass():GetFName():ToString()~="UI_Popup_InteractPrompt_C" then return end
        local widget=popup.ContextDisplay
        for _=1,5 do
            if not valid(widget) then return end
            if widget:GetFName():ToString()=="Border_30" then
                local slot=widget.Slot
                if valid(slot) and slot:GetClass():GetFName():ToString()=="CanvasPanelSlot" then return slot end
                return
            end
            widget=widget:GetParent()
        end
    end

    local function place(popup,address)
        if moved and moved.address==address and valid(moved.slot) then return end
        if moved then restore() end
        if not address then pending=nil return end

        if pending and pending.address==address and frame<pending.nextFrame then return end
        local slot=canvasSlot(popup)
        if not valid(slot) then
            pending={address=address,nextFrame=frame+4}
            return
        end
        pending=nil

        local a=slot:GetAnchors()
        local o=slot:GetOffsets()
        moved={
            address=address,
            slot=slot,
            anchors={Minimum={X=a.Minimum.X,Y=a.Minimum.Y},Maximum={X=a.Maximum.X,Y=a.Maximum.Y}},
            offsets={Left=o.Left,Top=o.Top,Right=o.Right,Bottom=o.Bottom}
        }
        local y=0.405
        slot:SetAnchors({Minimum={X=a.Minimum.X,Y=y},Maximum={X=a.Maximum.X,Y=y}})
        slot:SetOffsets({Left=o.Left,Top=0,Right=o.Right,Bottom=o.Bottom})
        log("Positioned P1 interaction prompt; already in viewport="..tostring(popup:IsInViewport()))
    end

    local function tick()
        frame=frame+1
        local w=valid(game) and game:GetWorld()
        if not valid(w) then
            restore()
            currentWorld,first,second=nil,nil,nil
            return
        end
        local address=w:GetAddress()
        if address~=currentWorld or frame%30==0 or not (valid(first) and valid(second)) then
            if address~=currentWorld then restore() end
            currentWorld=address
            if not system:IsStandalone(w) or g:GetNumLocalPlayerControllers(w)~=2 or g:GetNumPlayerControllers(w)~=2 then
                restore()
                first,second=nil,nil
                return
            end
            first=g:GetPlayerController(w,0)
            second=g:GetPlayerController(w,1)
            if not (valid(first) and valid(second)) then restore() return end
        end

        local p1=first.w_ContextPopup
        local p2=second.w_ContextPopup
        local address1=valid(p1) and p1:GetAddress()
        if address1 and valid(p2) and address1==p2:GetAddress() then
            restore()
            return
        end
        place(p1,address1)
    end

    LoopInGameThreadAfterFrames(1,function()
        if not active then return true end
        local ok,err=pcall(tick)
        if not ok then
            pcall(restore)
            log("Player interaction prompt positioning stopped: "..tostring(err))
            return true
        end
        return false
    end)

    return function()
        active=false
        pcall(restore)
    end
end

local stopPlayerPrompts
local stopObjectiveHUD
local stopRoute
-- The launcher substitutes the session path when staging this script.
local path="@COUCHPAIR_PAD_FILE@"
local function connect()
    if stopRoute then stopRoute() end
    stopRoute=startRoute(H,log,valid,path)
end
local function restore()
    if previous then
        local settings = H.GetGameMapsSettings()
        settings.bUseSplitscreen = previous.split
        settings.bOffsetPlayerGamepadIds = previous.offset
        previous = nil
    end
end
local function run(action)
    local world = H.GetWorld()
    if not valid(world) then return log("Wait for solo gameplay.") end
    local system = H.GetKismetSystemLibrary()
    if not valid(system) or system:IsStandalone(world) ~= true then
        return log("Stopped. Standalone world not confirmed.")
    end
    local g = H.GetGameplayStatics()
    local n = g:GetNumLocalPlayerControllers(world)
    if n ~= g:GetNumPlayerControllers(world) then
        return log("Stopped. Non-local controllers.")
    end
    if action == "check" then
        log("Local controllers: " .. tostring(n))
        for i = 0, n-1 do
            local pawn = g:GetPlayerPawn(world, i)
            log("Player " .. (i+1) .. " character: " .. (valid(pawn) and pawn:GetFullName() or "missing"))
            if valid(pawn) then
                local pos = pawn:K2_GetActorLocation()
                log(string.format("P%d position %.0f %.0f %.0f",i+1,pos.X,pos.Y,pos.Z))
            end
        end
        return
    end
    if action == "remove" then
        if n ~= 2 or not added then return log("No tracked second player. Exit to reset.") end
        local second = g:GetPlayerController(world, 1)
        if not valid(second) or second:GetAddress() ~= added then return log("Controller changed. Exit to reset.") end
        if stopRoute then stopRoute() stopRoute=nil end
        if stopPlayerPrompts then stopPlayerPrompts() stopPlayerPrompts=nil end
        if stopObjectiveHUD then stopObjectiveHUD() stopObjectiveHUD=nil end
        g:RemovePlayer(second, true)
        added = nil
        restore()
        return log("Requested removal of player 2.")
    end
    if n==2 and added then connect() return log('Reconnected.') end
    if n ~= 1 or added then return log("Need exactly one player. Restart to reset.") end
    if not valid(g:GetPlayerPawn(world, 0)) or g:IsGamePaused(world) then
        return log("Unpause and wait until you can move in solo play.")
    end
    local settings = H.GetGameMapsSettings()
    if not valid(settings) or type(settings.bUseSplitscreen) ~= "boolean"
        or type(settings.bOffsetPlayerGamepadIds) ~= "boolean" then return log("Unavailable split-screen settings.") end
    previous = {split = settings.bUseSplitscreen, offset = settings.bOffsetPlayerGamepadIds}
    settings.bUseSplitscreen = true
    settings.bOffsetPlayerGamepadIds = false
    log("Requesting a second local controller.")
    local second = g:CreatePlayer(world, 1, true)
    if not valid(second) then
        restore()
        return log("No second controller returned. Exit to reset.")
    end
    added = second:GetAddress()
    connect()
    stopObjectiveHUD=startObjectiveHUD(H,log,valid)
    stopPlayerPrompts=startPlayerPrompts(H,log,valid,world)
    log("Controller created. Verify two views and separate movement.")
end
local function bind(key, action)
    RegisterKeyBind(key, {ModifierKey.CONTROL}, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(run, action)
            if not ok then
                if not added then pcall(restore) end
                log("Error: " .. tostring(err) .. ". Exit to reset.")
            end
        end)
    end)
end
bind(Key.Y, "add")
bind(Key.U, "remove")
bind(Key.F8, "check")
log("Ready. Solo only. Ctrl+Y adds, Ctrl+F8 checks, Ctrl+U removes.")
