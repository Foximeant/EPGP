--
-- GetNumRecords(): Returns the number of log records.
--
-- GetLogRecord(i): Returns the ith log record starting 0 as formatted text.
--
-- GetRecords(): Returns the raw chronological log table (oldest first).
--
-- GetFilteredRecords(opts): Returns matching records newest first.
--   opts.query  — substring of player, main, author or reason
--   opts.kind   — "all", "awards" (amount > 0) or "charges" (amount < 0)
--   opts.period — "all", "today" or "week"
--
-- Summarize(records): Returns total awarded, total charged, net and count.
--
-- UndoRecord(record): Adds a synced reversing EP entry for your own last
-- single award or charge. The original record is kept in the journal.
--
-- This module also fires the following messages.
--
-- LogChanged(n): Fired when the log is changed. n is the new size of
-- the log.
--

local mod = EPLedger:NewModule("log", "AceComm-3.0", "AceEvent-3.0")

local L = LibStub:GetLibrary("AceLocale-3.0"):GetLocale("EPLedger")
local GS = LibStub("LibGuildStorage-1.2")
local deformat = LibStub("LibDeformat-3.0")

local CallbackHandler = LibStub("CallbackHandler-1.0")
if not mod.callbacks then
  mod.callbacks = CallbackHandler:New(mod)
end
local callbacks = mod.callbacks

-- Demo mode keeps its records in a transient table so they are never written
-- to SavedVariables. Normal play uses the persistent guild-profile log.
local function GetLogStore(self)
  return rawget(self, "demoLog") or self.db.profile.log
end

-- Record layout:
--   [1] timestamp, [2] kind ("EP"), [3] target name as passed to IncEPBy,
--   [4] reason, [5] amount
--   [6] author (player who made the change), [7] unique record id,
--   [8] main name, [9] operation type, [10] referenced record id (undo)
local REC_ACTOR, REC_ID, REC_MAIN, REC_OP, REC_REF = 6, 7, 8, 9, 10

local LOG_FORMAT_LEGACY = "LOG:%d\31%s\31%s\31%s\31%d"
local LOG_FORMAT = "LOG2:%d\31%s\31%s\31%s\31%d\31%s\31%s\31%s\31%s\31%s"

local timestamp_t = {}
local function GetTimestamp(diff)
  timestamp_t.month = select(2, CalendarGetDate())
  timestamp_t.day = select(3, CalendarGetDate())
  timestamp_t.year = select(4, CalendarGetDate())
  timestamp_t.hour = select(1, GetGameTime())
  timestamp_t.min = select(2, GetGameTime())
  if diff then
    timestamp_t.month = timestamp_t.month + (diff.month or 0)
    timestamp_t.day = timestamp_t.day + (diff.day or 0)
    timestamp_t.year = timestamp_t.year + (diff.year or 0)
    timestamp_t.hour = timestamp_t.hour + (diff.hour or 0)
    timestamp_t.min = timestamp_t.min + (diff.min or 0)
  end
  return time(timestamp_t)
end

local function StartOfDay(daysAgo)
  local month = select(2, CalendarGetDate())
  local day = select(3, CalendarGetDate()) - (daysAgo or 0)
  local year = select(4, CalendarGetDate())
  return time({year = year, month = month, day = day, hour = 0, min = 0, sec = 0})
end

local recordSerial = 0
local function NewRecordId()
  recordSerial = recordSerial + 1
  return string.format("%s-%d-%d-%d", UnitName("player") or "?",
                       GetTimestamp(), recordSerial, math.random(100000, 999999))
end

local function ClassifyAction(reason, amount, mass)
  if mass then
    local text = tostring(reason or "")
    if text == "Reset" then return "reset" end
    if text:match("^Decay ") then return "decay" end
    return "mass"
  end
  if (tonumber(amount) or 0) < 0 then return "charge" end
  return "award"
end

local function FindRecordIndexById(log, id)
  if not id or id == "" then return nil end
  for i = #log, 1, -1 do
    if log[i][REC_ID] == id then return i end
  end
end

local function BroadcastEntry(entry)
  -- Never broadcast transient demo records to the guild.
  if rawget(mod, "demoLog") then return end
  local message = string.format(LOG_FORMAT,
      entry[1], entry[2], entry[3], entry[4], entry[5],
      entry[REC_ACTOR] or "", entry[REC_ID] or "",
      entry[REC_MAIN] or "", entry[REC_OP] or "", entry[REC_REF] or "-")
  mod:SendCommMessage("EPL", message, "GUILD", nil, "BULK")
end

local function AppendToLog(kind, event_type, name, reason, amount, mass, undo)
  if undo then return end
  local entry = {GetTimestamp(), kind, name, reason, amount}
  entry[REC_ACTOR] = UnitName("player") or "?"
  entry[REC_ID] = NewRecordId()
  entry[REC_MAIN] = EPLedger:GetMain(name) or name
  entry[REC_OP] = ClassifyAction(reason, amount, mass)
  local log = GetLogStore(mod)
  table.insert(log, entry)
  BroadcastEntry(entry)
  callbacks:Fire("LogChanged", #log)
end

function mod:LogSync(prefix, msg, distribution, sender)
  if prefix ~= "EPL" or sender == UnitName("player") then return end

  local timestamp, kind, name, reason, amount, actor, id, main, op, refId
  if string.sub(msg, 1, 5) == "LOG2:" then
    timestamp, kind, name, reason, amount, actor, id, main, op, refId =
        deformat(msg, LOG_FORMAT)
  else
    timestamp, kind, name, reason, amount = deformat(msg, LOG_FORMAT_LEGACY)
  end
  if not timestamp or kind ~= "EP" then return end
  if refId == "-" or refId == "" then refId = nil end

  local log = GetLogStore(mod)
  if id and id ~= "" then
    if FindRecordIndexById(log, id) then return end
  else
    id = nil
  end

  local entry = {tonumber(timestamp), kind, name, reason, tonumber(amount)}
  if actor and actor ~= "" then entry[REC_ACTOR] = actor end
  if id then entry[REC_ID] = id end
  if main and main ~= "" then entry[REC_MAIN] = main end
  if op and op ~= "" then entry[REC_OP] = op end
  if refId and refId ~= "" then entry[REC_REF] = refId end
  table.insert(log, entry)
  callbacks:Fire("LogChanged", #log)
end

local function LogRecordToString(record)
  local timestamp, kind, name, reason, amount = unpack(record)

  if kind == "EP" then
    return string.format(L["%s: %+d EP (%s) to %s"],
                         date("%Y-%m-%d %H:%M", timestamp), amount, reason, name)
  else
    assert(false, "Unknown record in the log")
  end
end

function mod:GetNumRecords()
  return #GetLogStore(self)
end

function mod:GetLogRecord(i)
  local log = GetLogStore(self)
  local logsize = #log
  assert(i >= 0 and i < #log, "Index "..i.." is out of bounds")

  return LogRecordToString(log[logsize - i])
end

function mod:GetRecords()
  return GetLogStore(self)
end

local function FoldQuery(query)
  query = EPLedger:FoldSearchText(query or "")
  return query:match("^%s*(.-)%s*$") or ""
end

local function MatchesQuery(record, query)
  if query == "" then return true end
  local fields = { record[3], record[4], record[REC_ACTOR], record[REC_MAIN] }
  for i = 1, #fields do
    local value = fields[i]
    if type(value) == "string" and
       EPLedger:FoldSearchText(value):find(query, 1, true) then
      return true
    end
  end
  return false
end

function mod:GetFilteredRecords(opts)
  opts = opts or {}
  local query = FoldQuery(opts.query)
  local kind = opts.kind or "all"
  local period = opts.period or "all"
  local since
  if period == "today" then
    since = StartOfDay(0)
  elseif period == "week" then
    since = StartOfDay(6)
  end

  local result = {}
  local log = GetLogStore(self)
  for i = #log, 1, -1 do
    local record = log[i]
    local amount = tonumber(record[5]) or 0
    local timestamp = tonumber(record[1]) or 0
    local include = true
    if kind == "awards" and amount <= 0 then include = false end
    if kind == "charges" and amount >= 0 then include = false end
    if since and timestamp < since then include = false end
    if include and not MatchesQuery(record, query) then include = false end
    if include then table.insert(result, record) end
  end
  return result
end

function mod:Summarize(records)
  local awarded, charged = 0, 0
  for _, record in ipairs(records) do
    local amount = tonumber(record[5]) or 0
    if amount > 0 then
      awarded = awarded + amount
    elseif amount < 0 then
      charged = charged + amount
    end
  end
  return awarded, charged, awarded + charged, #records
end

local function IsUndone(log, recordId)
  for i = #log, 1, -1 do
    local record = log[i]
    if record[REC_OP] == "undo" and record[REC_REF] == recordId then
      return true
    end
  end
  return false
end

function mod:CanUndoRecord(record)
  if type(record) ~= "table" or not record[REC_ID] then return false end
  if record[REC_ACTOR] ~= UnitName("player") then return false end
  if record[REC_OP] ~= "award" and record[REC_OP] ~= "charge" then return false end
  if IsUndone(GetLogStore(self), record[REC_ID]) then return false end
  local amount = tonumber(record[5]) or 0
  if amount == 0 then return false end
  if amount > 0 then
    local currentEP = EPLedger:GetEPGP(record[3])
    if not currentEP or currentEP < amount then return false end
  end
  if not EPLedger:CanModifyEP() then return false end
  return EPLedger:CanIncEPBy(L["Undo"].." "..tostring(record[4] or ""), -amount)
end

function mod:GetUndoableRecord()
  local log = GetLogStore(self)
  for i = #log, 1, -1 do
    if self:CanUndoRecord(log[i]) then return log[i] end
  end
end

function mod:CanUndo()
  return self:GetUndoableRecord() ~= nil
end

function mod:GetUndoConfirmationText(record)
  local target = tostring(record[3] or "?")
  local main = record[REC_MAIN]
  if main and main ~= "" and main ~= target then
    target = target.." -> "..main
  end
  return L["Undo this EP change?"].."\n\n"..
         string.format(L["%s: %+d EP (%s) to %s"],
                       date("%d.%m.%Y %H:%M", tonumber(record[1]) or 0),
                       tonumber(record[5]) or 0,
                       tostring(record[4] or ""), target)..
         "\n"..L["A reversing entry will be added to the journal."]
end

function mod:UndoRecord(record)
  if not self:CanUndoRecord(record) then return false end
  local amount = tonumber(record[5]) or 0
  local name = record[3]
  local reason = tostring(record[4] or "")
  local undoReason = L["Undo"].." "..reason

  -- The EP change is logged manually below, with the original record's id.
  local result = EPLedger:IncEPBy(name, undoReason, -amount, false, true)
  if not result then return false end

  local entry = {GetTimestamp(), "EP", name, undoReason, -amount}
  entry[REC_ACTOR] = UnitName("player") or "?"
  entry[REC_ID] = NewRecordId()
  entry[REC_MAIN] = record[REC_MAIN] or EPLedger:GetMain(name) or name
  entry[REC_OP] = "undo"
  entry[REC_REF] = record[REC_ID]
  local log = GetLogStore(self)
  table.insert(log, entry)
  BroadcastEntry(entry)
  callbacks:Fire("LogChanged", #log)
  return true
end

function mod:UndoLastAction()
  local record = self:GetUndoableRecord()
  if not record then return false end
  return self:UndoRecord(record)
end

-- This is kept for historical reasons: see
-- http://code.google.com/p/epledger/issues/detail?id=350.
function mod:Snapshot()
  local t = self.db.profile.snapshot
  if not t then
    t = {}
    self.db.profile.snapshot = t
  end
  t.time = GetTimestamp()
  GS:Snapshot(t)
end

local function swap(t, i, j)
  t[i], t[j] = t[j], t[i]
end

local function reverse(t)
  for i=1,math.floor(#t / 2) do
    swap(t, i, #t - i + 1)
  end
end

function mod:TrimToOneMonth()
  -- The log is sorted in reverse timestamp. We do not want to remove
  -- one item at a time since this will result in O(n^2) time. So we
  -- build it anew.
  local new_log = {}
  local last_timestamp = GetTimestamp({ month = -1 })

  -- Go through the log in reverse order and stop when we reach an
  -- entry older than one month.
  for i=#self.db.profile.log,1,-1 do
    local record = self.db.profile.log[i]
    if record[1] < last_timestamp then
      break
    end
    table.insert(new_log, record)
  end

  -- The new log is in reverse order now so reverse it.
  reverse(new_log)

  self.db.profile.log = new_log

  callbacks:Fire("LogChanged", #self.db.profile.log)
end

local function KeepEPRecords(records)
  local kept = {}
  for _, record in ipairs(records) do
    if type(record) == "table" and record[2] == "EP" then
      table.insert(kept, record)
    end
  end
  return kept
end

mod.dbDefaults = {
  profile = {
    enabled = true,
    log = {},
  }
}

function mod:OnInitialize()
  self.db = EPLedger.db:RegisterNamespace("log", mod.dbDefaults)
end

function mod:OnEnable()
  EPLedger.RegisterCallback(mod, "EPAward", AppendToLog, "EP")
  mod:RegisterComm("EPL", "LogSync")
  self:RegisterEvent("PLAYER_ENTERING_WORLD")

  -- Upgrade the logs from older dbs
  if EPLedger.db.profile.log then
    self.db.profile.log = EPLedger.db.profile.log
    EPLedger.db.profile.log = nil
  end
  if EPLedger.db.profile.redo then
    EPLedger.db.profile.redo = nil
  end

  -- Old saved GP and bank-item records refer to removed actions; drop them
  -- so the EP-only log stays valid. The old redo stack is not used anymore:
  -- undo now creates a regular reversing journal entry.
  self.db.profile.log = KeepEPRecords(self.db.profile.log)
  self.db.profile.redo = nil

  -- This is kept for historical reasons. See:
  -- http://code.google.com/p/epledger/issues/detail?id=350.
  EPLedger.db.RegisterCallback(self, "OnDatabaseShutdown", "Snapshot")
end

function mod:PLAYER_ENTERING_WORLD()
    EPLedger:GetModule("log"):TrimToOneMonth()
end
