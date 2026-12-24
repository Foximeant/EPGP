local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local DLG = LibStub("LibDialog-1.0")

DLG:Register("EPLedger_DECAY", {
  buttons = {
    {
      text = _G.ACCEPT,
      on_click = function(self, data, reason)
        EPLedger:DecayEPGP()
      end,
    },
    {
      text = _G.CANCEL,
    },
  },
  on_show = function(self, data)
    self.text:SetFormattedText(L["Decay EP by %d%%?"], data)
  end,
  on_update = function(self, elapsed)
    if EPLedger:CanDecayEPGP() then
      self.buttons[1]:Enable()
    else
      self.buttons[1]:Disable()
    end
  end,
  hide_on_escape = true,
  show_while_dead = true,
})

DLG:Register("EPLedger_RESET", {
  text = L["Reset all main toons' EP to 0?"],
  buttons = {
    {
      text = _G.ACCEPT,
      on_click = function(self, data, reason)
        EPLedger:ResetEPGP()
      end,
    },
    {
      text = _G.CANCEL,
    },
  },
  on_update = function(self, elapsed)
    if EPLedger:CanResetEPGP() then
      self.buttons[1]:Enable()
    else
      self.buttons[1]:Disable()
    end
  end,
  hide_on_escape = true,
  show_while_dead = true,
})

DLG:Register("EPLedger_BOSS_DEAD", {
  buttons = {
    {
      text = _G.ACCEPT,
      on_click = function(self, data, reason)
        local ep = tonumber(self.editboxes[1]:GetText())
        EPLedger:IncMassEPBy(data, ep)
      end,
    },
    {
      text = _G.CANCEL,
    },
  },
  editboxes = {
    {
      auto_focus = true,
    },
  },
  on_show = function(self, data)
    self.text:SetFormattedText(L["%s is dead. Award EP?"], data)
    self.editboxes[1]:SetText("")
  end,
  on_hide = function(self, data)
    if ChatEdit_GetActiveWindow() then
      ChatEdit_FocusActiveWindow()
    end
  end,
  on_update = function(self, elapsed)
    local ep = tonumber(self.editboxes[1]:GetText())
    if EPLedger:CanIncEPBy(self.data, ep) then
      self.buttons[1]:Enable()
    else
      self.buttons[1]:Disable()
    end
  end,
  show_while_dead = true,
})

DLG:Register("EPLedger_BOSS_ATTEMPT", {
  buttons = {
    {
      text = _G.ACCEPT,
      on_click = function(self, data, reason)
        local ep = tonumber(self.editboxes[1]:GetText())
        EPLedger:IncMassEPBy(data .. " (attempt)", ep)
      end,
    },
    {
      text = _G.CANCEL,
    },
  },
  editboxes = {
    {
    --  on_escape_pressed = function(editbox, data)
    --  end,
    --  on_text_changed = function(editbox, data)
    --  end,
    --  on_enter_pressed = function(editbox, data)
    --  end,
      auto_focus = true,
    },
  },
  on_show = function(self, data)
    self.text:SetFormattedText(L["Wiped on %s. Award EP?"], data)
    self.editboxes[1]:SetText("")
  end,
  on_hide = function(self, data)
    if ChatEdit_GetActiveWindow() then
      ChatEdit_FocusActiveWindow()
    end
  end,
  on_update = function(self, elapsed)
    local ep = tonumber(self.editboxes[1]:GetText())
    if EPLedger:CanIncEPBy(self.data, ep) then
      self.buttons[1]:Enable()
    else
      self.buttons[1]:Disable()
    end
  end,
  show_while_dead = true,
})

DLG:Register("EPLedger_LOOTMASTER_ASK_TRACKING", {
  text = "You are the Loot Master, would you like to use EPLedger Lootmaster to distribute loot?\r\n\r\n(You will be asked again next time. Use the configuration panel to change this behaviour)",
  icon = [[Interface\DialogFrame\UI-Dialog-Icon-AlertNew]],
  buttons = {
    {
      text = _G.YES,
      on_click = function(self)
        EPLedger:GetModule("lootmaster"):EnableTracking()
        EPLedger:Print('You have enabled loot tracking for this raid')
      end,
    },
    {
      text = _G.NO,
      on_click = function(self)
        EPLedger:GetModule("lootmaster"):DisableTracking()
        EPLedger:Print('You have disabled loot tracking for this raid')
      end,
    },
  },
  hide_on_escape = true,
  show_while_dead = true,
})

DLG:Register("EPLedger_NEW_VERSION", {
  text = "|cFFFFFF00EPLedger " .. EPLedger.version .. "|r\n" ..
    L["EP-only version: GP and PR systems have been removed."],
  icon = [[Interface\DialogFrame\UI-Dialog-Icon-AlertNew]],
  buttons = {
    {
      text = _G.OKAY,
    },
  },
  hide_on_escape = true,
  show_while_dead = true,
})

DLG:Register("EPLedger_CONFIRM_UNDO", {
  text = "",
  buttons = {
    {
      text = _G.ACCEPT,
      on_click = function(self, data, reason)
        if data and data.record then
          EPLedger:GetModule("log"):UndoRecord(data.record)
        end
      end,
    },
    {
      text = _G.CANCEL,
    },
  },
  on_show = function(self, data)
    self.text:SetText(data and data.text or "")
  end,
  hide_on_escape = true,
  show_while_dead = true,
})
