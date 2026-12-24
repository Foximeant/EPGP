local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local Debug = LibStub("LibDebug-1.0")
local DLG = LibStub("LibDialog-1.0")
local LLN = LibStub("LibLootNotify-1.0")

local function ParseCustomReasons(text)
  local reasons, seen = {}, {}
  for line in tostring(text or ""):gmatch("[^\r\n]+") do
    local reason = line:gsub("^%s+", ""):gsub("%s+$", "")
    if #reason > 0 and not seen[reason] then
      seen[reason] = true
      reasons[#reasons + 1] = reason
    end
  end
  return reasons
end

function EPLedger:SetupOptions()
  local options = {
    name = "EPLedger",
    type = "group",
    childGroups = "tab",
    handler = self,
    args = {
      help = {
        order = 1,
        type = "description",
        name = L["Effort Points (EP) tracking. GP and PR have been removed."],
      },
      hint = {
        order = 2,
        type = "description",
        name = L["Hint: You can open these options by typing /epledger config"],
      },
      ep_reasons = {
        order = 3,
        type = "input",
        multiline = 8,
        width = "full",
        name = L["Custom EP reasons"],
        desc = L["One reason per line. They appear in the EP reason dropdown for awards and deductions; stored locally for this character."],
        get = function() return table.concat(EPLedger.db.profile.ep_reasons or {}, "\n") end,
        set = function(_, value) EPLedger.db.profile.ep_reasons = ParseCustomReasons(value) end,
      },
      list_errors = {
        order = 1000,
        type = "execute",
        name = L["List errors"],
        desc = L["Lists errors during officer note parsing to the default chat frame. Examples are members with an invalid officer note."],
        func = function()
                 outputFunc = function(s) DEFAULT_CHAT_FRAME:AddMessage(s) end
                 EPLedger:ReportErrors(outputFunc)
               end,
      },
      reset = {
        order = 1001,
        type = "execute",
        name = L["Reset EP"],
        desc = L["Resets EP of all members of the guild. This will set all main toons' EP to 0. Use with care!"],
        func = function() DLG:Spawn("EPLedger_RESET") end,
      },
    },
  }

  local registry = LibStub("AceConfigRegistry-3.0")
  registry:RegisterOptionsTable("EPLedger Options", options)

  local dialog = LibStub("AceConfigDialog-3.0")
  dialog:AddToBlizOptions("EPLedger Options", "EPLedger")

  -- Setup options for each module that defines them.
  for name, m in self:IterateModules() do
    if m.optionsArgs then
      -- Set all options under this module as disabled when the module
      -- is disabled.
      for n, o in pairs(m.optionsArgs) do
        if o.disabled then
          local old_disabled = o.disabled
          o.disabled = function(i)
                         return old_disabled(i) or m:IsDisabled()
                       end
        else
          o.disabled = "IsDisabled"
        end
      end
      -- Add the enable/disable option.
      m.optionsArgs.enabled = {
        order = 0,
        type = "toggle",
        width = "full",
        name = ENABLE,
        get = "IsEnabled",
        set = "SetEnabled",
      }
    end
    if m.optionsName then
      registry:RegisterOptionsTable("EPLedger " .. name, {
                                      handler = m,
                                      order = 100,
                                      type = "group",
                                      name = m.optionsName,
                                      desc = m.optionsDesc,
                                      args = m.optionsArgs,
                                      get = "GetDBVar",
                                      set = "SetDBVar",
                                    })
      dialog:AddToBlizOptions("EPLedger " .. name, m.optionsName, "EPLedger")
    end
  end

  EPLedger:RegisterChatCommand("epledger", "ProcessCommand")
  EPLedger:RegisterChatCommand("epl", "ProcessCommand")
end

function EPLedger:ProcessCommand(str)
  str = str:gsub("%%t", UnitName("target") or "notarget")
  local command, nextpos = self:GetArgs(str, 1)
  if command == "config" then
    InterfaceOptionsFrame_OpenToCategory("EPLedger")
  elseif command == "debug" then
    Debug:Toggle()
  elseif command == "massep" then
    local reason, amount = self:GetArgs(str, 2, nextpos)
    amount = tonumber(amount)
    if self:CanIncEPBy(reason, amount) then
      self:IncMassEPBy(reason, amount)
    end
  elseif command == "ep" then
    local member, reason, amount = self:GetArgs(str, 3, nextpos)
    amount = tonumber(amount)
    if self:CanIncEPBy(reason, amount) then
      self:IncEPBy(member, reason, amount)
    end
  elseif command == "decay" then
    if EPLedger:CanDecayEPGP() then
      DLG:Spawn("EPLedger_DECAY", EPLedger:GetDecayPercent())
    end
  elseif command == "coins" or command == "coin" then
    local num, show_gold = self:GetArgs(str, 2, nextpos)
    if num then
      num = tonumber(num)
    else
      num = 10
    end

    EPLedger:PrintCoinLog(num, show_gold)
  elseif command == "fakecoin" then
    local item = self:GetArgs(str, 1, nextpos)
    EPLedger:FakeCoinEvent(item)
  elseif command == "demo" then
    local demo = self:GetModule("demo")
    if demo then demo:Start() end
  elseif command == "help" then
    local help = {
      self.version,
      "   config - "..L["Open the configuration options"],
      "   debug - "..L["Open the debug window"],
      "   massep <reason> <amount> - "..L["Mass EP Award"],
      "   ep <name> <reason> <amount> - "..L["Award EP"],
      "   decay - "..L["Decay of EP by %d%%"]:format(EPLedger:GetDecayPercent()),
      "   demo - "..L["Demo mode"],
    }
    EPLedger:Print(table.concat(help, "\n"))
  else
    EPLedger:ToggleUI()
  end
end

function EPLedger:FakeCoinEvent(item)
  LLN.BonusMessageReceiver(nil, string.format("BONUS_LOOT_RESULT^%s^%s^%s", "item", item, 32),
			   nil, UnitName("player"))
end

function EPLedger:ToggleUI()
  if EPLedgerFrame and IsInGuild() then
    if EPLedgerFrame:IsShown() then
      HideUIPanel(EPLedgerFrame)
    else
      ShowUIPanel(EPLedgerFrame)
    end
  end
end
