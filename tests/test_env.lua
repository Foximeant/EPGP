-- Minimal WoW/Ace3 stubs for offline EPLedger tests (Lua 5.1 compatible).
-- Run test scripts from the repository root: lua5.1 tests/test_core.lua

if not unpack then unpack = table.unpack end

local env = { sent = {}, notes = {}, pending = {}, inGuild = false }
_G.ENV = env

function wipe(t) for k in pairs(t) do t[k] = nil end end
tinsert = table.insert

DEFAULT_CHAT_FRAME = { AddMessage = function(...) end }
RAID_CLASS_COLORS = {
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
  MAGE = { r = 0.25, g = 0.78, b = 0.92 },
  PRIEST = { r = 1, g = 1, b = 1 },
  PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
  ROGUE = { r = 1, g = 0.96, b = 0.41 },
  DRUID = { r = 1, g = 0.49, b = 0.04 },
  HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
}

local FIXED = os.time({ year = 2026, month = 12, day = 24, hour = 20, min = 0, sec = 0 })
function time(t)
  if t then return os.time(t) end
  return FIXED
end
function date(fmt, ts)
  if ts == nil then ts = FIXED end
  return os.date(fmt, ts)
end
function CalendarGetDate() return 4, 12, 24, 2026 end
function GetGameTime() return 20, 0 end
function GetTime() return 1000 end
function GetAddOnMetadata(name, field) if field == "Version" then return "8.1.0" end return "EPLedger" end
function GetBuildInfo() return "5.4.8", "50400", "", 50400 end
function UnitName(unit)
  if unit == "player" then return "Tester" end
  if unit == "target" then return "Анна" end
end
function UnitClass(unit) return "Маг", "MAGE" end
function UnitInRaid() return nil end
function UnitExists() return nil end
function GetNumGroupMembers() return 0 end
function IsInRaid() return false end
function IsInGuild() return env.inGuild end
function CanEditOfficerNote() return true end
function GuildRoster() end
function GetGuildInfoText() return nil end
function GetGuildInfo() return "TestGuild" end
function GetLootMethod() return "freeforall" end
function GetRealmName() return "TestRealm" end
function CreateFrame(kind, name, parent, template)
  return { SetScript = function() end, RegisterEvent = function() end }
end
function ShowUIPanel(frame) env.shownPanel = frame end
function HideUIPanel() end
function StaticPopup_Show() end

local libs = {}
LibStub = setmetatable({
  GetLibrary = function(_, name)
    local lib = libs[name]
    if not lib then error("missing LibStub library: " .. tostring(name)) end
    return lib
  end,
}, {
  __call = function(_, name)
    local lib = libs[name]
    if not lib then error("missing LibStub library: " .. tostring(name)) end
    return lib
  end,
})

local L = setmetatable({}, { __index = function(_, key) return key end })
libs["AceLocale-3.0"] = { GetLocale = function() return L end }
libs["LibDebug-1.0"] = setmetatable({}, {
  __call = function() end,
  __index = function() return function() end end,
})

local function NewRegistry(target)
  local events = {}
  target.RegisterCallback = function(self, eventname, method, ...)
    local bound = ...
    local hasBound = select("#", ...) >= 1
    local wrapper = hasBound and function(...) return method(bound, ...) end or method
    events[eventname] = events[eventname] or {}
    table.insert(events[eventname], wrapper)
  end
  target.UnregisterCallback = function() end
  target.UnregisterAllCallbacks = function() events = {} end
  return {
    Fire = function(_, eventname, ...)
      local list = events[eventname]
      if not list then return end
      for _, fn in ipairs(list) do fn(eventname, ...) end
    end,
  }
end
libs["CallbackHandler-1.0"] = { New = function(_, target) return NewRegistry(target) end }

local addon = {}
function addon:SetDefaultModuleState() end
function addon:SetDefaultModulePrototype() end
function addon:Print() end
function addon:RegisterEvent() end
local modules = {}
function addon:NewModule(name)
  local m = { _enabled = false }
  function m:RegisterEvent() end
  function m:RegisterComm() end
  function m:SendCommMessage(prefix, message)
    table.insert(env.sent, { prefix = prefix, message = message })
  end
  function m:IsEnabled() return self._enabled == true end
  function m:Enable()
    if not self._enabled then
      self._enabled = true
      if self.OnEnable then self:OnEnable() end
    end
  end
  modules[name] = m
  return m
end
function addon:GetModule(name) return modules[name] end
function addon:IterateModules()
  local names = {}
  for n in pairs(modules) do names[#names + 1] = n end
  local i = 0
  return function()
    i = i + 1
    return names[i], modules[names[i]]
  end
end
libs["AceAddon-3.0"] = { NewAddon = function() return addon end }
libs["LibDialog-1.0"] = { Spawn = function() end, Register = function() end }

local notes, pending = env.notes, env.pending
local gsCallbacks = {}
local classMap = { Tester = "MAGE", Other = "MAGE", Alice = "MAGE", ["Анна"] = "MAGE" }
local GS = {}
function GS.RegisterCallback(target, eventname, fn) gsCallbacks[eventname] = fn end
function GS:SetNote(name, note)
  notes[name] = note
  pending[name] = true
end
function GS:GetNote(name) return notes[name] end
function GS:GetGuildInfo() return "" end
function GS:IsCurrentState() return true end
function GS:SetOutsidersEnabled() end
function GS:GetClass(name) return classMap[name] or "WARRIOR" end
function GS:GetRank() return "Member" end
function GS:Snapshot() end
function GS:GetGuildInfoText() return "" end
GS.callbacks = {
  Fire = function(_, eventname, ...)
    local fn = gsCallbacks[eventname]
    if fn then return fn(eventname, ...) end
  end,
}
libs["LibGuildStorage-1.2"] = GS
env.GS = GS
function env.SimSync()
  local names = {}
  for name in pairs(pending) do names[#names + 1] = name end
  for _, name in ipairs(names) do
    pending[name] = nil
    GS.callbacks:Fire("GuildNoteChanged", name, notes[name])
  end
end
function env.SetPending(name) pending[name] = true end
function env.Sent() return env.sent end
function env.ClearSent() wipe(env.sent) end
_G.SimSync = env.SimSync
_G.SentMessages = env.Sent
_G.Notes = function() return notes end
_G.SetPending = env.SetPending

local deformatLib = {}
local function parseDeformat(msg, fmt)
  if fmt == "LOG:%d\31%s\31%s\31%s\31%d" then
    local ts, kind, name, reason, amount = msg:match("^LOG:(%-?%d+)\31([^\31]+)\31([^\31]+)\31([^\31]+)\31(%-?%d+)$")
    if ts then return tonumber(ts), kind, name, reason, tonumber(amount) end
  elseif fmt == "LOG2:%d\31%s\31%s\31%s\31%d\31%s\31%s\31%s\31%s\31%s" then
    local ts, kind, name, reason, amount, actor, id, main, op, ref =
      msg:match("^LOG2:(%-?%d+)\31([^\31]+)\31([^\31]+)\31([^\31]+)\31(%-?%d+)\31([^\31]+)\31([^\31]+)\31([^\31]+)\31([^\31]+)\31([^\31]+)$")
    if ts then return tonumber(ts), kind, name, reason, tonumber(amount), actor, id, main, op, ref end
  end
end
libs["LibDeformat-3.0"] = setmetatable(deformatLib, {
  __call = function(_, ...) return parseDeformat(...) end,
})

local AceDB = {}
function AceDB.New(_, name)
  local db = { name = name, profile = {}, global = {}, namespaces = {} }
  function db:RegisterDefaults(defaults)
    for k, v in pairs(defaults.profile or {}) do if self.profile[k] == nil then self.profile[k] = v end end
    for k, v in pairs(defaults.global or {}) do if self.global[k] == nil then self.global[k] = v end end
  end
  function db:RegisterNamespace(namespace, defaults)
    local ns = self.namespaces[namespace]
    if not ns then ns = { profile = {} }; self.namespaces[namespace] = ns end
    for k, v in pairs(defaults.profile or {}) do if ns.profile[k] == nil then ns.profile[k] = v end end
    return ns
  end
  function db:RegisterCallback() end
  function db:GetCurrentProfile() return "TestGuild" end
  function db:SetProfile() end
  return db
end
libs["AceDB-3.0"] = AceDB

-- Current emulation clock is fixed for reproducible periods and timestamps.
env.now = FIXED
return env
