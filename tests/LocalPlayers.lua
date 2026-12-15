-- Run from the repository root with Lua 5.4. No game installation required.
-- These are small interface doubles, not an end-to-end controller test.
local keys, loops = {}, {}
local world, engine, settings, system, game = {}, {}, {}, {}, {}
local players, pawns, count = {}, {}, 1
local now, standalone, networkPlayers = 4, false, 0
local function obj(t)
    t = t or {}
    function t:IsA() return false end
    function t:IsValid() return true end
    function t:GetAddress() return self end
    return t
end
local function name(text)
    return {ToString = function() return text end}
end
local function class(label)
    return obj({GetFName = function() return name(label) end})
end
PropertyTypes={ObjectProperty=1}
local widgetClass=obj()
function StaticFindObject(key) assert(key=="/Script/UMG.UserWidget"); return widgetClass end
local function actor(label,player)
    local cls=class(label)
    function cls:GetSuperStruct() return nil end
    function cls:ForEachProperty(callback)
        for _,field in ipairs({"Player","w_PlayerStatsHUD","w_ContextPopup","w_KnockoutTime",
            "w_EscapesInSP","w_PostGameUI","w_PauseMenu","NewEffect","StopSpectatingPrompt"}) do
            callback({IsA=function(_,kind) return kind==1 end,GetFName=function() return name(field) end})
        end
    end
    return obj({Player=player,GetClass=function() return cls end})
end

obj(world)
obj(engine)
obj(system)
obj(game)
obj(settings)
settings.bUseSplitscreen = false
settings.bOffsetPlayerGamepadIds = true
function system:IsStandalone() return standalone end
function game:GetWorld() return world end
function engine:GetGameInstance() return game end
function engine:GetPlayerController(_,i) return players[i] end
function engine:GetPlayerPawn(_,i) return pawns[i] end
function engine:GetNumLocalPlayerControllers() return count end
function engine:GetNumPlayerControllers() return count + networkPlayers end
function engine:IsGamePaused() return false end
function engine:GetRealTimeSeconds() return now end
function engine:CreatePlayer(_,index,spawn)
    assert(index == 1 and spawn and count == 1)
    count = 2
    return players[1]
end
function engine:RemovePlayer(pc)
    assert(pc == players[1])
    count = 1
end
for i = 0,1 do
    players[i] = actor("BP_PlayerController_C",obj())
    local cls=actor("BP_Raccoon_C")
    pawns[i] = obj({
        GetClass = cls.GetClass,
        DisableInput = function(self,pc) assert(pc == players[i]); self.routed = true end,
        EnableInput = function(self,pc) assert(pc == players[i]); self.routed = false end,
        InpAxisEvt_MoveForward_K2Node_InputAxisEvent_79 = function(self,v) self.y = v end,
        InpAxisEvt_MoveRight_K2Node_InputAxisEvent_90 = function(self,v) self.x = v end,
        InpActEvt_Interact_K2Node_InputActionEvent_2 = function(self) self.interacted = true end
    })
end
package.preload.UEHelpers = function()
    return {
        GetWorld = function() return world end,
        GetGameMapsSettings = function() return settings end,
        GetKismetSystemLibrary = function() return system end,
        GetGameplayStatics = function() return engine end
    }
end
Key, ModifierKey = { Y = 'Y', U = 'U', F8 = 'F8' }, { CONTROL = 1 }
function RegisterKeyBind(k,_,fn) keys[k] = fn end
function ExecuteInGameThread(fn) fn() end
function LoopInGameThreadAfterFrames(_,fn) table.insert(loops,fn); return #loops end
function CancelDelayedAction(i) loops[i] = function() return true end end
function FName(text) return name(text) end

local function panel(kind)
    local cls=class(kind or "UI_PlayerStatsHUD_C")
    function cls:GetSuperStruct() return nil end
    function cls:ForEachProperty(callback)
        for _,field in ipairs({"StaminaWheel","UI_StaminaWheel_v02","Gauge","Alias","External"}) do
            callback({IsA=function(_,kind) return kind==1 end,GetFName=function() return name(field) end})
        end
    end
    local p=obj({
        GetClass=function() return cls end,
        GetOuter=function(self) return self.outer end,
        anchors={Minimum={X=0,Y=0},Maximum={X=1,Y=1}},
        GetAnchorsInViewport=function(self) return self.anchors end,
        SetAnchorsInViewport=function(self,a) self.anchors=a end,
        SetVisibility=function(self,v) self.visibility=v end,
        GetIsEnabled=function(self) return not self.disabled end,
        GetParent=function(self) return self.parent end,
        opacity = 1,
        GetVisibility = function(self) return self.visibility or 4 end,
        IsInViewport = function(self) return not self.detached end,
        GetOwningPlayer = function(self) return self.owner or players[0] end,
        GetOwningPlayerPawn = function(self)
            for i=0,1 do if self:GetOwningPlayer()==players[i] then return pawns[i] end end
        end,
        SetOwningPlayer = function(self,pc)
            self.writes=(self.writes or 0)+1
            self.owner=pc
        end,
        GetRenderOpacity = function(self) return self.opacity end,
        SetRenderOpacity = function(self,x) self.opacity = x end
    })
    function p:IsA(c) return c==widgetClass end
    return p
end
local function embed(parent,field,kind)
    local tree=class("WidgetTree")
    local child=panel(kind)
    child.outer=obj({GetClass=function() return tree end,GetOuter=function() return parent end})
    child.detached=true -- embedded controls are not top-level viewport widgets
    parent[field]=child
    return child
end
local function row(title,progress)
    return obj({
        TaskText = obj({GetText = function() return name(title) end}),
        TaskProgress = obj({Percent = progress})
    })
end
local function hud(rows)
    local root, list = panel(), panel()
    list.TaskContainer = obj({
        GetChildrenCount = function() return #rows end,
        GetChildAt = function(_,i) return rows[i+1] end
    })
    root.UI_ChallengeList = panel("UI_ChallengeList_C")
    root.UI_ToDoListParent = list
    return root
end
local current = {row("Cans",0.25),row("Garden",0)}
local live, stale = hud(current), hud({row("Cans",0),row("Garden",0)})
local hostWheel=embed(live,"StaminaWheel","StaminaWheel_C")
local oldWheel=embed(stale,"StaminaWheel","StaminaWheel_C")
local wheel=embed(stale,"UI_StaminaWheel_v02","UI_StaminaWheel_v02_C")
local gauge=embed(wheel,"Gauge","UI_UnknownGauge_C")
wheel["As Player Raccoon"]=pawns[0]
gauge["As Player Raccoon"]=pawns[0]
hostWheel["As Player Raccoon"]=pawns[0]
stale.Alias=wheel
stale.External=hostWheel
local huds={stale,live}
function FindAllOf(key) assert(key=="UI_PlayerStatsHUD_C"); return huds end
players[0].w_PlayerStatsHUD=live
players[1].w_PlayerStatsHUD=stale
local ko,rescue=panel("UI_KnockoutTimer_C"),panel("UI_EscapesRemaining_C")
players[0].w_KnockoutTime=ko
players[1].w_EscapesInSP=rescue
local loading=panel("LoadingScreenIngame_C")
pawns[0].NewEffect=loading
local pause=panel("PauseMenu_C")
pause.visibility=2
players[0].w_PauseMenu=pause
local shared=panel("UI_Unknown_C")
players[0].NewEffect=shared
players[1].NewEffect=shared
local spectatorPrompt=panel("UI_StopSpectatingPrompt_C")
pawns[1].StopSpectatingPrompt=spectatorPrompt

local function popup()
    local slot = obj({
        anchors = {Minimum={X=0.5,Y=0.5}, Maximum={X=0.5,Y=0.5}},
        offsets = {Left=0,Top=300,Right=200,Bottom=50},
        GetClass = function() return class("CanvasPanelSlot") end,
        GetAnchors = function(self) return self.anchors end,
        GetOffsets = function(self) return self.offsets end,
        SetAnchors = function(self,a) self.anchors = a end,
        SetOffsets = function(self,o) self.offsets = o end
    })
    local p = panel()
    p.GetClass = function() return class("UI_Popup_InteractPrompt_C") end
    p.ContextDisplay = obj({GetFName = function() return name("Border_30") end, Slot=slot})
    return p,slot
end
local top, bottom
players[0].w_ContextPopup, top = popup()
players[1].w_ContextPopup, bottom = popup()

local realOpen = io.open
local packet
io.open = function(path,mode)
    if path ~= '@COUCHPAIR_PAD_FILE@' then return realOpen(path,mode) end
    return {read = function() return packet end, close = function() end}
end
dofile('CouchPair/main.lua')
keys.Y()
assert(count == 1 and not settings.bUseSplitscreen)
standalone,networkPlayers = true,1
keys.Y()
assert(count == 1)
networkPlayers = 0
keys.Y()
assert(count == 2 and settings.bUseSplitscreen and #loops == 3)
local function frame()
    for i=1,#loops do
        if loops[i] and loops[i]() then loops[i]=false end
    end
end
local function pad(buttons,x)
    return string.pack("<I2BBi2i2i2i2",buttons,0,0,x,0,0,0)
end
packet = string.pack("<I4I4",1,os.time()) .. pad(0,25000) .. pad(16384,-25000) .. string.pack("<I4",1)
assert(#packet == 36)
frame()
assert(pawns[0].x > 0 and pawns[1].x < 0 and pawns[1].interacted and not pawns[0].interacted)
assert(stale.UI_ToDoListParent.opacity == 0 and live.UI_ToDoListParent.opacity == 1)
local function half(p,index)
    assert(p.anchors.Minimum.Y==index/2 and p.anchors.Maximum.Y==(index+1)/2)
end
local function full(p)
    assert(p.anchors.Minimum.Y==0 and p.anchors.Maximum.Y==1)
end
half(live,0)
half(stale,1)
assert(live:GetOwningPlayer()==players[0] and not live.writes,"leave the host alone")
assert(stale:GetOwningPlayer()==players[1],"the second HUD still belongs to P1")
assert(stale:GetOwningPlayerPawn()==pawns[1],"P2's HUD must resolve P2's pawn")
assert(wheel:GetOwningPlayerPawn()==pawns[1] and oldWheel:GetOwningPlayer()==players[1])
assert(gauge:GetOwningPlayerPawn()==pawns[1],"follow widgets inside the guest's own widget tree")
assert(wheel["As Player Raccoon"]==pawns[1] and hostWheel["As Player Raccoon"]==pawns[0],
    "each wheel should read its own character")
assert(oldWheel["As Player Raccoon"]==nil and gauge["As Player Raccoon"]==pawns[0],
    "leave missing and unrelated references alone")
assert(wheel.writes==1 and not hostWheel.writes,"never claim a foreign widget through an alias")
full(wheel)
assert(not shared.writes and not pause.writes and not rescue.writes,"limit ownership changes to player HUDs")
half(ko,0)
half(rescue,1)
half(spectatorPrompt,1)
half(players[0].w_ContextPopup,0)
half(players[1].w_ContextPopup,1)
assert(top.anchors.Minimum.Y==0.81 and top.offsets.Top==0 and bottom.offsets.Top==0)
full(pause)
full(loading)
full(shared)
pause.visibility=4
rescue.anchors={Minimum={X=0,Y=0},Maximum={X=1,Y=1}}
packet=string.pack("<I4I4",2,os.time())..pad(16384,25000)..pad(0,0)..string.pack("<I4",2)
for _=1,7 do frame() end
assert(stale.writes==1,"do not continually reassign the owner")
assert(not pawns[0].interacted,"block interactions over a visible menu")
half(rescue,1)
pause.visibility=2
packet=nil
players[0].NewEffect=nil
frame()
half(shared,1)
players[1].NewEffect=nil
frame()
full(shared)
-- A re-added widget can retain its address but lose the player context.
stale.owner=players[0]
gauge.owner=players[0]
for _=1,6 do frame() end
assert(stale:GetOwningPlayer()==players[1] and stale.writes==2,"recover an ownership reset")
assert(gauge.writes==2 and gauge:GetOwningPlayer()==players[1],"correct a reused descendant")
local nextGauge=embed(wheel,"Gauge","UI_UnknownGauge_C")
for _=1,6 do frame() end
assert(nextGauge:GetOwningPlayer()==players[1] and gauge:GetOwningPlayer()==players[0],
    "transfer ownership when the game replaces an embedded control")
players[1].w_PlayerStatsHUD=live
frame()
assert(not live.writes and stale:GetOwningPlayer()==players[0],"restore a released HUD and ignore shared HUDs")
assert(nextGauge:GetOwningPlayer()==players[0] and wheel:GetOwningPlayer()==players[0],"restore nested ownership")
assert(wheel["As Player Raccoon"]==pawns[0],"restore the old wheel binding")
full(live)
local detachedOwner=obj()
stale.owner=detachedOwner
players[1].w_PlayerStatsHUD=stale
for _=1,6 do frame() end
assert(stale:GetOwningPlayer()==detachedOwner,"do not overwrite an unrelated owner")
stale.owner=players[0]
for _=1,6 do frame() end
assert(stale:GetOwningPlayerPawn()==pawns[1],"resume after the game restores its default")
table.remove(current,2)
now = now + 0.35
frame()
assert(stale.UI_ToDoListParent.opacity == 0 and live.UI_ToDoListParent.opacity == 1)
assert(not pawns[0].routed and not pawns[1].routed, "stale controller state")
-- Office. Both copies contain five different rows after a completed
-- task slides out. A transient empty/malformed row must not show both.
local function office()
    return {row("Eat donuts",0.875),row("Break coffee mugs",0),row("Eat a snack",0.5),
        row("Kidnap a robot vacuum",0),row("Destroy the manager's office",0)}
end
local office1,office2=office(),office()
live,stale=hud(office1),hud(office2)
players[0].w_PlayerStatsHUD=stale
players[1].w_PlayerStatsHUD=live
huds={stale,live}
world=obj()
frame()
assert(live:GetOwningPlayer()==players[1] and not stale.writes,"rebind the new HUD after travel")
assert(stale.UI_ToDoListParent.opacity==1 and live.UI_ToDoListParent.opacity==0,"P1 wins initial tie")
assert(stale.UI_ChallengeList.opacity==0 and live.UI_ChallengeList.opacity==1,"one timer opposite P1 tasks")
table.remove(office1,1)
office1[5]=row("Steal the manager's big portrait",0)
frame()
assert(stale.UI_ToDoListParent.opacity==0 and live.UI_ToDoListParent.opacity==1,"rotated task")
assert(stale.UI_ChallengeList.opacity==1 and live.UI_ChallengeList.opacity==0,"timer moves opposite P2 tasks")
stale.UI_ChallengeList.visibility=1
frame()
assert(live.UI_ChallengeList.opacity==1,"preserve the only active timer")
stale.UI_ChallengeList.visibility=4
frame()
office1[5]=obj()
stale.UI_ToDoListParent.opacity=0.8
frame()
assert(stale.UI_ToDoListParent.opacity==0 and live.UI_ToDoListParent.opacity==1,"rebuilding row")
office1[5]=row("Steal the manager's big portrait",0)
local extra=hud(office())
huds[3]=extra
for _=1,10 do frame() end
assert(stale.UI_ToDoListParent.opacity==0 and extra.UI_ToDoListParent.opacity==0 and live.UI_ToDoListParent.opacity==1)
for i=#office2,1,-1 do office2[i]=nil end
frame()
assert(stale.UI_ToDoListParent.opacity==0 and live.UI_ToDoListParent.opacity==1,"stale HUD cleared")
for i=#office1,1,-1 do office1[i]=nil; frame() end
assert(count==2 and stale.UI_ToDoListParent.opacity==0 and live.UI_ToDoListParent.opacity==1,"final task")
-- A replacement controller from another player must never be removed.
local p2=players[1]
players[1]=actor("BP_PlayerController_C",obj())
keys.U()
assert(count==2)
players[1]=actor("BP_PlayerController_C",p2.Player)
world=obj()
keys.U()
assert(count==1 and not settings.bUseSplitscreen and settings.bOffsetPlayerGamepadIds)
assert(live:GetOwningPlayer()==players[0],"restore previous owner when the player leaves")
assert(top.offsets.Top==300 and bottom.offsets.Top==300 and stale.UI_ToDoListParent.opacity==0.8)
full(live)
assert(live.UI_ChallengeList.opacity==1 and stale.UI_ChallengeList.opacity==1)
full(ko)
full(rescue)
full(spectatorPrompt)
print("PASS  Input, objective rotation, HUD ownership and restoration after travel")

-- Recreate both controllers as on a mission transition. Both actors can
-- be spectators long before the results have opened.
keys.Y()
world=obj()
for i=0,1 do
    players[i]=actor("BP_PlayerController_C",players[i].Player)
    pawns[i].GetClass=actor("BP_RaccoonSpectator_C").GetClass
    pawns[i].InpActEvt_Jump_K2Node_InputActionEvent_1=function(self) self.jump=true end
end
local host,other=panel("UI_MissionEndCombined_C"),panel("UI_MissionEndCombined_C")
host.visibility=2
players[0].w_PostGameUI=host
other.detached=true
players[1].w_PostGameUI=other
packet=string.pack("<I4I4",1,os.time())..pad(0,0)..pad(0,0)..string.pack("<I4",1)
frame()
assert(count==2 and pawns[0].routed)
full(host)
local retry=panel("UI_RetryMissionScreen_C")
retry.parent=panel("CanvasPanel")
retry.detached=true -- embedded inside the active screen
players[0].CurrentFocusUI=retry
packet=string.pack("<I4I4",2,os.time())..pad(4096,0)..pad(4096,0)..string.pack("<I4",2)
frame()
assert(count==2 and not pawns[0].jump and not pawns[1].jump,"retry dialog owns A and keeps P2")
full(retry)
players[0].CurrentFocusUI=nil
other.detached=false
packet=string.pack("<I4I4",2,os.time())..pad(4096,0)..pad(4096,0)..string.pack("<I4",2)
frame()
assert(count==2 and not pawns[0].jump and not pawns[1].jump,"P2 opens results first")
local button=panel("Button")
button.parent=panel("Border")
button.parent.visibility=1
host.NextButton=button
function button:SetUserFocus(pc) assert(pc==players[0]); self.focus=pc end
function button:HasUserFocus(pc) return self.focus==pc end
host.visibility=4
local player=players[1].Player
players[1].Player=nil
frame()
assert(count==2,"wait for controller identity")
players[1].Player=player
frame()
assert(count==1 and not pawns[0].jump and not pawns[1].jump)
assert(pawns[0].routed and not settings.bUseSplitscreen and settings.bOffsetPlayerGamepadIds,
    "suppress native spectator A until the menu closes")
assert(other.visibility==1 and host.visibility==4)
frame()
assert(not button.focus)
button.parent.visibility=4
frame()
assert(button.focus==players[0])
button.focus=nil
frame()
assert(not button.focus,"do not steal focus again after navigation")
keys.U()
frame()
assert(button.focus==players[0],"manual retry after auto removal")
keys.Y()
assert(count==1,"no new raccoon during results")
host.detached=true
frame()
assert(not pawns[0].routed,"release spectator input when results close")
keys.Y()
assert(count==2)
-- A single shared UI must survive removing P2. Try the alternate
-- results page when the main button is absent, and wait until enabled.
local combined,page=panel("UI_MissionEndCombined_C"),panel("UI_MissionResults_V2_C")
combined.w_ResultsV2=page
page.ContinueButton_02=button
button.disabled,button.focus=true,nil
players[0].w_PostGameUI=combined
players[1].w_PostGameUI=combined
players[0].CurrentFocusUI=combined
combined.detached=true
combined.parent=panel("CanvasPanel")
combined.parent.visibility=1
frame()
assert(count==2,"results still hidden inside a canvas")
combined.parent.visibility=4
networkPlayers=1
frame()
assert(count==2,"no automatic removal when a nonlocal controller is present")
networkPlayers=0
frame()
assert(count==1 and combined.visibility==nil)
frame()
assert(not button.focus)
button.disabled=false
frame()
assert(button.focus==players[0],"alternate results page")
local wrapper=panel("UI_Button_MainMenu_C")
wrapper.MenuButton=button
function wrapper:SetUserFocus() error("focus the inner UButton") end
local reward=panel("UI_UnlockedItemScreen_C")
reward.ContinueButton=wrapper
players[0].CurrentFocusUI=reward
combined.detached=false
button.focus=nil
wrapper.visibility=1
keys.U()
frame()
assert(not button.focus,"do not focus a hidden wrapper or the page behind it")
wrapper.visibility=4
frame()
assert(button.focus==players[0],"focus the native button inside the reward overlay")
combined.parent=nil
players[0].CurrentFocusUI=nil
combined.detached=true
frame()
keys.Y()
assert(count==2)
count=1
combined.detached=false
frame()
assert(not settings.bUseSplitscreen,"the game already removed the second player")
combined.detached=true
frame()
keys.Y()
assert(count==2)
keys.U()
io.open=realOpen
print("PASS  Results block Jump, restore solo, focus once when ready and allow the next mission")
