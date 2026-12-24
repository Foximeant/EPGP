local Debug = LibStub("LibDebug-1.0")
local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local AE = LibStub("AceEvent-3.0")

-- Parse options. Options are inside GuildInfo and are inside a -EPLedger-
-- block (the legacy -EPGP- marker is accepted too). Possible options are:
--
-- @DECAY_P:<number>
-- @EXTRAS_P:<number>
-- @OUTSIDERS:[0 or 1]
local global_config_defs = {
  decay_p = {
    pattern = "@DECAY_P:(%d+)",
    parser = tonumber,
    validator = function(v) return v >= 0 and v <= 100 end,
    error = L["Decay Percent should be a number between 0 and 100"],
    default = 0,
    change_message = "DecayPercentChanged",
  },
  extras_p = {
    pattern = "@EXTRAS_P:(%d+)",
    parser = tonumber,
    validator = function(v) return v >= 0 and v <= 100 end,
    error = L["Extras Percent should be a number between 0 and 100"],
    default = 100,
    change_message = "ExtrasPercentChanged",
  },
  outsiders = {
    pattern = "@OUTSIDERS:(%d+)",
    parser = tonumber,
    validator = function(v) return v == 0 or v == 1  end,
    error = L["Outsiders should be 0 or 1"],
    default = 0,
    change_message = "OutsidersChanged",
  },
}

local function ParseGuildInfo(loc)
  if not EPLedger.db then
    Debug("EPLedger db not loaded")
    return
  end
  local info = GetGuildInfoText()
  if not info then
    Debug("GuildInfoText empty or nil, ignoring")
    return
  end
  Debug("Parsing GuildInfoText")

  local lines = {string.split("\n", info)}
  local in_block = false

  local new_config = {}

  for _,line in pairs(lines) do
    if line == "-EPLedger-" or line == "-EPGP-" then
      in_block = not in_block
    elseif in_block then
      for var, def in pairs(global_config_defs) do
        local v = line:match(def.pattern)
        if v then
          -- Debug("Matched [%s]", line)
          v = def.parser(v)
          if v == nil or not def.validator(v) then
            Debug(def.error)
          else
            new_config[var] = v
          end
        end
      end
    end
  end
  for var, def in pairs(global_config_defs) do
    local old_value = EPLedger.db.profile[var]
    EPLedger.db.profile[var] = new_config[var] or def.default
    if old_value ~= EPLedger.db.profile[var] then
      Debug("%s changed from %s to %s", var, old_value or 0, EPLedger.db.profile[var] or 0)
      EPLedger.callbacks:Fire(def.change_message, EPLedger.db.profile[var])
    end
  end
end

AE:RegisterEvent("GUILD_ROSTER_UPDATE", ParseGuildInfo)
