-- EP journal records, filters, sync and safe undo.
-- Run from the repository root: lua5.1 tests/test_log.lua

local env = dofile("tests/test_env.lua")
dofile("EPLedger/epledger.lua")
dofile("EPLedger/modules/log.lua")

local function eq(actual, expected, message)
  if actual ~= expected then
    error((message or "eq") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function ok(value, message)
  if not value then error(message or "expected truthy value", 2) end
end

EPLedger.SetupOptions = function() end
EPLedger:OnInitialize()
EPLedger:OnEnable()
local lm = EPLedger:GetModule("log")
lm:OnInitialize()
lm:Enable()

local nt = Notes()
local initial = { ["Иван"] = "100", ["AltIvan"] = "Иван", ["Alice"] = "50", ["OldMain"] = "10" }
for name, note in pairs(initial) do
  nt[name] = note
  SetPending(name)
end
SimSync()

-- 1. New EP log record contains author, id, main and operation type.
EPLedger:IncEPBy("Иван", "Boss", 100)
local log = lm:GetRecords()
eq(#log, 1, "one record after award")
local r = log[1]
eq(r[5], 100, "award amount")
eq(r[6], "Tester", "author stored")
eq(type(r[7]), "string", "id stored")
ok(#r[7] > 0, "id non-empty")
eq(r[8], "Иван", "main stored")
eq(r[9], "award", "op award")
local sent = SentMessages()
eq(#sent, 1, "award broadcast once")
eq(sent[1].prefix, "EPL", "short journal prefix")
eq(string.sub(sent[1].message, 1, 5), "LOG2:", "LOG2 wire format")
SimSync()

-- 2. Alt -> main resolution recorded; negative op classified as charge.
EPLedger:IncEPBy("AltIvan", "Штраф", -25)
SimSync()
log = lm:GetRecords()
eq(#log, 2, "charge logged")
r = log[2]
eq(r[6], "Tester", "charge author")
eq(r[8], "Иван", "alt charge records main")
eq(r[9], "charge", "op charge")
eq(EPLedger:GetEPGP("Иван"), 175, "EP after award and charge")

-- 3. Filters and summary.
local all = lm:GetFilteredRecords({})
eq(#all, 2, "all records")
local awards = lm:GetFilteredRecords({ kind = "awards" })
eq(#awards, 1, "awards filter")
eq(awards[1][5], 100, "awards filter value")
local charges = lm:GetFilteredRecords({ kind = "charges" })
eq(#charges, 1, "charges filter")
eq(charges[1][5], -25, "charges filter value")
local byReason = lm:GetFilteredRecords({ query = "ШТРАФ" })
eq(#byReason, 1, "cyrillic case-insensitive reason query")
eq(byReason[1][4], "Штраф", "reason query result")
local byAlt = lm:GetFilteredRecords({ query = "altivan" })
eq(#byAlt, 1, "target alt query")
eq(#lm:GetFilteredRecords({ query = "tester" }), 2, "author query")
local aw, ch, net, cnt = lm:Summarize(all)
eq(aw, 100, "sum awarded")
eq(ch, -25, "sum charged")
eq(net, 75, "sum net")
eq(cnt, 2, "sum count")

-- 4. Legacy incoming LOG message is accepted and visible but not undoable.
lm:LogSync("EPL", string.format("LOG:%d\31%s\31%s\31%s\31%d", 123456, "EP", "OldMain", "OldReason", 40), "GUILD", "Other")
eq(lm:GetNumRecords(), 3, "legacy LOG accepted")
local old = lm:GetRecords()[3]
eq(old[5], 40, "legacy amount")
eq(old[6], nil, "legacy has no author")
eq(lm:CanUndoRecord(old), false, "legacy record not undoable")
eq(#lm:GetFilteredRecords({ period = "today" }), 2, "today period excludes old legacy entry")
eq(#lm:GetFilteredRecords({ period = "week" }), 2, "week period excludes old legacy entry")
eq(#lm:GetFilteredRecords({ period = "all" }), 3, "all period includes old legacy entry")

-- 5. New incoming LOG2 message roundtrip + duplicate protection.
local wire = sent[2].message
lm.db.profile.log = {}
lm:LogSync("EPL", wire, "GUILD", "Other")
eq(lm:GetNumRecords(), 1, "LOG2 parsed")
local incoming = lm:GetRecords()[1]
eq(incoming[5], -25, "incoming amount")
eq(incoming[6], "Tester", "incoming author")
eq(incoming[8], "Иван", "incoming main")
eq(incoming[9], "charge", "incoming op")
eq(incoming[7], r[7], "incoming id")
lm:LogSync("EPL", wire, "GUILD", "Other")
eq(lm:GetNumRecords(), 1, "duplicate by id ignored")
lm:LogSync("EPL", wire, "GUILD", "Tester")
eq(lm:GetNumRecords(), 1, "own sender ignored")

-- 6. Safe undo: restore records to a clean known state and test.
lm.db.profile.log = {}
nt["Иван"] = "100"
SetPending("Иван")
SimSync()
EPLedger:IncEPBy("Иван", "Boss", 100) -- EP 100 -> 200
SimSync()
EPLedger:IncEPBy("Иван", "Fine", -20) -- EP 200 -> 180
SimSync()
eq(EPLedger:GetEPGP("Иван"), 180, "EP before undo")
local recs = lm:GetRecords()
eq(#recs, 2, "two records for undo test")
local charge = recs[2]
ok(lm:CanUndoRecord(charge), "own last charge undoable")
eq(lm:GetUndoableRecord(), charge, "undo picks latest own charge")
local sentBefore = #SentMessages()
ok(lm:UndoRecord(charge), "UndoRecord returns true")
SimSync()
recs = lm:GetRecords()
eq(#recs, 3, "undo adds a record, does not delete original")
local undoRec = recs[3]
eq(undoRec[5], 20, "undo compensates charge with +20")
eq(undoRec[9], "undo", "op undo")
eq(undoRec[10], charge[7], "undo references original id")
eq(undoRec[6], "Tester", "undo author")
eq(#SentMessages(), sentBefore + 1, "undo record is broadcast")
eq(SentMessages()[sentBefore + 1].prefix, "EPL", "undo uses journal prefix")
eq(EPLedger:GetEPGP("Иван"), 200, "EP restored after undo charge")
eq(lm:CanUndoRecord(charge), false, "already undone charge cannot be undone twice")
eq(lm:GetUndoableRecord(), recs[1], "next undo candidate is the earlier award")
ok(lm:UndoRecord(recs[1]), "undo earlier award")
SimSync()
eq(EPLedger:GetEPGP("Иван"), 100, "EP restored after undo award")
eq(#lm:GetRecords(), 4, "two compensating records added")
eq(lm:GetUndoableRecord(), nil, "nothing left to undo")

-- 7. Mass awards are not offered for undo.
EPLedger:IncEPBy("Иван", "MassBoss", 10, true)
SimSync()
local massRec = lm:GetRecords()[#lm:GetRecords()]
eq(massRec[9], "mass", "mass classified")
eq(lm:CanUndoRecord(massRec), false, "mass not undoable")
eq(lm:GetUndoableRecord(), nil, "no undoable after mass")

-- 8. Zero-result filter and decay classification.
eq(#lm:GetFilteredRecords({ query = "no-such-player-xyz" }), 0, "empty filter result")
EPLedger.db.profile.decay_p = 10
EPLedger:DecayEPGP()
SimSync()
local decayRec = lm:GetRecords()[#lm:GetRecords()]
eq(decayRec[9], "decay", "decay classified")
eq(lm:CanUndoRecord(decayRec), false, "decay not undoable")

print("LOG TESTS PASSED")
