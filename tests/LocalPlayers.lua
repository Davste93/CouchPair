-- Run from the repository root with Lua 5.4. No game installation required.
-- These are small interface doubles, not an end-to-end controller test.
local keys, loops = {}, {}
local world, engine, settings, system, game = {}, {}, {}, {}, {}
local players, pawns, count = {}, {}, 1
local now, standalone, networkPlayers = 4, false, 0
local function obj(t)
    t = t or {}
    function t:IsValid() return true end
    function t:GetAddress() return self end
    return t
end
local function name(text)
    return {ToString = function() return text end}
end
local function class(label)
    return {GetFName = function() return name(label) end}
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
    players[i] = obj()
    pawns[i] = obj({
        GetClass = function() return class("BP_Raccoon_C") end,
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

local function panel()
    return obj({
        opacity = 1,
        GetVisibility = function() return 4 end,
        IsInViewport = function() return true end,
        GetOwningPlayer = function() return players[0] end,
        GetRenderOpacity = function(self) return self.opacity end,
        SetRenderOpacity = function(self,x) self.opacity = x end
    })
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
    root.UI_ToDoListParent = list
    return root
end
local current = {row("Cans",0.25),row("Garden",0)}
local live, stale = hud(current), hud({row("Cans",0),row("Garden",0)})
function FindAllOf() return {stale,live} end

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
    for _,tick in ipairs(loops) do assert(not tick(), "unexpected handler stop") end
end
local function pad(buttons,x)
    return string.pack("<I2BBi2i2i2i2",buttons,0,0,x,0,0,0)
end
packet = string.pack("<I4I4",1,os.time()) .. pad(0,25000) .. pad(16384,-25000) .. string.pack("<I4",1)
assert(#packet == 36)
frame()
assert(pawns[0].x > 0 and pawns[1].x < 0 and pawns[1].interacted and not pawns[0].interacted)
assert(stale.UI_ToDoListParent.opacity == 0 and live.UI_ToDoListParent.opacity == 1)
assert(top.anchors.Minimum.Y < 0.5 and top.offsets.Top == 0 and bottom.offsets.Top == 300)
table.remove(current,2)
now = now + 0.35
frame()
assert(stale.UI_ToDoListParent.opacity == 0 and live.UI_ToDoListParent.opacity == 1)
assert(not pawns[0].routed and not pawns[1].routed, "stale controller state")
keys.U()
assert(count == 1 and not settings.bUseSplitscreen and settings.bOffsetPlayerGamepadIds)
assert(top.offsets.Top == 300 and stale.UI_ToDoListParent.opacity == 1)
io.open = realOpen
print("PASS  Standalone checks, input separation, input timeout, objective list, prompt and restore")
