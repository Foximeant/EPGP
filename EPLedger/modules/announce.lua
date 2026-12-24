local mod = EPLedger:NewModule("announce")
local AC = LibStub("AceComm-3.0")

local Debug = LibStub("LibDebug-1.0")
local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")

local SendChatMessage = _G.SendChatMessage
if ChatThrottleLib then
  SendChatMessage = function(...)
                      ChatThrottleLib:SendChatMessage("NORMAL", "EPLedger", ...)
                    end
end

function mod:AnnounceTo(medium, fmt, ...)
  if not medium then return end

  local channel = GetChannelName(self.db.profile.channel or 0)

  -- Override raid and party if we are not grouped
  if (medium == "RAID" or medium == "GUILD") and not UnitInRaid("player") then
    medium = "GUILD"
  end

  local msg = string.format(fmt, ...)
  local str = "EPLedger:"
  for _,s in pairs({strsplit(" ", msg)}) do
    if #str + #s >= 250 then
      SendChatMessage(str, medium, nil, channel)
      str = "EPLedger:"
    end
    str = str .. " " .. s
  end

  SendChatMessage(str, medium, nil, channel)
end

function mod:Announce(fmt, ...)
  local medium = self.db.profile.medium

  return mod:AnnounceTo(medium, fmt, ...)
end

function mod:EPAward(event_name, name, reason, amount, mass)
  if mass then return end
  mod:Announce(L["%+d EP (%s) to %s"], amount, reason, name)
end

local function MakeCommaSeparated(t)
  local first = true
  local awarded = ""

  for name in pairs(t) do
    if first then
      awarded = name
      first = false
    else
      awarded = awarded..", "..name
    end
  end

  return awarded
end

function mod:MassEPAward(event_name, names, reason, amount,
                         extras_names, extras_reason, extras_amount)
  local normal = MakeCommaSeparated(names)
  mod:Announce(L["%+d EP (%s) to %s"], amount, reason, normal)

  if extras_names then
    local extras = MakeCommaSeparated(extras_names)
    mod:Announce(L["%+d EP (%s) to %s"], extras_amount, extras_reason, extras)
  end
end

function mod:Decay(event_name, decay_p)
  mod:Announce(L["Decay of EP by %d%%"], decay_p)
end

function mod:StartRecurringAward(event_name, reason, amount, mins)
  local fmt, val = SecondsToTimeAbbrev(mins * 60)
  mod:Announce(L["Start recurring award (%s) %d EP/%s"], reason, amount, fmt:format(val))
end

function mod:ResumeRecurringAward(event_name, reason, amount, mins)
  local fmt, val = SecondsToTimeAbbrev(mins * 60)
  mod:Announce(L["Resume recurring award (%s) %d EP/%s"], reason, amount, fmt:format(val))
end

function mod:StopRecurringAward(event_name)
  mod:Announce(L["Stop recurring award"])
end

function mod:EPGPReset(event_name)
  mod:Announce(L["EP has been reset"])
end

function mod:LootEpics(event_name, loot)
  for _, itemLink in ipairs(loot) do
    local _, _, itemRarity, ilvl = GetItemInfo(itemLink)
    if itemRarity and itemRarity >= ITEM_QUALITY_EPIC then
      mod:AnnounceTo("RAID", "%s (ilvl %d)", itemLink, ilvl or 1)
      AC:SendCommMessage("EPLedgerCORPSELOOT", tostring(itemLink), "RAID", nil, "ALERT")
    end
  end
end

function mod:CoinLootGood(event_name, sender, rewardLink, numCoins)
  local _, _, diffculty = GetInstanceInfo()
  if not UnitInRaid("player") or diffculty == 7 then return end

  local _, _, _, ilvl, _, _, _, _, _ = GetItemInfo(rewardLink)
  mod:Announce(format(L["Bonus roll for %s (%s left): got %s (ilvl %d)"], sender, numCoins, rewardLink, ilvl or 1))
end

function mod:CoinLootBad(event_name, sender, numCoins)
  local _, _, diffculty = GetInstanceInfo()
  if not UnitInRaid("player") or diffculty == 7 then return end

  mod:Announce(format(L["Bonus roll for %s (%s left): got gold"], sender, numCoins))
end

mod.dbDefaults = {
  profile = {
    enabled = true,
    medium = "GUILD",
    events = {
      ['*'] = true,
    },
  }
}

function mod:OnInitialize()
  self.db = EPLedger.db:RegisterNamespace("announce", mod.dbDefaults)
end

mod.optionsName = L["Announce"]
mod.optionsDesc = L["Announcement of EPLedger actions"]
mod.optionsArgs = {
  help = {
    order = 1,
    type = "description",
    name = L["Announces EPLedger actions to the specified medium."],
  },
  medium = {
    order = 10,
    type = "select",
    name = L["Announce medium"],
    desc = L["Sets the announce medium EPLedger will use to announce EPLedger actions."],
    values = {
      ["GUILD"] = CHAT_MSG_GUILD,
      ["OFFICER"] = CHAT_MSG_OFFICER,
      ["RAID"] = CHAT_MSG_RAID,
      ["PARTY"] = CHAT_MSG_PARTY,
      ["CHANNEL"] = CUSTOM,
    },
  },
  channel = {
    order = 11,
    type = "input",
    name = L["Custom announce channel name"],
    desc = L["Sets the custom announce channel name used to announce EPLedger actions."],
    disabled = function(i) return mod.db.profile.medium ~= "CHANNEL" end,
  },
  events = {
    order = 12,
    type = "multiselect",
    name = L["Announce when:"],
    values = {
      EPAward = L["A member is awarded EP"],
      MassEPAward = L["Guild or Raid are awarded EP"],
      Decay = L["EPLedger decay"],
      StartRecurringAward = L["Recurring awards start"],
      StopRecurringAward = L["Recurring awards stop"],
      ResumeRecurringAward = L["Recurring awards resume"],
      EPGPReset = L["EPLedger reset"],
      LootEpics = L["Announce epic loot from corpses"],
      CoinLootGood = L["Announce when someone in your raid wins something good with bonus roll"],
      CoinLootBad = L["Announce when someone in your raid derps a bonus roll"],
    },
    width = "full",
    get = "GetEvent",
    set = "SetEvent",
  },
}

function mod:GetEvent(i, e)
  return self.db.profile.events[e]
end

function mod:SetEvent(i, e, v)
  if v then
    Debug("Enabling announce of: %s", e)
    EPLedger.RegisterCallback(self, e)
  else
    Debug("Disabling announce of: %s", e)
    EPLedger.UnregisterCallback(self, e)
  end
  self.db.profile.events[e] = v
end

function mod:OnEnable()
  for e, _ in pairs(mod.optionsArgs.events.values) do
    if self.db.profile.events[e] then
      Debug("Enabling announce of: %s (startup)", e)
      EPLedger.RegisterCallback(self, e)
    end
  end
end

function mod:OnDisable()
  EPLedger.UnregisterAllCallbacks(self)
end
