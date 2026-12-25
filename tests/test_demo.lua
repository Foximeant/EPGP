-- Guildless /epl demo mode with fake roster and journal (no real notes).
-- Run from the repository root: lua5.1 tests/test_demo.lua

local env = dofile("tests/test_env.lua")
dofile("EPLedger/epledger.lua")
dofile("EPLedger/modules/log.lua")
dofile("EPLedger/modules/demo.lua")

local function eq(actual, expected, message)
  if actual ~= expected then
    error((message or "eq") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function ok(value, message)
  if not value then error(message or "expected truthy value", 2) end
end
local function contains(list, name)
  if not list then return false end
  for _, item in ipairs(list) do if item == name then return true end end
  return false
end

EPLedger.SetupOptions = function() end
EPLedger:OnInitialize()
EPLedger:OnEnable()
local lm = EPLedger:GetModule("log")
lm:OnInitialize()

-- Minimal UI stand-in so demo can enable the window without creating real frames.
local ui = EPLedger:NewModule("ui")
function ui:OnEnable() end
EPLedgerFrame = {}
env.inGuild = false
EPLedger.demoMode = nil

local dm = EPLedger:GetModule("demo")
ok(dm ~= nil, "demo module registered")
eq(lm:IsEnabled(), false, "log starts disabled without guild")
eq(ui:IsEnabled(), false, "ui starts disabled without guild")

ok(dm:Start(), "demo starts outside guild")
eq(EPLedger.demoMode, true, "demoMode set")
eq(lm:IsEnabled(), true, "demo enables log module")
eq(ui:IsEnabled(), true, "demo enables UI module")
eq(env.shownPanel, EPLedgerFrame, "demo opens main window")
eq(next(Notes()), nil, "demo does not write the real note table")
eq(#lm:GetRecords(), 13, "demo has 13 journal records")

-- Fake roster, alts and classes.
eq(EPLedger:GetEPGP("Иван"), 1250, "demo main Иван")
eq(EPLedger:GetEPGP("Ваня"), 1250, "demo alt Ваня")
eq(EPLedger:GetMain("Ваня"), "Иван", "demo alt main")
eq(EPLedger:GetEPGP("Анна"), 980, "demo main Анна")
eq(EPLedger:GetClass("Иван"), "WARRIOR", "demo class of main")
eq(EPLedger:GetClass("Ваня"), "WARRIOR", "demo class of alt")
eq(EPLedger:GetClass("Tester"), "MAGE", "demo class of player")
ok(contains(EPLedger:SearchMembers("ваня"), "Иван"), "demo roster search finds alt")
ok(contains(EPLedger:SearchMembers("анюта"), "Анна"), "demo roster search finds second alt")
ok(contains(EPLedger:SearchMembers("пётр"), "Пётр"), "demo roster search folds ё")

-- Journal filters, summary and period boundaries in demo data.
eq(#lm:GetFilteredRecords({}), 13, "all demo records")
eq(#lm:GetFilteredRecords({ kind = "awards" }), 9, "positive demo records")
eq(#lm:GetFilteredRecords({ kind = "charges" }), 4, "negative demo records")
eq(#lm:GetFilteredRecords({ period = "today" }), 6, "today demo records")
eq(#lm:GetFilteredRecords({ period = "week" }), 10, "week demo records")
eq(#lm:GetFilteredRecords({ query = "демо" }), 2, "demo query by reason")
eq(#lm:GetFilteredRecords({ query = "штраф" }), 3, "demo query by reason without case")
local aw, ch, net, cnt = lm:Summarize(lm:GetFilteredRecords({}))
eq(cnt, 13, "demo summary count")
eq(net, aw + ch, "demo summary net")

-- First undoable action is the player's own charge demo-11.
local candidate = lm:GetUndoableRecord()
ok(candidate ~= nil, "demo has an undoable action")
eq(candidate[7], "demo-11", "first undoable is the player's charge")
eq(candidate[3], "Ваня", "undoable targets the alt")
eq(lm:CanUndo(), true, "undo button enabled")
local sentBefore = #env.Sent()
ok(lm:UndoRecord(candidate), "demo undo succeeds")
eq(EPLedger:GetEPGP("Иван"), 1270, "demo undo adds EP to main of alt")
eq(#lm:GetRecords(), 14, "demo undo appends a record")
local undoEntry = lm:GetRecords()[#lm:GetRecords()]
eq(undoEntry[9], "undo", "undo op in demo")
eq(undoEntry[10], "demo-11", "undo ref in demo")
eq(#env.Sent(), sentBefore, "demo undo is not broadcast")
local nextCandidate = lm:GetUndoableRecord()
ok(nextCandidate ~= nil, "another own action remains")
eq(nextCandidate[7], "demo-10", "second undoable is the player's award")

-- Calling Start again is refused and does not change state.
eq(dm:Start(), false, "second demo start is refused")
eq(#lm:GetRecords(), 14, "second start did not duplicate records")

print("DEMO TESTS PASSED")
