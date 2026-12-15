-- CouchPair. Standalone solo only.
local H = require("UEHelpers")
local added, previous
local function log(message) print("[CouchPair] " .. tostring(message) .. "\n") end
local function valid(obj) return obj and obj:IsValid() end
-- A controller from the level being unloaded can still appear in a global
-- object search. Once connected, always follow this session's game instance.
local function sessionWorld()
    if not added then return H.GetWorld() end
    if valid(added.game) then return added.game:GetWorld() end
end

local function startRoute(H,log,valid,path,checkResults)
 local state,active={},true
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
    local w=sessionWorld()
    if not valid(w) or not H.GetKismetSystemLibrary():IsStandalone(w) then return end
    local g=H.GetGameplayStatics()
    local n=g:GetNumLocalPlayerControllers(w)
    if n<1 or n>2 or g:GetNumPlayerControllers(w)~=n then return end
    local first=g:GetPlayerController(w,0)
    local second=n==2 and g:GetPlayerController(w,1) or nil
    if not valid(first) or (n==2 and not valid(second)) then return end
    if checkResults(g,w,first,second) or n~=2 then return end
    if prevWorld~=w:GetAddress() then prevWorld=w:GetAddress() state={} seq=nil end
    local d=read(g:GetRealTimeSeconds(w))
    for i=0,1 do
        local pc=i==0 and first or second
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
 local function stop(holdPrimary)
    active=false
    local w=sessionWorld()
    if valid(w) and H.GetKismetSystemLibrary():IsStandalone(w) then
        local g=H.GetGameplayStatics()
        for i=0,math.min(1,g:GetNumLocalPlayerControllers(w)-1) do
            local p=g:GetPlayerPawn(w,i)
            if valid(p) and state[i] and state[i].addr==p:GetAddress() and state[i].redirect
                and not (i==0 and holdPrimary) then
                p:EnableInput(g:GetPlayerController(w,i))
            end
        end
    end
 end
 LoopInGameThreadAfterFrames(1,function()
    if not active then return true end
    local ok,e=pcall(tick)
    if not ok then log("Router stopped: "..tostring(e)) pcall(stop) return true end
    return not active
 end)
 return stop
end

local function visible(widget)
    if not valid(widget) then return false end
    local v=widget:GetVisibility()
    return v~=1 and v~=2 -- collapsed / hidden
end

local function same(a,b)
    return valid(a) and valid(b) and a:GetAddress()==b:GetAddress()
end

-- Both HUDs draw the same screen-space list. The game can keep five rows
-- by replacing a finished task immediately, so neither copy is a subset.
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
        local bar=tonumber(row.TaskProgress.Percent)
        if title=="" or values[title]~=nil or not bar then return end
        values[title]=bar
    end
    return values,count
end

local function advanced(candidate,other)
    local a,b=candidate.tasks,other.tasks
    if not a or not b then return end
    if candidate.count==0 or other.count==0 then
        -- An initially empty HUD is still loading. An active list which
        -- just lost its final row is evidence of completion.
        if candidate.finished~=other.finished then return candidate.finished end
        if candidate.count~=other.count then return candidate.count>0 end
        return
    end
    local ahead,behind,extra,missing=false,false,false,false
    for title,value in pairs(a) do
        if b[title]==nil then extra=true
        elseif value>b[title]+0.001 then ahead=true
        elseif value<b[title]-0.001 then behind=true end
    end
    for title in pairs(b) do if a[title]==nil then missing=true end end
    if missing~=extra then return missing end
    if missing and candidate.retired~=other.retired then return candidate.retired>other.retired end
    if ahead~=behind then return ahead end
end

local function startObjectiveHUD(H,log,valid)
    local panels={}
    local worldAddress,preferred
    local refresh,revision=0,0
    local active=true

    local function reveal(panel)
        local list=panel.list
        if panel.opacity and valid(list) and list:GetRenderOpacity()==0 then
            list:SetRenderOpacity(panel.opacity)
        end
        panel.opacity=nil
    end

    local function suppress(panel)
        local opacity=panel.list:GetRenderOpacity()
        if opacity>0 then
            panel.opacity=opacity
            panel.list:SetRenderOpacity(0)
        end
    end

    local function restorePanel(panel)
        reveal(panel)
        if panel.challenge then reveal(panel.challenge) end
    end

    local function reset()
        for _,panel in pairs(panels) do restorePanel(panel) end
        panels,preferred,refresh={},nil,0
    end

    local function refreshPanels(g,w)
        local nextPanels={}
        local primary=g:GetPlayerController(w,0)
        local primaryHUD=valid(primary) and primary.w_PlayerStatsHUD
        for _,hud in ipairs(FindAllOf("UI_PlayerStatsHUD_C") or {}) do
            if valid(hud) and hud:IsInViewport() and valid(hud.UI_ToDoListParent) then
                local list=hud.UI_ToDoListParent
                local id=list:GetAddress()
                local p=panels[id] or {id=id,retired=0,finished=false}
                p.hud,p.list=hud,list
                p.primary=same(hud,primaryHUD) or (not valid(primaryHUD) and same(hud:GetOwningPlayer(),primary))
                local challenge=hud.UI_ChallengeList
                if p.challenge and not same(p.challenge.list,challenge) then
                    reveal(p.challenge)
                    p.challenge=nil
                end
                if valid(challenge) and not p.challenge then p.challenge={list=challenge} end
                nextPanels[id]=p
            end
        end
        for id,p in pairs(panels) do if not nextPanels[id] then restorePanel(p) end end
        panels=nextPanels
    end

    local function update(p)
        local ok,values,count=pcall(taskProgress,p.list)
        if not ok or not values then return end -- a row is being rebuilt
        for title in pairs(p.tasks or {}) do
            if not values[title] then p.retired=revision break end
        end
        -- A HUD which clears an entire page during a refresh is not done.
        p.finished=count==0 and (p.finished or (p.id==preferred and p.count==1))
        p.tasks,p.count=values,count
    end

    local function tick()
        local w=sessionWorld()
        local g=H.GetGameplayStatics()
        if not valid(w) or not H.GetKismetSystemLibrary():IsStandalone(w)
            or g:GetNumLocalPlayerControllers(w)~=2 or g:GetNumPlayerControllers(w)~=2 then
            reset()
            return
        end
        if worldAddress~=w:GetAddress() then reset() worldAddress=w:GetAddress() end
        if refresh<=0 then
            refreshPanels(g,w)
            refresh=next(panels) and 8 or 2
        end
        refresh,revision=refresh-1,revision+1
        local best
        for _,p in pairs(panels) do
            p.active=visible(p.hud) and p.hud:IsInViewport() and p.hud:GetRenderOpacity()>0
            p.draw=p.active and visible(p.list) and (p.opacity~=nil or p.list:GetRenderOpacity()>0)
            if p.draw then
                update(p)
                local better
                if best then better=advanced(p,best) end
                if not best or better or (better==nil and
                    (p.id==preferred or best.id~=preferred and p.primary and not best.primary)) then
                    best=p
                end
            end
        end
        -- MissionTime is a child of UI_ChallengeList. Keep this entire
        -- shared panel opposite the live tasks, including when P2 has the
        -- newer list. Never suppress the only available challenge copy.
        local challenges
        for _,p in pairs(panels) do
            local c=p.challenge
            if p.active and c and visible(c.list) and (c.opacity or c.list:GetRenderOpacity()>0) then
                if not challenges or challenges==best or (not best and not p.primary) then
                    challenges=p
                end
            end
        end
        for _,p in pairs(panels) do
            if p.draw and p~=best then suppress(p) else reveal(p) end
            if p.challenge then
                if p.active and challenges and not same(p.challenge.list,challenges.challenge.list)
                    and visible(p.challenge.list) then
                    suppress(p.challenge)
                else
                    reveal(p.challenge)
                end
            end
        end
        if best and best.id~=preferred then
            preferred=best.id
            log("Selected shared To Do list, rows="..tostring(best.count))
        end
    end

    LoopInGameThreadAfterFrames(12,function()
        if not active then return true end
        local ok,err=pcall(tick)
        if not ok then
            pcall(reset)
            log("Shared mission To Do panel unavailable: "..tostring(err))
            return true
        end
        return false
    end)

    return function()
        active=false
        pcall(reset)
    end
end

-- UMG's AddToViewport gives both HUDs the whole monitor. Attach at the
-- root, so labels, animations and new child widgets follow the same player.
-- GetOwningPlayer() alone is ambiguous here: both HUDs can report P1.
local function className(object)
    return object:GetClass():GetFName():ToString()
end

local function openScreen(widget)
    return visible(widget) and widget:IsInViewport() and widget:GetRenderOpacity()>0
end

-- A controller can focus a menu embedded in a canvas rather than added
-- directly to the viewport. A stale, detached widget cannot block play.
local function focusedScreen(widget)
    if not visible(widget) or widget:GetRenderOpacity()<=0 then return false end
    if widget:IsInViewport() then return true end
    local parent=widget:GetParent()
    if not valid(parent) then return false end
    while valid(parent) do
        if not visible(parent) or parent:GetRenderOpacity()<=0 then return false end
        parent=parent:GetParent()
    end
    return true
end

local function results(pc)
    if not valid(pc) then return end
    local menu=pc.w_PostGameUI
    if openScreen(menu) then return menu end
    if valid(menu) and same(pc.CurrentFocusUI,menu) and focusedScreen(menu) then return menu end
end

local function sharedScreen(name)
    local lower=name:lower()
    for _,word in ipairs({"menu","loadingscreen","missionend","endmission","missionresults","retrymission",
        "unlockeditemscreen","worldmap","missionselection","roguelike","pause","credits",
        "wardrobe","dialogue","tutorialwindow","serverconnecting","transition","bosshealth","quotasuccess"}) do
        if lower:find(word,1,true) then return true end
    end
    return false
end

local function anchorCopy(a)
    return {Minimum={X=a.Minimum.X,Y=a.Minimum.Y},Maximum={X=a.Maximum.X,Y=a.Maximum.Y}}
end

local function releaseOwner(change)
    local widget=change.widget
    if not valid(widget) then return end
    if valid(change.originalPawn) and same(widget["As Player Raccoon"],change.assignedPawn) then
        widget["As Player Raccoon"]=change.originalPawn
    end
    if valid(change.from) and same(widget:GetOwningPlayer(),change.to) then
        widget:SetOwningPlayer(change.from)
    end
end

local function resetLayout(entry)
    for _,change in pairs(entry.changes or {}) do pcall(releaseOwner,change) end
    if valid(entry.slot) then
        entry.slot:SetAnchors(entry.slotAnchors)
        entry.slot:SetOffsets(entry.offsets)
    end
    if entry.anchors and valid(entry.widget) then
        entry.widget:SetAnchorsInViewport(entry.anchors)
    end
end

-- This prompt uses a fixed pixel offset from screen center. On a
-- half-height canvas the offset can push it past the bottom edge.
local function fitPrompt(entry)
    local child=entry.widget.ContextDisplay
    for _=1,6 do
        if not valid(child) then return end
        local slot=child.Slot
        if valid(slot) and className(slot)=="CanvasPanelSlot" then
            local a,o=slot:GetAnchors(),slot:GetOffsets()
            entry.slot,entry.slotAnchors=slot,anchorCopy(a)
            entry.offsets={Left=o.Left,Top=o.Top,Right=o.Right,Bottom=o.Bottom}
            local y=entry.anchors and 0.81 or (entry.index+0.81)/2
            slot:SetAnchors({Minimum={X=a.Minimum.X,Y=y},Maximum={X=a.Maximum.X,Y=y}})
            slot:SetOffsets({Left=o.Left,Top=0,Right=o.Right,Bottom=o.Bottom})
            return
        end
        child=child:GetParent()
    end
end

local function placeRoot(entry)
    local root=entry.widget
    local a=anchorCopy(root:GetAnchorsInViewport())
    entry.anchors=a
    local half=anchorCopy(a)
    half.Minimum.Y=(entry.index+a.Minimum.Y)/2
    half.Maximum.Y=(entry.index+a.Maximum.Y)/2
    root:SetAnchorsInViewport(half)
    entry.half=half
end

local function refit(entry)
    -- Reusing an existing widget can reset its layout. Reapply the saved
    -- target instead of dividing the height a second time.
    local a=entry.widget:GetAnchorsInViewport()
    if a.Minimum.Y~=entry.half.Minimum.Y or a.Maximum.Y~=entry.half.Maximum.Y then
        entry.widget:SetAnchorsInViewport(entry.half)
    end
end

local function startPlayerHUD(initialWorld)
    local g=H.GetGameplayStatics()
    local game=g:GetGameInstance(initialWorld)
    local system=H.GetKismetSystemLibrary()
    local widgetClass=StaticFindObject("/Script/UMG.UserWidget")
    local active,worldAddress=true,nil
    local layouts,fields,reported={},{},{}
    local refresh=0

    local function clear()
        for _,entry in pairs(layouts) do pcall(resetLayout,entry) end
        layouts={}
    end

    local function widgetFields(source)
        local cls=source:GetClass()
        local key=cls:GetAddress()
        if not fields[key] then
            local names={}
            -- Inspect Blueprint fields once per class. Skip native engine
            -- internals and cache names only, never pointers to FProperties.
            while valid(cls) and cls:GetFName():ToString():match("_C$") do
                cls:ForEachProperty(function(f)
                    if f:IsA(PropertyTypes.ObjectProperty) then
                        names[#names+1]=f:GetFName():ToString()
                    end
                end)
                cls=cls:GetSuperStruct()
            end
            fields[key]=names
        end
        return fields[key]
    end

    -- SetOwningPlayer on the HUD alone leaves existing child UserWidgets
    -- bound to P1. Only follow widgets inside this specific widget tree.
    -- A Blueprint object reference by itself does not prove containment.
    local function embedded(parent,field)
        local child=parent[field]
        if not valid(child) or not child:IsA(widgetClass) then return end
        local tree=child:GetOuter()
        if valid(tree) and className(tree)=="WidgetTree" and same(tree:GetOuter(),parent) then
            return child
        end
    end

    local function syncHUDOwner(entry,first,second,w)
        local hud=entry.widget
        if not same(hud,second.w_PlayerStatsHUD) or not valid(first.w_PlayerStatsHUD)
            or same(hud,first.w_PlayerStatsHUD) or not valid(second.Player)
            or same(first.Player,second.Player) or not added
            or (added.player and second.Player:GetAddress()~=added.player) then return end
        local seen={}
        local changes=entry.changes or {}
        entry.changes=changes
        local host,guest=g:GetPlayerPawn(w,0),g:GetPlayerPawn(w,1)
        local playing=valid(guest) and className(guest)=="BP_Raccoon_C" and not same(host,guest)
        local function visit(widget)
            local id=widget:GetAddress()
            if seen[id] then return end
            seen[id]=true
            local owner=widget:GetOwningPlayer()
            if same(owner,first) then
                local ok,accepted=pcall(function()
                    widget:SetOwningPlayer(second)
                    return same(widget:GetOwningPlayer(),second)
                end)
                if not ok or not accepted then
                    local key="owner:"..className(widget)
                    if not reported[key] then log("P2 HUD owner rejected by "..className(widget)) end
                    reported[key]=true
                    return
                end
                local change=changes[id] or {widget=widget}
                change.from,change.to=first,second
                changes[id]=change
            elseif not same(owner,second) then return end
            -- The wheel cached a pawn at construction. Changing the UMG
            -- owner alone left P2's bar following P1. Only repair a known
            -- stale source, never arbitrary pawn fields in the task feed.
            local kind=className(widget)
            if playing and (kind=="UI_StaminaWheel_v02_C" or kind=="StaminaWheel_C") then
                local cached=widget["As Player Raccoon"]
                local change=changes[id] or {widget=widget}
                if valid(cached) and not same(cached,guest)
                    and (same(cached,host) or same(cached,change.assignedPawn))
                    and same(widget:GetOwningPlayerPawn(),guest) then
                    widget["As Player Raccoon"]=guest
                    change.originalPawn,change.assignedPawn=change.originalPawn or cached,guest
                    changes[id]=change
                end
            end
            for _,field in ipairs(widgetFields(widget)) do
                local ok,child=pcall(embedded,widget,field)
                if ok and child then visit(child) end
            end
        end
        visit(hud)
        for id,change in pairs(changes) do
            if not seen[id] then
                pcall(releaseOwner,change)
                changes[id]=nil
            end
        end
    end

    local function viewportWidget(source,field)
        local widget=source[field]
        if valid(widget) and widget:IsA(widgetClass) and widget:IsInViewport() then return widget end
    end

    local function collect(roots,source,index)
        if not valid(source) then return end
        for _,field in ipairs(widgetFields(source)) do
            local ok,widget=pcall(viewportWidget,source,field)
            if ok and widget then
                local id=widget:GetAddress()
                if roots[id] and roots[id].index~=index then
                    roots[id].index=nil -- a single object shared by both players
                elseif not roots[id] then
                    local name=className(widget)
                    if not sharedScreen(name) then
                        roots[id]={widget=widget,index=index,name=name}
                    end
                end
            end
        end
    end

    local function tick()
        local w=valid(game) and game:GetWorld()
        if not valid(w) or not system:IsStandalone(w) or g:GetNumLocalPlayerControllers(w)~=2
            or g:GetNumPlayerControllers(w)~=2 then clear() return end
        if worldAddress~=w:GetAddress() then
            clear()
            worldAddress=w:GetAddress()
            fields={}
        end
        refresh=(refresh+1)%6
        local roots,controllers={},{}
        for i=0,1 do
            local pc=g:GetPlayerController(w,i)
            if not valid(pc) then clear() return end
            controllers[i]=pc
            collect(roots,pc,i)
            collect(roots,g:GetPlayerPawn(w,i),i)
            collect(roots,pc.MyHUD,i)
        end
        for id,entry in pairs(layouts) do
            if not roots[id] or roots[id].index~=entry.index or not valid(entry.widget) then
                pcall(resetLayout,entry)
                layouts[id]=nil
            end
        end
        for id,entry in pairs(roots) do
            if entry.index and not layouts[id] then
                local ok,err=pcall(placeRoot,entry)
                if not ok then
                    entry.anchors=nil
                    if not reported[entry.name] then log("HUD layout unavailable: "..entry.name.." "..tostring(err)) end
                elseif not reported[entry.name] then
                    log("Player viewport: "..entry.name)
                end
                reported[entry.name]=true
                layouts[id]=entry
            end
            local placed=layouts[id]
            if placed and placed.index==1 and placed.name=="UI_PlayerStatsHUD_C"
                and not placed.ownerFailed and (placed==entry or refresh==0) then
                local ok,err=pcall(syncHUDOwner,placed,controllers[0],controllers[1],w)
                if not ok then
                    placed.ownerFailed=true
                    log("P2 HUD ownership unavailable: "..tostring(err))
                end
            end
            if refresh==0 and placed and placed.half then pcall(refit,placed) end
            if placed and placed.name=="UI_Popup_InteractPrompt_C" and not valid(placed.slot) then
                pcall(fitPrompt,placed)
            end
        end
    end

    LoopInGameThreadAfterFrames(5,function()
        if not active then return true end
        local ok,err=pcall(tick)
        if not ok then
            clear()
            log("Player HUD layout unavailable: "..tostring(err))
            return true
        end
        return false
    end)

    return function()
        active=false
        local old=layouts
        clear()
        return old
    end
end

local stopPlayerHUD
local stopObjectiveHUD
local stopRoute
-- The launcher substitutes the session path when staging this script.
local path="@COUCHPAIR_PAD_FILE@"
local function restore()
    if previous then
        local settings = H.GetGameMapsSettings()
        settings.bUseSplitscreen = previous.split
        settings.bOffsetPlayerGamepadIds = previous.offset
        previous = nil
    end
end
local function playerAddress(pc)
    local player=pc.Player
    if valid(player) then return player:GetAddress() end
end

local function tracked(g,w,second)
    if not added or not valid(second) or not same(g:GetGameInstance(w),added.game) then return false end
    -- PlayerControllers get recreated on map travel. ULocalPlayer persists.
    if added.player then return playerAddress(second)==added.player end
    return second:GetAddress()==added.controller
end

local function usable(button)
    if not valid(button) then return false end
    local child=button
    while valid(child) do
        if not visible(child) or not child:GetIsEnabled() or child:GetRenderOpacity()<=0 then return false end
        local parent=child:GetParent()
        if valid(parent) and className(parent)=="WidgetSwitcher" and not same(parent:GetActiveWidget(),child) then
            return false
        end
        child=parent
    end
    return true
end

local function focusButton(pc,button)
    if not usable(button) then return false end
    -- This game's main-menu widget can be visible and enabled while
    -- only the nested UButton accepts Slate focus. Check both layers.
    if className(button)=="UI_Button_MainMenu_C" then
        button=button.MenuButton
        if not usable(button) then return false end
    end
    button:SetUserFocus(pc)
    return button:HasUserFocus(pc)
end

local function focusContinue(pc,menu)
    -- Results can animate in with the button disabled. Focus once, without
    -- activating anything or forcing focus back after the user navigates.
    local tries=0
    LoopInGameThreadAfterFrames(5,function()
        tries=tries+1
        local ok,done=pcall(function()
            if tries>180 or added or not same(results(pc),menu) then return true end
            if menu:GetRenderOpacity()<=0 then return end
            -- A reward overlay can sit above the results. Only use its
            -- buttons when the host actually has that overlay active.
            local overlay=pc.CurrentFocusUI
            if valid(overlay) and className(overlay)=="UI_UnlockedItemScreen_C" and focusedScreen(overlay) then
                return focusButton(pc,overlay.ContinueButton) or focusButton(pc,overlay.ContinueButton_02)
            end
            if focusButton(pc,menu.NextButton) then return true end
            local page=menu.w_ResultsV2
            if visible(page) and page:GetRenderOpacity()>0 then
                return focusButton(pc,page.ContinueButton) or focusButton(pc,page.ContinueButton_02)
            end
        end)
        if not ok then log("Use the mouse for results: "..tostring(done)) return true end
        return done==true
    end)
end

-- Disable only the pawn. The controller and UMG still receive menu input.
-- Releasing the reader alone would let A reach the spectator during fades.
local function holdGameplay(g,w,pc,menu)
    local pawn=g:GetPlayerPawn(w,0)
    if not valid(pawn) then return end
    local kind=className(pawn)
    if kind~="BP_RaccoonSpectator_C" and kind~="BP_Raccoon_C" then return end
    pawn:DisableInput(pc)
    LoopInGameThreadAfterFrames(2,function()
        if added or not valid(w) or not valid(pc) or not valid(pawn) then return true end
        if same(results(pc),menu) then return false end
        if H.GetKismetSystemLibrary():IsStandalone(w) and same(pc,g:GetPlayerController(w,0))
            and same(pawn,g:GetPlayerPawn(w,0)) then pawn:EnableInput(pc) end
        return true
    end)
end

local function leaveSplit(g,w,first,second,menu)
    local duplicate
    if second then
        if not tracked(g,w,second) then
            return log("No matching second local player. Kept the session intact.")
        end
        duplicate=second.w_PostGameUI
        g:RemovePlayer(second,true)
        if g:GetNumLocalPlayerControllers(w)~=1 then
            log("Player removal unconfirmed. Ctrl+U retries, Ctrl+Y reconnects.")
            return
        end
    end
    if stopRoute then stopRoute(valid(menu)) stopRoute=nil end
    local oldHUD=stopPlayerHUD and stopPlayerHUD() or {}
    stopPlayerHUD=nil
    if stopObjectiveHUD then stopObjectiveHUD() stopObjectiveHUD=nil end
    added=nil
    restore()
    log("Returned to one local player.")
    -- AddToViewport widgets can outlive their controller. Never leave an
    -- orphaned P2 layer above the host's UI to intercept mouse clicks.
    local function collapse(widget)
        if valid(widget) and widget:IsInViewport() then widget:SetVisibility(1) end
    end
    for _,entry in pairs(oldHUD) do
        if entry.index==1 then pcall(collapse,entry.widget) end
    end
    if valid(menu) then
        if not same(menu,duplicate) then pcall(collapse,duplicate) end
        holdGameplay(g,w,first,menu)
        focusContinue(first,menu)
    end
end

local function menuInput(pc)
    if not valid(pc) then return false end
    if openScreen(pc.w_PauseMenu) then return true end
    -- Losing a mission opens a retry dialog and can keep the pair in
    -- the hideout. Do not send A to a spectator or remove P2 here.
    local focus=pc.CurrentFocusUI
    return valid(focus) and className(focus)=="UI_RetryMissionScreen_C" and focusedScreen(focus)
end

local function checkResults(g,w,first,second)
    local menu=results(first)
    if not menu and not results(second) then
        return menuInput(first) or menuInput(second)
    end
    -- Ignore A as soon as either copy opens. Wait for the host's actual
    -- results widget. Spectating, a capture or empty tasks do not end play.
    if menu and (not second or tracked(g,w,second)) and not added.ending then
        added.ending=true
        log("P1 mission results visible. Returning control to the game.")
        leaveSplit(g,w,first,second,menu)
    end
    return true
end

local function connect()
    if stopRoute then stopRoute() end
    stopRoute=startRoute(H,log,valid,path,checkResults)
end
local function run(action)
    local world = sessionWorld()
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
    local first=g:GetPlayerController(world,0)
    if not valid(first) then return log("Wait for the first local controller.") end
    local menu=results(first)
    if action=="remove" then
        if n==1 and menu then
            if added then return leaveSplit(g,world,first,nil,menu) end
            return focusContinue(first,menu)
        end
        if n~=2 or not added then return log("No tracked second player.") end
        added.ending=nil
        return leaveSplit(g,world,first,g:GetPlayerController(world,1),menu)
    end
    if menu then return log("Finish the results screen before adding a player.") end
    if n==2 and tracked(g,world,g:GetPlayerController(world,1)) then
        added.ending=nil
        connect()
        return log("Reconnected.")
    end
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
    added={controller=second:GetAddress(),player=playerAddress(second),game=g:GetGameInstance(world)}
    connect()
    stopObjectiveHUD=startObjectiveHUD(H,log,valid)
    stopPlayerHUD=startPlayerHUD(world)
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
