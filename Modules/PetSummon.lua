local _, ns = ...
local PetSummon = ns.PetSummon or {}
ns.PetSummon = PetSummon
local type, pcall = type, pcall

local DELAY = 2
local LOGIN_DELAY = 5
local THROTTLE = 3
local CAUSE_WINDOW = 4

local ev = CreateFrame("Frame")
local pending = false
local lastAttempt = 0
local hooked = false
local registered = false
local castWait = false
local userDismissed = false
local current
local lastCause = 0

local function Now()
    return (type(GetTime) == "function" and GetTime()) or 0
end

local function J()
    local j = _G.C_PetJournal
    return type(j) == "table" and j or nil
end

function PetSummon.IsSupported()
    local j = J()
    return j ~= nil
        and type(j.GetSummonedPetGUID) == "function"
        and type(j.SummonRandomPet) == "function"
end

local function IsEnabled()
    return ns.db ~= nil and ns.db.autoSummonPet == true and PetSummon.IsSupported()
end

local function SummonedGUID()
    local ok, guid = pcall(J().GetSummonedPetGUID)
    if not ok or guid == nil or ns.IsSecret(guid) then return nil end
    return guid
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok or ns.IsSecret(a) then return nil end
    return a, b
end

local function IsBlocked()
    if Call(UnitIsDeadOrGhost, "player") then return true end
    if Call(UnitOnTaxi, "player") then return true end
    if Call(UnitInVehicle, "player") then return true end
    if Call(IsMounted) then return true end
    if Call(IsStealthed) then return true end
    if Call(UnitIsFeignDeath, "player") then return true end
    if Call(IsInInstance) then return true end
    return false
end

local function IsCasting()
    return Call(UnitCastingInfo, "player") ~= nil or Call(UnitChannelInfo, "player") ~= nil
end

local function WaitForCastEnd()
    if castWait then return end
    castWait = true
    if ev.RegisterUnitEvent then
        pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_STOP", "player")
        pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_CHANNEL_STOP", "player")
    else
        pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_STOP")
        pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_CHANNEL_STOP")
    end
end

local function StopCastWait()
    if not castWait then return end
    castWait = false
    pcall(ev.UnregisterEvent, ev, "UNIT_SPELLCAST_STOP")
    pcall(ev.UnregisterEvent, ev, "UNIT_SPELLCAST_CHANNEL_STOP")
end

local Queue

local function Attempt()
    pending = false
    if not IsEnabled() or userDismissed then return end
    if SummonedGUID() then return end
    if InCombatLockdown() then return end
    if IsBlocked() then return end
    if IsCasting() then
        WaitForCastEnd()
        return
    end
    local wait = THROTTLE - (Now() - lastAttempt)
    if wait > 0 then
        Queue(wait)
        return
    end
    lastAttempt = Now()
    local j = J()

    local favourites = Call(j.HasFavoritePets) and true or false
    pcall(j.SummonRandomPet, not favourites)
end

Queue = function(delay)
    if pending or not IsEnabled() or userDismissed then return end
    pending = true
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(delay or DELAY, Attempt)
    else
        Attempt()
    end
end

local function CheckVanish()
    if not IsEnabled() or userDismissed or SummonedGUID() then return end
    if Now() - lastCause < CAUSE_WINDOW or InCombatLockdown() or IsBlocked() then
        Queue()
        return
    end
    userDismissed = true
end

local function OnCompanionUpdate()
    local guid = SummonedGUID()
    local before = current
    current = guid
    if guid then
        userDismissed = false
        return
    end
    if before and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1, CheckVanish)
    end
end

local function OnDismiss()
    if IsEnabled() then userDismissed = true end
end

local function OnSummonByGUID(guid)
    if IsEnabled() and guid and guid == current then userDismissed = true end
end

local CAUSE_EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_MOUNT_DISPLAY_CHANGED",
    "UPDATE_STEALTH", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UNIT_ENTERED_VEHICLE",
    "UNIT_EXITED_VEHICLE", "PLAYER_REGEN_ENABLED", "COMPANION_UPDATE",
}

local function SetRegistered(on)
    if registered == on then return end
    registered = on
    for i = 1, #CAUSE_EVENTS do
        if on then
            pcall(ev.RegisterEvent, ev, CAUSE_EVENTS[i])
        else
            pcall(ev.UnregisterEvent, ev, CAUSE_EVENTS[i])
        end
    end
    if not on then StopCastWait() end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        ev:UnregisterEvent("PLAYER_LOGIN")
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0, function() PetSummon.Apply() end)
        else
            PetSummon.Apply()
        end
        return
    end
    if not IsEnabled() then return end
    if event == "COMPANION_UPDATE" then
        if arg1 == "MOUNT" then return end
        OnCompanionUpdate()
        return
    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if arg1 and arg1 ~= "player" then return end
        StopCastWait()
        Queue(1)
        return
    elseif (event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE") and arg1 ~= "player" then
        return
    end
    lastCause = Now()
    if event == "PLAYER_ENTERING_WORLD" then
        Queue(LOGIN_DELAY)
    else
        Queue()
    end
end)
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")

function PetSummon.Apply(fresh)
    if not PetSummon.IsSupported() then return end
    local on = IsEnabled()
    SetRegistered(on)
    if not on then return end
    if not hooked then
        hooked = true
        local j = J()
        if type(j.DismissSummonedPet) == "function" then
            pcall(hooksecurefunc, j, "DismissSummonedPet", OnDismiss)
        end
        if type(j.SummonPetByGUID) == "function" then
            pcall(hooksecurefunc, j, "SummonPetByGUID", OnSummonByGUID)
        end
    end
    current = SummonedGUID()
    if fresh then userDismissed = false end
    Queue(fresh and DELAY or LOGIN_DELAY)
end
