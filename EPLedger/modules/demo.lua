local mod = EPLedger:NewModule("demo")
local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local GS = LibStub("LibGuildStorage-1.2")

-- Demo data exists only in memory for testing the interface outside a guild.
-- It never writes to officer notes or SavedVariables. /reload exits demo mode.
local ROSTER = {
  { main = "Иван",    class = "WARRIOR", rank = "Рейдер",  ep = 1250, alts = { "Ваня", "Иванушка" } },
  { main = "Анна",    class = "MAGE",    rank = "Офицер",  ep = 980,  alts = { "Анюта" } },
  { main = "Пётр",    class = "PRIEST",  rank = "Рейдер",  ep = 640,  alts = { "Петя", "Петруха" } },
  { main = "Мария",   class = "PALADIN", rank = "Рейдер",  ep = 420,  alts = { "Маша" } },
  { main = "Сергей",  class = "ROGUE",   rank = "Рейдер",  ep = 260,  alts = { "Серёжа" } },
  { main = "Ольга",   class = "DRUID",   rank = "Новичок", ep = 80,   alts = { "Оля" } },
  { main = "Дмитрий", class = "HUNTER",  rank = "Рейдер",  ep = 35,   alts = {} },
}

local function BuildDemoData()
  local now = time()
  local player = UnitName("player") or "Игрок"
  local playerClass = "MAGE"
  if UnitClass then
    local _, token = UnitClass("player")
    playerClass = token or playerClass
  end

  local notes, classes, ranks = {}, {}, {}
  for _, member in ipairs(ROSTER) do
    notes[member.main] = tostring(member.ep)
    classes[member.main] = member.class
    ranks[member.main] = member.rank
    for _, alt in ipairs(member.alts) do
      notes[alt] = member.main
      classes[alt] = member.class
      ranks[alt] = member.rank
    end
  end
  classes[player] = playerClass
  ranks[player] = "Офицер"

  local function rec(ts, actor, name, reason, amount, op, main, id)
    return { ts, "EP", name, reason, amount, actor, id, main, op }
  end

  local records = {
    -- Old-style record without author/id: shown as "автор неизвестен", not undoable.
    { now - 25 * 86400, "EP", "Ольга", "Старый импорт", 10 },
    rec(now - 12 * 86400, "Анна", "Иван", "Босс: Император", 150, "award", "Иван", "demo-01"),
    rec(now - 10 * 86400, "Пётр", "Анна", "Босс: Император", 150, "award", "Анна", "demo-02"),
    rec(now - 4 * 86400, "Анна", "Маша", "Штраф за вайп", -30, "charge", "Мария", "demo-03"),
    rec(now - 3 * 86400, "Пётр", "Серёжа", "Штраф за вайп", -25, "charge", "Сергей", "demo-04"),
    rec(now - 2 * 86400, "Анна", "Иван", "Босс: Гневион", 200, "mass", "Иван", "demo-05"),
    rec(now - 1 * 86400, "Анна", "Пётр", "Бонус за активность", 80, "award", "Пётр", "demo-06"),
    rec(now - 8 * 3600, "Анна", "Ольга", "Decay 10%", -9, "decay", "Ольга", "demo-07"),
    rec(now - 3600, "Пётр", "Оля", "Бонус за активность", 40, "award", "Ольга", "demo-08"),
    rec(now, "Анна", "Пётр", "Босс: Испытание", 60, "award", "Пётр", "demo-09"),
    rec(now, player, "Анна", "Награда (демо)", 75, "award", "Анна", "demo-10"),
    rec(now, player, "Ваня", "Штраф (демо)", -20, "charge", "Иван", "demo-11"),
    rec(now, "Пётр", "Дмитрий", "Босс: Испытание", 60, "award", "Дмитрий", "demo-12"),
  }
  return notes, classes, ranks, records
end

function mod:Start()
  if EPLedger.demoMode then
    EPLedger:Print(L["Demo mode is already active. Use /reload to exit."])
    return false
  end
  if IsInGuild() then
    EPLedger:Print(L["Demo mode is available only outside a guild."])
    return false
  end

  local logmod = EPLedger:GetModule("log")
  local ui = EPLedger:GetModule("ui")
  if not logmod or not ui then return false end

  local notes, classes, ranks, records = BuildDemoData()
  local state = {
    notes = notes,
    classes = classes,
    ranks = ranks,
    origSetNote = GS.SetNote,
    origGetNote = GS.GetNote,
    origGetClass = GS.GetClass,
    origGetRank = GS.GetRank,
  }
  self.state = state

  GS.SetNote = function(_, name, note)
    state.notes[name] = note
    if GS.callbacks then
      GS.callbacks:Fire("GuildNoteChanged", name, note)
    end
  end
  GS.GetNote = function(_, name)
    return state.notes[name]
  end
  GS.GetClass = function(_, name)
    local class = state.classes[name] or state.classes[EPLedger:GetMain(name)]
    if class then return class end
    return state.origGetClass(GS, name)
  end
  GS.GetRank = function(_, name)
    local rank = state.ranks[name] or state.ranks[EPLedger:GetMain(name)]
    if rank then return rank end
    return state.origGetRank(GS, name)
  end
  GS.IsCurrentState = function() return true end

  EPLedger.demoMode = true

  if not logmod.db then logmod:OnInitialize() end
  if not logmod:IsEnabled() then logmod:Enable() end
  if not ui:IsEnabled() then ui:Enable() end
  logmod.demoLog = records

  for name, note in pairs(notes) do
    if GS.callbacks then
      GS.callbacks:Fire("GuildNoteChanged", name, note)
    end
  end
  logmod.callbacks:Fire("LogChanged", #records)

  if EPLedgerFrame then
    ShowUIPanel(EPLedgerFrame)
  end
  EPLedger:Print(string.format(L["Demo mode enabled: %d members and %d journal records. Nothing is saved; use /reload to exit."],
                               #ROSTER, #records))
  return true
end
