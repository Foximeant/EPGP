local mod = EPLedger:NewModule("ldb")

local L = LibStub:GetLibrary("AceLocale-3.0"):GetLocale("EPLedger")

function mod:StopRecurringAward()
  self.ldb.text = L["Idle"]
end

function mod:RecurringAwardUpdate(event_type, reason, amount, time_left)
  local fmt, val = SecondsToTimeAbbrev(time_left)
  self.ldb.text = string.format(L["Next award in "] .. fmt, val)
end

function mod:OnEnable()
  local LDB = LibStub("LibDataBroker-1.1")
  if not LDB then return end
  if self.ldb then return end

  self.ldb = LDB:NewDataObject(
    "epledger",
    {
      type = "data source",
      text = L["Idle"],
      label = "EPLedger",
      OnClick =
        function(self, button)
          if button == "LeftButton" then
            EPLedger:ToggleUI()
          else
            InterfaceOptionsFrame_OpenToCategory("EPLedger")
          end
        end,
      OnTooltipShow =
        function(tooltip)
          tooltip:AddLine("EPLedger")
          tooltip:AddLine(" ")
          tooltip:AddLine("Left-click to toggle the EPLedger standings", 0, 1, 0)
          tooltip:AddLine("Right-click to open the EPLedger config", 0, 1, 0)
          tooltip:AddLine(" ")
          local status = string.format(
            L["Decay=%s%% Extras=%s%%"],
            "|cFFFFFFFF"..EPLedger:GetDecayPercent().."|r",
            "|cFFFFFFFF"..EPLedger:GetExtrasPercent().."|r")
          local lines = {strsplit(" ", status)}
          for _, line in pairs(lines) do
            tooltip:AddLine(line)
          end
        end,
    })

  EPLedger.RegisterCallback(mod, "StopRecurringAward")
  EPLedger.RegisterCallback(mod, "RecurringAwardUpdate")
end
