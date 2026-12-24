-- This is the core addon. It administers EP (Effort Points) only:
-- the GP (Gear Points) and PR (EP/GP priority) systems have been
-- removed. EP is stored in guild officer notes: a main's note is its
-- EP number, and an alt's note is the name of its main.
--
-- StandingsSort(order): Sorts the standings list using the specified
-- sort order. Valid values are: NAME, EP. If order is nil it returns
-- the current value.
--
-- StandingsShowEveryone(val): Sets listing everyone or not in the
-- standings when in raid. If val is nil it returns the current
-- value.
--
-- GetNumMembers(): Returns the number of members in the standings.
--
-- GetMember(i): Returns the ith member in the standings based on the
-- current sort.
--
-- GetMain(name): Returns the main character for this member.
--
-- GetNumAlts(name): Returns the number of alts for this member.
--
-- GetAlt(name, i): Returns the ith alt for this member.
--
-- SelectMember(name): Select the member for award. Returns true if
-- the member was added, false otherwise.
--
-- DeSelectMember(name): Deselect member for award. Returns true if
-- the member was added, false otherwise.
--
-- GetNumMembersInAwardList(): Returns the number of members in the
-- award list.
--
-- IsMemberInAwardList(name): Returns true if member is in the award
-- list. When in a raid, this returns true for members in the raid and
-- members selected. When not in raid this returns true for everyone
-- if noone is selected or true if at least one member is selected and
-- the member is selected as well.
--
-- IsMemberInExtrasList(name): Returns true if member is in the award
-- list as an extra. When in a raid, this returns true if the member
-- is not in raid but is selected. When not in raid, this returns
-- false.
--
-- IsAnyMemberInExtrasList(name): Returns true if there is any member
-- in the award list as an extra.
--
-- ResetEPGP(): Resets all EP to 0.
--
-- DecayEPGP(): Decays all EP by the configured decay percent
-- (GetDecayPercent()).
--
-- CanIncEPBy(reason, amount): Return true reason and amount are
-- reasonable values for IncEPBy and the caller can change EPLedger.
--
-- IncEPBy(name, reason, amount): Increases the EP of member <name> by
-- <amount>. Returns the member's main character name.
--
-- IncMassEPBy(reason, amount): Increases the EP of all members
-- in the award list. See description of IsMemberInAwardList.
--
-- RecurringEP(val): Sets recurring EP to true/false. If val is nil it
-- returns the current value.
--
-- RecurringEPPeriodMinutes(val): Sets the recurring EP period in
-- minutes. If val is nil it returns the current value.
--
-- GetDecayPercent(): Returns the decay percent configured in guild info.
--
-- CanDecayEPGP(): Returns true if the caller can decay EP.
-- GetExtrasPercent(): Returns the standby EP percent.
--
-- GetEPGP(name): Returns <ep, nil, main> for <name>. The second value
-- is kept for API compatibility (EPBA reads this tuple but does not use
-- GP). <main> is nil for a main toon, otherwise the name of the main.
-- If <name> is unknown it returns nil.
--
-- GetClass(name): Returns the class of member <name>. It returns nil
-- if the class is unknown.
--
-- ReportErrors(outputFunc): Calls function for each error during
-- initialization, one line at a time.
--
-- The library also fires the following messages, which you can
-- register for through RegisterCallback and unregister through
-- UnregisterCallback. You can also unregister all messages through
-- UnregisterAllCallbacks.
--
-- StandingsChanged: Fired when the standings have changed.
--
-- EPAward(name, reason, amount, mass): Fired when an EP award is
-- made.  mass is set to true if this is a mass award or decay.
--
-- MassEPAward(names, reason, amount,
--             extras_names, extras_reason, extras_amount): Fired
-- when a mass EP award is made.
--
-- StartRecurringAward(reason, amount, mins): Fired when recurring
-- awards are started.
--
-- StopRecurringAward(): Fired when recurring awards are stopped.
--
-- RecurringAwardUpdate(reason, amount, remainingSecs): Fired
-- periodically between awards with the remaining seconds to award in
-- seconds.
--
-- EPGPReset(): Fired when EP is reset.
--
-- Decay(percent): Fired when a decay happens.
--
-- DecayPercentChanged(v), ExtrasPercentChanged(v), OutsidersChanged():
-- Fired when the corresponding guild-info setting changes.
--

local Debug = LibStub("LibDebug-1.0")
Debug:EnableDebugging()
local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local GS = LibStub("LibGuildStorage-1.2")
local DLG = LibStub("LibDialog-1.0")

EPLedger = LibStub("AceAddon-3.0"):NewAddon(
  "EPLedger", "AceEvent-3.0", "AceConsole-3.0")
local EPLedger = EPLedger
EPLedger:SetDefaultModuleState(false)
local modulePrototype = {
  IsDisabled = function (self, i) return not self:IsEnabled() end,
  SetEnabled = function (self, i, v)
                 if v then
                   Debug("Enabling module: %s", self:GetName())
                   self:Enable()
                 else
                   Debug("Disabling module: %s", self:GetName())
                   self:Disable()
                 end
                 self.db.profile.enabled = v
               end,
  GetDBVar = function (self, i) return self.db.profile[i[#i]] end,
  SetDBVar = function (self, i, v) self.db.profile[i[#i]] = v end,
}
EPLedger:SetDefaultModulePrototype(modulePrototype)

local version = GetAddOnMetadata('EPLedger', 'Version')
if not version or #version == 0 then
  version = "(development)"
end
EPLedger.version = version

local CallbackHandler = LibStub("CallbackHandler-1.0")
if not EPLedger.callbacks then
  EPLedger.callbacks = CallbackHandler:New(EPLedger)
end
local callbacks = EPLedger.callbacks

local ep_data = {}
local main_data = {}
local alt_data = {}
local ignored = {}
local standings = {}
local selected = {}
selected._count = 0  -- This is safe since _ is not allowed in names

-- for compatibility with release of EPLedger Lootmaster; remove after new LM is pushed
function EPLedger:UnitInRaid(name)
  return UnitInRaid(name)
end

-- Officer notes store EP only. The old "EP,GP" format is still read so
-- existing guild notes keep working; the GP half is ignored and the note
-- is rewritten in the new format on the next EP change.
function EPLedger:DecodeNote(note)
  if note then
    if note == "" then
      return 0
    else
      local ep = string.match(note, "^(%d+)$") or
                 string.match(note, "^(%d+),%d+$")
      if ep then
        return tonumber(ep)
      end
    end
  end
end

local function EncodeNote(ep)
  return string.format("%d", math.max(ep, 0))
end

local function AddEPLedger(name, ep)
  local total_ep = ep_data[name]
  assert(total_ep ~= nil,
         string.format("%s is not a main!", tostring(name)))

  -- Compute the actual amount we can add/subtract.
  if (total_ep + ep) < 0 then
    ep = -total_ep
  end

  GS:SetNote(name, EncodeNote(total_ep + ep))
  return ep
end

-- A wrapper function to handle sort logic for selected
local function ComparatorWrapper(f)
  return function(a, b)
           local a_in_raid = not not UnitInRaid(a)
           local b_in_raid = not not UnitInRaid(b)
           if a_in_raid ~= b_in_raid then
             return not b_in_raid
           end

           local a_selected = selected[a]
           local b_selected = selected[b]

           if a_selected ~= b_selected then
             return not b_selected
           end

           return f(a, b)
         end
end

local comparators = {
  NAME = function(a, b)
           return a < b
         end,
  EP = function(a, b)
         local a_ep = EPLedger:GetEPGP(a)
         local b_ep = EPLedger:GetEPGP(b)

         return a_ep > b_ep
       end,
}
for k,f in pairs(comparators) do
  comparators[k] = ComparatorWrapper(f)
end

local function DestroyStandings()
  wipe(standings)
  callbacks:Fire("StandingsChanged")
end

local function OutsidersChanged()
  Debug("outsider changed")
  GS:SetOutsidersEnabled(EPLedger.db.profile.outsiders == 1)
end

local function RefreshStandings(order, showEveryone)
  -- Debug("Resorting standings")
  if UnitInRaid("player") then
    -- If we are in raid:
    ---  showEveryone = true: show all in raid (including alts) and
    ---  all leftover mains
    ---  showEveryone = false: show all in raid (including alts) and
    ---  all selected members
    for n in pairs(ep_data) do
      if showEveryone or UnitInRaid(n) or selected[n] then
        table.insert(standings, n)
      end
    end
    for n in pairs(main_data) do
      if UnitInRaid(n) or selected[n] then
        table.insert(standings, n)
      end
    end
  else
    -- If we are not in raid, show all mains
    for n in pairs(ep_data) do
      table.insert(standings, n)
    end
  end

  -- Sort. Old saved profiles may still have sort_order "GP" or "PR";
  -- those modes no longer exist, so fall back to EP.
  if not comparators[order] then
    order = "EP"
    EPLedger.db.profile.sort_order = order
  end
  table.sort(standings, comparators[order])
end

local function DeleteState(name)
  ignored[name] = nil
  -- If this is was an alt we need to fix the alts state
  local main = main_data[name]
  if main then
    if alt_data[main] then
      for i,alt in ipairs(alt_data[main]) do
        if alt == name then
          table.remove(alt_data[main], i)
          break
        end
      end
    end
    main_data[name] = nil
  end
  -- Delete any existing cached values
  ep_data[name] = nil
end

local function HandleDeletedGuildNote(callback, name)
  DeleteState(name)
  DestroyStandings()
end

local function ParseGuildNote(callback, name, note)
  -- Debug("Parsing Guild Note for %s [%s]", name, note)
  -- Delete current state about this toon.
  DeleteState(name)

  local ep = EPLedger:DecodeNote(note)
  if ep then
    ep_data[name] = ep
  else
    local main_ep = EPLedger:DecodeNote(GS:GetNote(note))
    if not main_ep then
      -- This member does not point to a valid main, ignore it.
      ignored[name] = note
    else
      -- Otherwise setup the alts state
      main_data[name] = note
      if not alt_data[note] then
        alt_data[note] = {}
      end
      table.insert(alt_data[note], name)
      ep_data[name] = nil
    end
  end
  DestroyStandings()
  GS:SetOutsidersEnabled(EPLedger.db.profile.outsiders == 1)
end

function EPLedger:IsRLorML()
  if UnitInRaid("player") then
    local loot_method, ml_party_id, ml_raid_id = GetLootMethod()
    if loot_method == "master" and ml_party_id == 0 then return true end
    if loot_method ~= "master" and IsInRaid() and UnitIsGroupLeader("player") then return true end
  end
  return false
end

function EPLedger:StandingsSort(order)
  if not order then
    return self.db.profile.sort_order
  end

  assert(comparators[order], "Unknown sort order")

  self.db.profile.sort_order = order
  DestroyStandings()
end

function EPLedger:StandingsShowEveryone(val)
  if val == nil then
    return self.db.profile.show_everyone
  end

  self.db.profile.show_everyone = not not val
  DestroyStandings()
end

function EPLedger:GetNumMembers()
  if #standings == 0 then
    RefreshStandings(self.db.profile.sort_order, self.db.profile.show_everyone)
  end

  return #standings
end

function EPLedger:GetMember(i)
  if #standings == 0 then
    RefreshStandings(self.db.profile.sort_order, self.db.profile.show_everyone)
  end

  return standings[i]
end

local CYRILLIC_UPPER = {
  "А", "Б", "В", "Г", "Д", "Е", "Ё", "Ж", "З", "И", "Й",
  "К", "Л", "М", "Н", "О", "П", "Р", "С", "Т", "У", "Ф",
  "Х", "Ц", "Ч", "Ш", "Щ", "Ъ", "Ы", "Ь", "Э", "Ю", "Я",
}
local CYRILLIC_LOWER = {
  "а", "б", "в", "г", "д", "е", "ё", "ж", "з", "и", "й",
  "к", "л", "м", "н", "о", "п", "р", "с", "т", "у", "ф",
  "х", "ц", "ч", "ш", "щ", "ъ", "ы", "ь", "э", "ю", "я",
}

-- Lua 5.1's string.lower only folds ASCII, so fold Cyrillic letters too.
local function FoldSearchText(text)
  -- Lowercase ASCII bytes manually: string.lower is locale-dependent and may
  -- corrupt UTF-8 Cyrillic bytes on some clients.
  local folded = (text or ""):gsub("[A-Z]", function(ch)
    return string.char(string.byte(ch) + 32)
  end)
  for i = 1, #CYRILLIC_UPPER do
    folded = folded:gsub(CYRILLIC_UPPER[i], CYRILLIC_LOWER[i])
  end
  folded = folded:gsub("ё", "е")
  return folded
end

function EPLedger:FoldSearchText(text)
  return FoldSearchText(text)
end

-- Returns the mains whose name or any alt name contains query, sorted by
-- the current standings order. Alt matches are shown under their main.
function EPLedger:SearchMembers(query)
  query = FoldSearchText(query or ""):match("^%s*(.-)%s*$") or ""
  if query == "" then return nil end

  local matches = {}
  for main in pairs(ep_data) do
    local matched = FoldSearchText(main):find(query, 1, true) ~= nil
    if not matched and alt_data[main] then
      for _, alt in ipairs(alt_data[main]) do
        if FoldSearchText(alt):find(query, 1, true) then
          matched = true
          break
        end
      end
    end
    if matched then
      matches[#matches + 1] = main
    end
  end

  local order = self.db.profile.sort_order
  if not comparators[order] then order = "EP" end
  table.sort(matches, comparators[order])
  return matches
end

function EPLedger:GetNumAlts(name)
  local alts = alt_data[name]
  if not alts then
    return 0
  else
    return #alts
  end
end

function EPLedger:GetAlt(name, i)
  return alt_data[name][i]
end

function EPLedger:SelectMember(name)
  if UnitInRaid("player") then
    -- Only allow selecting members that are not in raid when in raid.
    if UnitInRaid(name) then
      return false
    end
  end
  selected[name] = true
  selected._count = selected._count + 1
  DestroyStandings()
  return true
end

function EPLedger:DeSelectMember(name)
  if UnitInRaid("player") then
    -- Only allow deselecting members that are not in raid when in raid.
    if UnitInRaid(name) then
      return false
    end
  end
  if not selected[name] then
    return false
  end
  selected[name] = nil
  selected._count = selected._count - 1
  DestroyStandings()
  return true
end

function EPLedger:GetNumMembersInAwardList()
  if UnitInRaid("player") then
    return GetNumGroupMembers() + selected._count
  else
    if selected._count == 0 then
      return self:GetNumMembers()
    else
      return selected._count
    end
  end
end

function EPLedger:IsMemberInAwardList(name)
  if UnitInRaid("player") then
    -- If we are in raid the member is in the award list if it is in
    -- the raid or the selected list.
    return UnitInRaid(name) or selected[name]
  else
    -- If we are not in raid and there is noone selected everyone will
    -- get an award.
    if selected._count == 0 then
      return true
    end
    return selected[name]
  end
end

function EPLedger:IsMemberInExtrasList(name)
  return UnitInRaid("player") and selected[name]
end

function EPLedger:IsAnyMemberInExtrasList()
  return selected._count ~= 0
end

function EPLedger:CanModifyEP()
  if self.demoMode then return true end
  return CanEditOfficerNote() and GS:IsCurrentState()
end

function EPLedger:CanResetEPGP()
  return self:CanModifyEP()
end

function EPLedger:ResetEPGP()
  assert(EPLedger:CanResetEPGP())

  local zero_note = EncodeNote(0)
  for name,_ in pairs(ep_data) do
    GS:SetNote(name, zero_note)
    local ep, _, main = self:GetEPGP(name)
    assert(main == nil, "Corrupt alt data!")
    if ep > 0 then
      callbacks:Fire("EPAward", name, "Reset", -ep, true)
    end
  end
  callbacks:Fire("EPGPReset")
end

function EPLedger:CanDecayEPGP()
  if not self:CanModifyEP() or self.db.profile.decay_p == 0 then
    return false
  end
  return true
end

function EPLedger:DecayEPGP()
  assert(EPLedger:CanDecayEPGP())

  local decay = self.db.profile.decay_p  * 0.01
  local reason = string.format("Decay %d%%", self.db.profile.decay_p)
  for name,_ in pairs(ep_data) do
    local ep, _, main = self:GetEPGP(name)
    assert(main == nil, "Corrupt alt data!")
    local decay_ep = math.ceil(ep * decay)
    decay_ep = AddEPLedger(name, -decay_ep)
    if decay_ep ~= 0 then
      callbacks:Fire("EPAward", name, reason, decay_ep, true)
    end
  end
  callbacks:Fire("Decay", self.db.profile.decay_p)
end

function EPLedger:GetEPGP(name)
  local main = main_data[name]
  if main then
    name = main
  end
  if ep_data[name] then
    return ep_data[name], nil, main
  end
end

function EPLedger:GetClass(name)
  return GS:GetClass(name)
end

function EPLedger:CanIncEPBy(reason, amount)
  if not self:CanModifyEP() then
    return false
  end
  if type(reason) ~= "string" or type(amount) ~= "number" or #reason == 0 then
    return false
  end
  if amount ~= math.floor(amount + 0.5) then
    return false
  end
  if amount < -99999 or amount > 99999 or amount == 0 then
    return false
  end
  return true
end

function EPLedger:IncEPBy(name, reason, amount, mass, undo)
  -- When we do mass EP or decay we know what we are doing even though
  -- CanIncEPBy returns false
  assert(EPLedger:CanIncEPBy(reason, amount) or mass or undo)
  assert(type(name) == "string")

  local ep, _, main = self:GetEPGP(name)
  if not ep then
    self:Print(L["Ignoring EP change for unknown member %s"]:format(name))
    return
  end
  amount = AddEPLedger(main or name, amount)
  if amount then
    callbacks:Fire("EPAward", name, reason, amount, mass, undo)
  end
  self.db.profile.last_awards[reason] = amount
  return main or name
end

function EPLedger:GetDecayPercent()
  return self.db.profile.decay_p
end

function EPLedger:GetExtrasPercent()
  return self.db.profile.extras_p
end

function EPLedger:GetMain(name)
  return main_data[name] or name
end

function EPLedger:IncMassEPBy(reason, amount)
  local awarded = {}
  local extras_awarded = {}
  local extras_amount = math.floor(self.db.profile.extras_p * 0.01 * amount)
  local extras_reason = reason .. " - " .. L["Standby"]

  for i=1,EPLedger:GetNumMembers() do
    local name = EPLedger:GetMember(i)
    if EPLedger:IsMemberInAwardList(name) then
      -- EPLedger:GetMain() will return the input name if it doesn't find a main,
      -- so we can't use it to validate that this actually is a character who
      -- can recieve EP.
      --
      -- EPLedger:GetEPGP() returns nil for ep if it can't find a valid
      -- member based on the name however.
      local ep, _, main = EPLedger:GetEPGP(name)
      local main = main or name
      if ep and not awarded[main] and not extras_awarded[main] then
        if EPLedger:IsMemberInExtrasList(name) then
          EPLedger:IncEPBy(name, extras_reason, extras_amount, true)
          extras_awarded[name] = true
        else
          EPLedger:IncEPBy(name, reason, amount, true)
          awarded[name] = true
        end
      end
    end
  end
  if next(awarded) then
    if next(extras_awarded) then
      callbacks:Fire("MassEPAward", awarded, reason, amount,
                     extras_awarded, extras_reason, extras_amount)
    else
      callbacks:Fire("MassEPAward", awarded, reason, amount)
    end
  end
end

function EPLedger:ReportErrors(outputFunc)
  for name, note in pairs(ignored) do
    outputFunc(L["Invalid officer note [%s] for %s (ignored)"]:format(
                 note, name))
  end
end

function EPLedger:OnInitialize()
  -- Setup the DB. The DB will NOT be ready until after OnEnable is
  -- called on EPLedger. We do not call OnEnable on modules until after
  -- the DB is ready to use.
  self.db = LibStub("AceDB-3.0"):New("EPLedger_DB")

  local defaults = {
    profile = {
      last_awards = {},
      ep_reasons = {},
      show_everyone = false,
      sort_order = "EP",
      recurring_ep_period_mins = 15,
      decay_p = 0,
      extras_p = 100,
      bonus_loot_log = {},
    }
  }

  self.db:RegisterDefaults(defaults)

  -- After the database objects are created, we setup the
  -- options. Each module can inject its own options by defining:
  --
  -- * module.optionsName: The name of the options group for this module
  -- * module.optionsDesc: The description for this options group [short]
  -- * module.optionsArgs: The definition of this option group
  --
  -- In addition to the above EPLedger will add an Enable checkbox for
  -- this module. It is also guaranteed that the name of the node this
  -- group will be in, is the same as the name of the module. This
  -- means you can get the name of the module from the info table
  -- passed to the callback functions by doing info[#info-1].
  --
  self:SetupOptions()

  -- New version note.
  if self.db.global.last_version ~= EPLedger.version then
    self.db.global.last_version = EPLedger.version
    DLG:Spawn("EPLedger_NEW_VERSION")
  end
end

function EPLedger:GROUP_ROSTER_UPDATE()
  if UnitInRaid("player") then
    -- If we are in a raid, make sure no member of the raid is
    -- selected
    for name,_ in pairs(selected) do
      if UnitInRaid(name) then
        selected[name] = nil
        selected._count = selected._count - 1
      end
    end
  else
    -- If we are not in a raid, this means we just left so remove
    -- everyone from the selected list.
    wipe(selected)
    selected._count = 0
    -- We also need to stop any recurring EP since they should stop
    -- once a raid stops.
    if self:RunningRecurringEP() then
      self:StopRecurringEP()
    end
  end
  DestroyStandings()
end

local initialized = false
function EPLedger:GUILD_ROSTER_UPDATE()
  if not IsInGuild() then
    Debug("Not in guild, disabling modules")
    for name, module in EPLedger:IterateModules() do
      module:Disable()
    end
  else
    local guild = GetGuildInfo("player") or ""
    if #guild == 0 then
      GuildRoster()
    else
      if self.db:GetCurrentProfile() ~= guild then
        Debug("Setting DB profile to: %s", guild)
        self.db:SetProfile(guild)
      end
      if not initialized then
        initialized = true
        -- Enable all modules that are supposed to be enabled
        for name, module in EPLedger:IterateModules() do
          if not module.db or module.db.profile.enabled or not module.dbDefaults then
            Debug("Enabling module (startup): %s", name)
            module:Enable()
          end
        end
        -- Check if we have a recurring award we can resume
        if EPLedger:CanResumeRecurringEP() then
          EPLedger:ResumeRecurringEP()
        else
          EPLedger:CancelRecurringEP()
        end
      end
    end
  end
end

function EPLedger:LogBonusLootRoll(player, coinsLeft, reward)
  local weekday, month, day, year = CalendarGetDate()
  local hour, minute = GetGameTime()
  local timestamp = string.format("%04d-%02d-%02d %02d:%02d:00", year, month, day, hour, minute)
  local entry = {
    timestamp = timestamp,
    player = player,
    coinsLeft = coinsLeft,
    reward = reward
  }

  table.insert(self.db.profile.bonus_loot_log, entry)
end

function EPLedger:PrintCoinLog(num, show_gold)
  DEFAULT_CHAT_FRAME:AddMessage("Recent coin rewards:")
  local to_show = {}
  for i = #self.db.profile.bonus_loot_log, 1, -1 do
    local e = self.db.profile.bonus_loot_log[i]
    if show_gold or e.reward then
      table.insert(to_show, 1, e)
      if #to_show == num then
	break
      end
    end
  end
  for _, e in pairs(to_show) do
    DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s: %s got %s", e.timestamp, e.player, e.reward or "gold"))
  end
end

local UpdateFrame = nil
function EPLedger:OnEnable()
  GS.RegisterCallback(self, "GuildNoteChanged", ParseGuildNote)
  GS.RegisterCallback(self, "GuildNoteDeleted", HandleDeletedGuildNote)

  EPLedger.RegisterCallback(self, "OutsidersChanged", OutsidersChanged)

  UpdateFrame = UpdateFrame or CreateFrame("Frame")
  UpdateFrame:SetScript("OnUpdate", nil)

  local function UpdateFrameOnUpdate(self, elapsed)
    self:SetScript("OnUpdate", nil)
    if self.GroupRosterUpdated then EPLedger:GROUP_ROSTER_UPDATE() end
    self.GroupRosterUpdated = nil
    if self.GuildRosterUpdated then EPLedger:GUILD_ROSTER_UPDATE() end
    self.GuildRosterUpdated = nil
  end

  self:RegisterEvent("GROUP_ROSTER_UPDATE",
    function()
      UpdateFrame.GroupRosterUpdated = true
      UpdateFrame:SetScript("OnUpdate", UpdateFrameOnUpdate)
    end)
  self:RegisterEvent("GUILD_ROSTER_UPDATE",
    function()
      UpdateFrame.GuildRosterUpdated = true
      UpdateFrame:SetScript("OnUpdate", UpdateFrameOnUpdate)
    end)

  GuildRoster()
end
