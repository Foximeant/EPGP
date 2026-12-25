-- Core EP note parsing, awards, masking and roster search.
-- Run from the repository root: lua5.1 tests/test_core.lua

local env = dofile("tests/test_env.lua")
dofile("EPLedger/epledger.lua")

EPLedger.SetupOptions = function() end
EPLedger:OnInitialize()
EPLedger:OnEnable()

local function eq(actual, expected, message)
  if actual ~= expected then
    error((message or "eq") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function ok(value, message)
  if not value then error(message or "expected truthy value", 2) end
end

-- Note format: new EP-only and legacy "EP,GP".
eq(EPLedger:DecodeNote(nil), nil, "nil note")
eq(EPLedger:DecodeNote(""), 0, "empty note")
eq(EPLedger:DecodeNote("150"), 150, "EP-only note")
eq(EPLedger:DecodeNote("150,30"), 150, "legacy EP,GP note ignores GP")
eq(EPLedger:DecodeNote("bad"), nil, "invalid note")

local notes = Notes()
local seed = {
  ["Иван"] = "150", ["Ваня"] = "Иван", ["Иванушка"] = "Иван",
  ["Анна"] = "80", ["Анюта"] = "Анна",
  ["Пётр"] = "20,5", ["Петя"] = "Пётр",
  ["Сергей"] = "35", ["Серёжа"] = "Сергей",
  ["Новичок"] = "0", ["Сломанный"] = "abc",
}
for name, note in pairs(seed) do
  notes[name] = note
  SetPending(name)
end
SimSync()

eq(EPLedger:GetEPGP("Иван"), 150, "main EP")
eq(EPLedger:GetEPGP("Ваня"), 150, "alt resolves to main EP")
local _, _, altMain = EPLedger:GetEPGP("Ваня")
eq(altMain, "Иван", "alt reports main")
eq(EPLedger:GetMain("Ваня"), "Иван", "GetMain")
eq(EPLedger:GetMain("Анна"), "Анна", "main resolves to itself")
eq(EPLedger:GetNumAlts("Иван"), 2, "Иван alt count")
eq(EPLedger:GetEPGP("Пётр"), 20, "legacy GP half is ignored")
eq(EPLedger:GetEPGP("Новичок"), 0, "zero EP main")
eq(EPLedger:GetEPGP("Сломанный"), nil, "invalid note ignored")
eq(EPLedger:GetEPGP("Неизвестный"), nil, "unknown member")

-- Roster search: ASCII/Cyrillic case folding, main and alt names, trimming.
local function contains(list, name)
  if not list then return false end
  for _, item in ipairs(list) do if item == name then return true end end
  return false
end
ok(contains(EPLedger:SearchMembers("ван"), "Иван"), "search matches main and alt")
ok(contains(EPLedger:SearchMembers("ВАНЯ"), "Иван"), "alt search with uppercase Cyrillic")
ok(contains(EPLedger:SearchMembers("петя"), "Пётр"), "alt search finds main")
ok(contains(EPLedger:SearchMembers("пётр"), "Пётр"), "ё is folded to е")
ok(contains(EPLedger:SearchMembers("серёжа"), "Сергей"), "alt with ё finds main")
ok(contains(EPLedger:SearchMembers("  аНн "), "Анна"), "whitespace and mixed case")
eq(EPLedger:SearchMembers(""), nil, "empty search")
eq(EPLedger:SearchMembers("   "), nil, "whitespace search")
eq(#EPLedger:SearchMembers("нет-такого-игрока"), 0, "no match returns empty table")

-- Awards, alts and clamping at zero.
eq(EPLedger:IncEPBy("Ваня", "Босс", 50), "Иван", "award alt returns main")
SimSync()
eq(Notes()["Иван"], "200", "award updates main note")
eq(Notes()["Ваня"], "Иван", "award does not change alt pointer")
eq(EPLedger:GetEPGP("Иван"), 200, "award is visible in standings data")

EPLedger:IncEPBy("Иван", "Штраф", -1000)
SimSync()
eq(Notes()["Иван"], "0", "negative change clamps at zero")
eq(EPLedger:GetEPGP("Иван"), 0, "zero after clamp")

eq(EPLedger:CanIncEPBy("Награда", 10), true, "valid award")
eq(EPLedger:CanIncEPBy("", 10), false, "empty reason")
eq(EPLedger:CanIncEPBy("Награда", 0), false, "zero amount")
eq(EPLedger:CanIncEPBy("Награда", 1.5), false, "fractional amount")
eq(EPLedger:CanIncEPBy("Награда", 100000), false, "over-limit amount")

-- Mass award visits each main once, not every alt as a separate recipient.
EPLedger.db.profile.extras_p = 0
EPLedger:IncMassEPBy("Босс", 10)
SimSync()
eq(EPLedger:GetEPGP("Иван"), 10, "mass award to main")
eq(EPLedger:GetEPGP("Анна"), 90, "mass award to second main")
eq(EPLedger:GetEPGP("Пётр"), 30, "mass award to legacy-note main")
eq(EPLedger:GetEPGP("Сергей"), 45, "mass award to fourth main")
eq(Notes()["Ваня"], "Иван", "mass award leaves alt pointer intact")

-- Decay uses ceil(EP * percent / 100), rounded through AddEPLedger.
EPLedger.db.profile.decay_p = 10
ok(EPLedger:CanDecayEPGP(), "decay becomes available")
EPLedger:DecayEPGP()
SimSync()
eq(EPLedger:GetEPGP("Иван"), 9, "decay 10% of 10")
eq(EPLedger:GetEPGP("Анна"), 81, "decay 10% of 90")
eq(EPLedger:GetEPGP("Пётр"), 27, "decay 10% of 30")

-- Reset writes zero notes.
EPLedger:ResetEPGP()
SimSync()
eq(Notes()["Иван"], "0", "reset main note")
eq(Notes()["Анна"], "0", "reset second main note")
eq(EPLedger:GetEPGP("Иван"), 0, "reset EP")

-- The demo mode permission bypass must not leak into ordinary mode.
EPLedger.demoMode = nil
eq(EPLedger:CanIncEPBy("Награда", 1), true, "ordinary permission path still works")
EPLedger.demoMode = true
eq(EPLedger:CanModifyEP(), true, "demo permission")
EPLedger.demoMode = nil

print("CORE TESTS PASSED")
