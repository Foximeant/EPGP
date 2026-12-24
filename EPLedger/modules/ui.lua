--[[ EPLedger User Interface ]]--

local mod = EPLedger:NewModule("ui")
local L = LibStub("AceLocale-3.0"):GetLocale("EPLedger")
local GS = LibStub("LibGuildStorage-1.2")
local DLG = LibStub("LibDialog-1.0")
local GUI = LibStub("AceGUI-3.0")

local BUTTON_TEXT_PADDING = 20
local BUTTON_HEIGHT = 22
local ROW_TEXT_PADDING = 5

local function Debug(fmt, ...)
  DEFAULT_CHAT_FRAME:AddMessage(string.format(fmt, ...))
end

local function DebugFrame(frame, r, g, b)
  local t = frame:CreateTexture()
  t:SetAllPoints(frame)
  t:SetTexture(r or 0, g or 1, b or 0, 0.05)
end

local function DebugPoints(frame, name)
  Debug("%s top=%d bottom=%d left=%d right=%d height=%d width=%d", name,
        frame:GetTop(), frame:GetBottom(), frame:GetLeft(), frame:GetRight(),
        frame:GetHeight(), frame:GetWidth())
end

local SIDEFRAMES = {}
local function ToggleOnlySideFrame(frame)
  for _,f in ipairs(SIDEFRAMES) do
    if f == frame then
      if f:IsShown() then
        f:Hide()
      else
        f:Show()
      end
    else
      f:Hide()
    end
  end
end

local function CreateEPLedgerFrame()
  -- EPLedgerFrame
  local f = CreateFrame("Frame", "EPLedgerFrame", UIParent)
  f:Hide()
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetAttribute("UIPanelLayout-defined", true)
  f:SetAttribute("UIPanelLayout-enabled", true)
  f:SetAttribute("UIPanelLayout-area", "left")
  f:SetAttribute("UIPanelLayout-pushable", 5)
  f:SetAttribute("UIPanelLayout-whileDead", true)

  f:SetWidth(384)
  f:SetHeight(512)
  f:SetPoint("TOPLEFT", nil, "TOPLEFT", 0, -104)
  f:SetHitRectInsets(0, 30, 0, 45)

  local t = f:CreateTexture(nil, "BACKGROUND")
  t:SetTexture("Interface\\PetitionFrame\\GuildCharter-Icon")
  t:SetWidth(60)
  t:SetHeight(60)
  t:SetPoint("TOPLEFT", f, "TOPLEFT", 7, -6)

  t = f:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopLeft")
  t:SetWidth(256)
  t:SetHeight(256)
  t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)

  t = f:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopRight")
  t:SetWidth(128)
  t:SetHeight(256)
  t:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)

  t = f:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-General-BottomLeft")
  t:SetWidth(256)
  t:SetHeight(256)
  t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)

  t = f:CreateTexture(nil, "ARTWORK")
  t:SetTexture(
    "Interface\\PaperDollInfoFrame\\UI-Character-General-BottomRight")
  t:SetWidth(128)
  t:SetHeight(256)
  t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)

  t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  t:SetWidth(250)
  t:SetHeight(16)
  t:SetPoint("TOP", f, "TOP", 3, -16)
  t:SetText("EPLedger "..EPLedger.version)

  local cb = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -8)

  f:SetScript("OnHide", ToggleOnlySideFrame)
end

local function CreateTableHeader(parent)
  local h = CreateFrame("Button", nil, parent)
  h:SetHeight(24)

  local tl = h:CreateTexture(nil, "BACKGROUND")
  tl:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
  tl:SetWidth(5)
  tl:SetHeight(24)
  tl:SetPoint("TOPLEFT")
  tl:SetTexCoord(0, 0.07815, 0, 0.75)

  local tr = h:CreateTexture(nil, "BACKGROUND")
  tr:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
  tr:SetWidth(5)
  tr:SetHeight(24)
  tr:SetPoint("TOPRIGHT")
  tr:SetTexCoord(0.90625, 0.96875, 0, 0.75)

  local tm = h:CreateTexture(nil, "BACKGROUND")
  tm:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
  tm:SetHeight(24)
  tm:SetPoint("LEFT", tl, "RIGHT")
  tm:SetPoint("RIGHT", tr, "LEFT")
  tm:SetTexCoord(0.07815, 0.90625, 0, 0.75)

  h:SetHighlightTexture(
    "Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")

  return h
end

local function CreateTableRow(parent, rowHeight, widths, justifiesH)
  local row = CreateFrame("Button", nil, parent)
  row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  row:SetHeight(rowHeight)
  row:SetPoint("LEFT")
  row:SetPoint("RIGHT")

  row.cells = {}
  for i,w in ipairs(widths) do
    local c = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    c:SetHeight(rowHeight)
    c:SetWidth(w - (2 * ROW_TEXT_PADDING))
    c:SetJustifyH(justifiesH[i])
    if #row.cells == 0 then
      c:SetPoint("LEFT", row, "LEFT", ROW_TEXT_PADDING, 0)
    else
      c:SetPoint("LEFT", row.cells[#row.cells], "RIGHT", 2 * ROW_TEXT_PADDING, 0)
    end
    table.insert(row.cells, c)
    c:SetText(w)
  end

  return row
end

local function CreateTable(parent, texts, widths, justfiesH, rightPadding)
  assert(#texts == #widths and #texts == #justfiesH,
         "All specification tables must be the same size")
  -- Compute widths
  local totalFixedWidths = rightPadding or 0
  local numDynamicWidths = 0
  for i,w in ipairs(widths) do
    if w > 0 then
      totalFixedWidths = totalFixedWidths + w
    else
      numDynamicWidths = numDynamicWidths + 1
    end
  end
  local remainingWidthSpace = parent:GetWidth() - totalFixedWidths
  assert(remainingWidthSpace >= 0, "Widths specified exceed parent width")

  local dynamicWidth = math.floor(remainingWidthSpace / numDynamicWidths)
  local leftoverWidth = remainingWidthSpace % numDynamicWidths
  for i,w in ipairs(widths) do
    if w <= 0 then
      numDynamicWidths = numDynamicWidths - 1
      if numDynamicWidths then
        widths[i] = dynamicWidth
      else
        widths[i] = dynamicWidth + leftoverWidth
      end
    end
  end

  -- Make headers
  parent.headers = {}
  for i=1,#texts do
    local text, width, justifyH = texts[i], widths[i], justfiesH[i]
    local h = CreateTableHeader(parent, text, width)
    h:SetNormalFontObject("GameFontHighlightSmall")
    h:SetText(text)
    h:GetFontString():SetJustifyH(justifyH)
    h:SetWidth(width)
    if #parent.headers == 0 then
      h:SetPoint("TOPLEFT")
    else
      h:SetPoint("TOPLEFT", parent.headers[#parent.headers], "TOPRIGHT")
    end
    table.insert(parent.headers, h)
  end

  -- Make a frame for the rows
  local rowFrame = CreateFrame("Frame", nil, parent)
  rowFrame:SetPoint("TOP", parent.headers[#parent.headers], "BOTTOM")
  rowFrame:SetPoint("BOTTOMLEFT")
  rowFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -rightPadding, 0)
  parent.rowFrame = rowFrame

  -- Compute number of rows
  local fontHeight = select(2, GameFontNormalSmall:GetFont())
  local rowHeight = fontHeight + 4
  rowFrame.rowHeight = rowHeight
  local numRows = math.floor(rowFrame:GetHeight() / rowHeight)

  -- Make rows
  rowFrame.rows = {}
  for i=1,numRows do
    local r = CreateTableRow(rowFrame, rowHeight, widths, justfiesH)
    if #rowFrame.rows == 0 then
      r:SetPoint("TOP")
    else
      r:SetPoint("TOP", rowFrame.rows[#rowFrame.rows], "BOTTOM")
    end
    table.insert(rowFrame.rows, r)
  end
end

local function CreateEPLedgerLogFrame()
  local f = CreateFrame("Frame", "EPLedgerLogFrame", EPLedgerFrame)
  table.insert(SIDEFRAMES, f)

  f:SetResizable(true)
  f:SetMinResize(640, 435)
  f:SetMaxResize(1200, 435)

  f:Hide()
  f:SetWidth(720)
  f:SetHeight(435)
  f:SetPoint("TOPLEFT", EPLedgerFrame, "TOPRIGHT", -37, -6)

  local t = f:CreateTexture(nil, "OVERLAY")
  t:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Corner")
  t:SetWidth(32)
  t:SetHeight(32)
  t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -7)

  t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  t:SetPoint("TOPLEFT", f, "TOPLEFT", 17, -17)
  t:SetText(L["EP Log"])

  f:SetBackdrop(
    {
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true,
      tileSize = 32,
      edgeSize = 32,
      insets = { left=11, right=12, top=12, bottom=11 }
    })

  local sizer = CreateFrame("Button", nil, f)
  sizer:SetHeight(16)
  sizer:SetWidth(16)
  sizer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
  sizer:SetScript(
    "OnMouseDown",
    function (self) self:GetParent():StartSizing("BOTTOMRIGHT") end)
  sizer:SetScript(
    "OnMouseUp", function (self) self:GetParent():StopMovingOrSizing() end)

  local line1 = sizer:CreateTexture(nil, "BACKGROUND")
  line1:SetWidth(14)
  line1:SetHeight(14)
  line1:SetPoint("BOTTOMRIGHT", -8, 8)
  line1:SetTexture("Interface\\Tooltips\\UI-Tooltip-Border")
  local x = 0.1 * 14/17
  line1:SetTexCoord(0.05 - x, 0.5, 0.05, 0.5 + x, 0.05, 0.5 - x, 0.5 + x, 0.5)

  local line2 = sizer:CreateTexture(nil, "BACKGROUND")
  line2:SetWidth(8)
  line2:SetHeight(8)
  line2:SetPoint("BOTTOMRIGHT", -8, 8)
  line2:SetTexture("Interface\\Tooltips\\UI-Tooltip-Border")
  local x = 0.1 * 8/17
  line2:SetTexCoord(0.05 - x, 0.5, 0.05, 0.5 + x, 0.05, 0.5 - x, 0.5 + x, 0.5)

  local cb = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -3)

  local log = EPLedger:GetModule("log")

  local searchLabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  searchLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 17, -38)
  searchLabel:SetText(L["Search:"])

  local periodButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  periodButton:SetNormalFontObject("GameFontNormalSmall")
  periodButton:SetHighlightFontObject("GameFontHighlightSmall")
  periodButton:SetDisabledFontObject("GameFontDisableSmall")
  periodButton:SetHeight(BUTTON_HEIGHT)
  periodButton:SetWidth(170)
  periodButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -33)

  local typeButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  typeButton:SetNormalFontObject("GameFontNormalSmall")
  typeButton:SetHighlightFontObject("GameFontHighlightSmall")
  typeButton:SetDisabledFontObject("GameFontDisableSmall")
  typeButton:SetHeight(BUTTON_HEIGHT)
  typeButton:SetWidth(156)
  typeButton:SetPoint("RIGHT", periodButton, "LEFT", -6, 0)

  local searchBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  searchBox:SetFontObject("GameFontHighlightSmall")
  searchBox:SetHeight(22)
  searchBox:SetAutoFocus(false)
  searchBox:SetMaxLetters(80)
  searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 6, 0)
  searchBox:SetPoint("RIGHT", typeButton, "LEFT", -8, 0)

  local summary = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  summary:SetPoint("TOPLEFT", f, "TOPLEFT", 17, -64)
  summary:SetPoint("TOPRIGHT", f, "TOPRIGHT", -17, -64)
  summary:SetJustifyH("LEFT")
  summary:SetHeight(16)

  local header = CreateFrame("Frame", nil, f)
  header:SetPoint("TOPLEFT", f, "TOPLEFT", 21, -86)
  header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -44, -86)
  header:SetHeight(16)

  local headerTexts = { L["Time"], L["Player"], "EP", L["Reason"], L["Author"] }
  local headers = {}
  for i = 1, 5 do
    local fs = header:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetHeight(16)
    fs:SetJustifyH(i == 3 and "RIGHT" or "LEFT")
    fs:SetText(headerTexts[i])
    fs:SetTextColor(1, 0.82, 0)
    headers[i] = fs
  end

  local undo = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  undo:SetNormalFontObject("GameFontNormalSmall")
  undo:SetHighlightFontObject("GameFontHighlightSmall")
  undo:SetDisabledFontObject("GameFontDisableSmall")
  undo:SetHeight(BUTTON_HEIGHT)
  undo:SetText(L["Undo my action"])
  undo:SetWidth(undo:GetTextWidth() + BUTTON_TEXT_PADDING)
  undo:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -17, 13)
  undo:SetScript("OnClick", function()
    local record = log:GetUndoableRecord()
    if not record then return end
    DLG:Spawn("EPLedger_CONFIRM_UNDO", {
      record = record,
      text = log:GetUndoConfirmationText(record),
    })
  end)
  undo:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Undo my action"], 1, 0.82, 0)
    GameTooltip:AddLine(L["Undoes your own last single award or charge; a reversing entry is added to the journal."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  undo:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local scrollParent = CreateFrame("Frame", nil, f)
  scrollParent:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
  scrollParent:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -2)
  scrollParent:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 45)
  scrollParent:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 45)
  scrollParent:SetBackdrop(
    {
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true,
      tileSize = 16,
      edgeSize = 16,
      insets = { left=5, right=5, top=5, bottom=5 }
    })
  scrollParent:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r,
                                      TOOLTIP_DEFAULT_COLOR.g,
                                      TOOLTIP_DEFAULT_COLOR.b)
  scrollParent:SetBackdropColor(TOOLTIP_DEFAULT_BACKGROUND_COLOR.r,
                                TOOLTIP_DEFAULT_BACKGROUND_COLOR.g,
                                TOOLTIP_DEFAULT_BACKGROUND_COLOR.b)

  local font = "ChatFontSmall"
  local fontHeight = select(2, getglobal(font):GetFont())
  local rowHeight = fontHeight + 4
  local numRows = math.floor((scrollParent:GetHeight() - 4) / rowHeight)
  local rows = {}
  for i = 1, numRows do
    local row = CreateFrame("Button", nil, scrollParent)
    row:SetHeight(rowHeight)
    row:SetPoint("LEFT", scrollParent, "LEFT", 5, 0)
    row:SetPoint("RIGHT", scrollParent, "RIGHT", -28, 0)
    if i == 1 then
      row:SetPoint("TOP", scrollParent, "TOP", 0, -2)
    else
      row:SetPoint("TOP", rows[i - 1], "BOTTOM", 0, 0)
    end
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.cells = {}
    for c = 1, 5 do
      local cell = row:CreateFontString(nil, "ARTWORK", font)
      cell:SetHeight(rowHeight)
      cell:SetJustifyH(c == 3 and "RIGHT" or "LEFT")
      cell:SetPoint("LEFT", row, "LEFT", 0, 0)
      row.cells[c] = cell
    end
    rows[i] = row
  end

  local emptyText = scrollParent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  emptyText:SetPoint("CENTER", scrollParent, "CENTER", 0, 0)
  emptyText:SetText(L["No records"])
  emptyText:SetTextColor(0.7, 0.7, 0.7)
  emptyText:Hide()

  local scrollBar = CreateFrame("ScrollFrame", "EPLedgerLogRecordScrollFrame",
                                scrollParent, "FauxScrollFrameTemplateLight")
  scrollBar:SetWidth(scrollParent:GetWidth() - 35)
  scrollBar:SetHeight(scrollParent:GetHeight() - 10)
  scrollBar:SetPoint("TOPRIGHT", scrollParent, "TOPRIGHT", -28, -6)

  local TYPE_FILTERS = {
    { key = "all", label = L["Type: all"] },
    { key = "awards", label = L["Type: awards"] },
    { key = "charges", label = L["Type: charges"] },
  }
  local PERIOD_FILTERS = {
    { key = "all", label = L["Period: all time"] },
    { key = "today", label = L["Period: today"] },
    { key = "week", label = L["Period: 7 days"] },
  }
  local filter = { typeIndex = 1, periodIndex = 1, query = "" }

  local COLOR_POS = { 0.35, 1, 0.45 }
  local COLOR_NEG = { 1, 0.42, 0.42 }
  local COLOR_MUTED = { 0.65, 0.65, 0.65 }

  local function TargetLabel(record)
    local name = tostring(record[3] or "?")
    local main = record[8]
    if main and main ~= "" and main ~= name then
      return name.." -> "..main
    end
    return name
  end

  local function AuthorLabel(record)
    if record[6] and record[6] ~= "" then return record[6] end
    return L["Unknown author"]
  end

  local function LayoutColumns(totalWidth)
    local gap = 8
    local wTime, wEP, wAuthor = 86, 48, 108
    local remaining = totalWidth - gap * 4 - wTime - wEP - wAuthor
    local wTarget = math.floor(remaining * 0.4)
    if wTarget < 110 then wTarget = 110 end
    if wTarget > 200 then wTarget = 200 end
    local wReason = remaining - wTarget
    local widths = { wTime, wTarget, wEP, wReason, wAuthor }
    local xs = {}
    local pos = 0
    for i = 1, 5 do
      xs[i] = pos
      pos = pos + widths[i] + gap
    end
    return widths, xs
  end

  local function PlaceCell(cell, x, width)
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", cell:GetParent(), "TOPLEFT", x, 0)
    cell:SetWidth(width)
  end

  local function FillRow(row, record)
    row.record = record
    local amount = tonumber(record[5]) or 0
    local timestamp = tonumber(record[1]) or 0

    row.cells[1]:SetText(date("%d.%m.%y %H:%M", timestamp))
    row.cells[1]:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])

    row.cells[2]:SetText(TargetLabel(record))
    local targetClass = EPLedger:GetClass(record[3])
    local classColor = targetClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[targetClass]
    if classColor then
      row.cells[2]:SetTextColor(classColor.r, classColor.g, classColor.b)
    else
      row.cells[2]:SetTextColor(1, 1, 1)
    end

    row.cells[3]:SetText(string.format("%+d", amount))
    if amount > 0 then
      row.cells[3]:SetTextColor(COLOR_POS[1], COLOR_POS[2], COLOR_POS[3])
    elseif amount < 0 then
      row.cells[3]:SetTextColor(COLOR_NEG[1], COLOR_NEG[2], COLOR_NEG[3])
    else
      row.cells[3]:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    end

    row.cells[4]:SetText(tostring(record[4] or ""))
    row.cells[4]:SetTextColor(1, 1, 1)

    local author = AuthorLabel(record)
    row.cells[5]:SetText(author)
    local authorClass = record[6] and EPLedger:GetClass(record[6])
    local authorColor = authorClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[authorClass]
    if authorColor then
      row.cells[5]:SetTextColor(authorColor.r, authorColor.g, authorColor.b)
    else
      row.cells[5]:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
    end
  end

  local function SummarizeText(records)
    local awarded, charged, net, count = log:Summarize(records)
    local netColor = net >= 0 and "|cff66ff88" or "|cffff6666"
    return string.format(L["Awarded: %s | Charged: %s | Net: %s | Records: %d"],
                         "|cff66ff88"..string.format("%+d", awarded).."|r",
                         "|cffff6666"..string.format("%+d", charged).."|r",
                         netColor..string.format("%+d", net).."|r", count)
  end

  local function RefreshLog()
    if not f:IsVisible() then return end
    local records = log:GetFilteredRecords({
      query = filter.query,
      kind = TYPE_FILTERS[filter.typeIndex].key,
      period = PERIOD_FILTERS[filter.periodIndex].key,
    })

    local widths, xs = LayoutColumns(header:GetWidth())
    for i = 1, 5 do
      headers[i]:ClearAllPoints()
      headers[i]:SetPoint("TOPLEFT", header, "TOPLEFT", xs[i], 0)
      headers[i]:SetWidth(widths[i])
    end

    local total = #records
    local offset = FauxScrollFrame_GetOffset(scrollBar)
    if offset > 0 and offset >= total then
      offset = 0
      FauxScrollFrame_SetOffset(scrollBar, 0)
    end

    for i = 1, #rows do
      local row = rows[i]
      local record = records[offset + i]
      if record then
        for c = 1, 5 do
          PlaceCell(row.cells[c], xs[c], widths[c])
        end
        FillRow(row, record)
        row:Show()
      else
        row.record = nil
        row:Hide()
      end
    end

    summary:SetText(SummarizeText(records))
    if total == 0 then emptyText:Show() else emptyText:Hide() end
    FauxScrollFrame_Update(scrollBar, total, math.min(#rows, total - offset), rowHeight)
    if log:CanUndo() then undo:Enable() else undo:Disable() end
  end

  local function ResetScroll()
    if FauxScrollFrame_SetOffset then
      FauxScrollFrame_SetOffset(scrollBar, 0)
    end
  end

  for _, row in ipairs(rows) do
    row:SetScript("OnEnter", function(self)
      local record = self.record
      if not record then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(L["EP change"], 1, 0.82, 0)
      GameTooltip:AddDoubleLine(L["Time"], date("%d.%m.%Y %H:%M:%S", tonumber(record[1]) or 0), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Player"], TargetLabel(record), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("EP", string.format("%+d", tonumber(record[5]) or 0), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Reason"], tostring(record[4] or ""), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Author"], AuthorLabel(record), 1, 1, 1, 1, 1, 1)
      if record[7] then
        GameTooltip:AddDoubleLine("ID", tostring(record[7]), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
      end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  typeButton:SetText(TYPE_FILTERS[filter.typeIndex].label)
  periodButton:SetText(PERIOD_FILTERS[filter.periodIndex].label)
  typeButton:SetScript("OnClick", function()
    filter.typeIndex = filter.typeIndex % #TYPE_FILTERS + 1
    typeButton:SetText(TYPE_FILTERS[filter.typeIndex].label)
    ResetScroll()
    RefreshLog()
  end)
  periodButton:SetScript("OnClick", function()
    filter.periodIndex = filter.periodIndex % #PERIOD_FILTERS + 1
    periodButton:SetText(PERIOD_FILTERS[filter.periodIndex].label)
    ResetScroll()
    RefreshLog()
  end)
  searchBox:SetScript("OnTextChanged", function(self)
    filter.query = self:GetText()
    ResetScroll()
    RefreshLog()
  end)
  searchBox:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
  end)
  searchBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)

  f:SetScript("OnShow", RefreshLog)
  f:SetScript("OnSizeChanged", RefreshLog)
  scrollBar:SetScript("OnVerticalScroll", function(self, value)
    FauxScrollFrame_OnVerticalScroll(scrollBar, value, rowHeight, RefreshLog)
  end)
  log:RegisterCallback("LogChanged", RefreshLog)
  -- EP values arrive from guild notes asynchronously; refresh the undo button
  -- availability when the roster state updates.
  EPLedger.RegisterCallback(f, "StandingsChanged", RefreshLog)
end

local function EPLedgerSideFrameEPDropDown_SetList(dropDown)
  local list = {}
  local seen = {}
  local dungeons = {CalendarEventGetTextures(1)}
  for i=1,#dungeons,4 do
    if dungeons[i+2] == 4 and not seen[dungeons[i]] and dungeons[i+3] ~= "Looking For Raid" then
      seen[dungeons[i]] = true
      tinsert(list, dungeons[i])
    end
  end
  for _, reason in ipairs(EPLedger.db.profile.ep_reasons or {}) do
    if type(reason) == "string" and #reason > 0 and reason ~= OTHER and not seen[reason] then
      seen[reason] = true
      tinsert(list, reason)
    end
  end
  tinsert(list, OTHER)
  dropDown:SetList(list)
  local text = dropDown.text:GetText()
  for i=1,#list do
    if list[i] == text then
      dropDown:SetValue(i)
      break
    end
  end
end

local function AddEPControls(frame, withRecurring)
  local reasonLabel =
    frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  reasonLabel:SetText(L["EP Reason"])
  reasonLabel:SetPoint("TOPLEFT")

  local dropDown = GUI:Create("Dropdown")
  dropDown:SetWidth(168)
  dropDown.frame:SetParent(frame)
  dropDown:SetPoint("TOP", reasonLabel, "BOTTOM")
  dropDown:SetPoint("LEFT", frame, "LEFT", 15, 0)
  dropDown.text:SetJustifyH("LEFT")
  dropDown:SetCallback(
    "OnValueChanged",
    function(self, event, ...)
      local parent = self.frame:GetParent()
      local reason = self.text:GetText()
      local other = reason == OTHER
      parent.otherLabel:SetAlpha(other and 1 or 0.25)
      parent.otherEditBox:SetAlpha(other and 1 or 0.25)
      parent.otherEditBox:EnableKeyboard(other)
      parent.otherEditBox:EnableMouse(other)
      if other then
        parent.otherEditBox:SetFocus()
        reason = parent.otherEditBox:GetText()
      else
        parent.otherEditBox:ClearFocus()
      end
      local last_award = EPLedger.db.profile.last_awards[reason]
      if last_award then
          parent.editBox:SetText(last_award)
      end
    end)
  dropDown.button:HookScript(
    "OnMouseDown",
    function(self)
      if not self.obj.open then EPLedgerSideFrameEPDropDown_SetList(self.obj) end
    end)
  dropDown.button:HookScript(
    "OnClick",
    function(self)
      if self.obj.open then self.obj.pullout:SetWidth(285) end
    end)

  local otherLabel =
    frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  otherLabel:SetText(OTHER)
  otherLabel:SetPoint("LEFT", reasonLabel)
  otherLabel:SetPoint("TOP", dropDown.frame, "BOTTOM", 0, -2)

  local otherEditBox = CreateFrame("EditBox", "$parentEPControlOtherEditBox",
                                   frame, "InputBoxTemplate")
  otherEditBox:SetFontObject("GameFontHighlightSmall")
  otherEditBox:SetHeight(24)
  otherEditBox:SetAutoFocus(false)
  otherEditBox:SetPoint("LEFT", frame, "LEFT", 25, 0)
  otherEditBox:SetPoint("RIGHT", frame, "RIGHT", -15, 0)
  otherEditBox:SetPoint("TOP", otherLabel, "BOTTOM")
  otherEditBox:SetScript(
    "OnTextChanged",
    function(self)
      local last_award =
        EPLedger.db.profile.last_awards[self:GetText()]
      if last_award then
        frame.editBox:SetText(last_award)
      end
    end)

  local label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  label:SetText(L["Value"])
  label:SetPoint("LEFT", reasonLabel)
  label:SetPoint("TOP", otherEditBox, "BOTTOM")

  local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  button:SetNormalFontObject("GameFontNormalSmall")
  button:SetHighlightFontObject("GameFontHighlightSmall")
  button:SetDisabledFontObject("GameFontDisableSmall")
  button:SetHeight(BUTTON_HEIGHT)
  button:SetText(L["Award EP"])
  button:SetWidth(button:GetTextWidth() + BUTTON_TEXT_PADDING)
  button:SetPoint("RIGHT", otherEditBox, "RIGHT")
  button:SetPoint("TOP", label, "BOTTOM")

  local editBox = CreateFrame("EditBox", "$parentEPControlEditBox",
                              frame, "InputBoxTemplate")
  editBox:SetFontObject("GameFontHighlightSmall")
  editBox:SetHeight(24)
  editBox:SetAutoFocus(false)
  editBox:SetPoint("LEFT", frame, "LEFT", 25, 0)
  editBox:SetPoint("RIGHT", button, "LEFT")
  editBox:SetPoint("TOP", label, "BOTTOM")

  local function EnabledStatus(self)
    local reason = dropDown.text:GetText()
    if reason == OTHER then
      reason = otherEditBox:GetText()
    end
    local amount = editBox:GetNumber()
    if EPLedger:CanIncEPBy(reason, amount) then
      self:Enable()
    else
      self:Disable()
    end
  end
  button:SetScript("OnUpdate", EnabledStatus)

  if withRecurring then
    local recurring =
      CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    recurring:SetWidth(20)
    recurring:SetHeight(20)
    recurring:SetPoint("TOP", editBox, "BOTTOMLEFT")
    recurring:SetPoint("LEFT", reasonLabel)
    recurring:SetScript(
      "OnUpdate",
      function (self)
        if EPLedger:RunningRecurringEP() then
          self:Enable()
        else
          EnabledStatus(self)
        end
      end)

    local label =
      frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetText(L["Recurring"])
    label:SetPoint("LEFT", recurring, "RIGHT")

    local timePeriod =
      frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    timePeriod:SetJustifyH("RIGHT")

    local incButton = CreateFrame("Button", nil, frame)
    incButton:SetNormalTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Up")
    incButton:SetPushedTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Down")
    incButton:SetDisabledTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Disabled")
    incButton:SetWidth(24)
    incButton:SetHeight(24)

    local decButton = CreateFrame("Button", nil, frame)
    decButton:SetNormalTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollDownButton-Up")
    decButton:SetPushedTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollDownButton-Down")
    decButton:SetDisabledTexture(
      "Interface\\MainMenuBar\\UI-MainMenu-ScrollDownButton-Disabled")
    decButton:SetWidth(24)
    decButton:SetHeight(24)

    decButton:SetPoint("RIGHT", -15, 0)
    decButton:SetPoint("TOP", recurring, "TOP")
    incButton:SetPoint("RIGHT", decButton, "LEFT", 8, 0)
    timePeriod:SetPoint("RIGHT", incButton, "LEFT")

    function frame:UpdateTimeControls()
      local period_mins = EPLedger:RecurringEPPeriodMinutes()
      local fmt, val = SecondsToTimeAbbrev(period_mins * 60)
      timePeriod:SetText(fmt:format(val))
      recurring:SetChecked(EPLedger:RunningRecurringEP())
      if period_mins == 1 or EPLedger:RunningRecurringEP() then
        decButton:Disable()
      else
        decButton:Enable()
      end
      if EPLedger:RunningRecurringEP() then
        incButton:Disable()
      else
        incButton:Enable()
      end
    end

    incButton:SetScript(
      "OnClick",
      function(self)
        local period_mins = EPLedger:RecurringEPPeriodMinutes()
        EPLedger:RecurringEPPeriodMinutes(period_mins + 1)
        self:GetParent():UpdateTimeControls()
      end)

    decButton:SetScript(
      "OnClick",
      function(self)
        local period_mins = EPLedger:RecurringEPPeriodMinutes()
        EPLedger:RecurringEPPeriodMinutes(period_mins - 1)
        self:GetParent():UpdateTimeControls()
      end)

    frame.recurring = recurring
    frame.incButton = incButton
    frame.decButton = decButton
  end

  frame:SetHeight(
    reasonLabel:GetHeight() +
    dropDown.frame:GetHeight() +
    otherLabel:GetHeight() +
    otherEditBox:GetHeight() +
    label:GetHeight() +
    button:GetHeight() +
    (withRecurring and frame.recurring:GetHeight() or 0))

  frame.reasonLabel = reasonLabel
  frame.dropDown = dropDown
  frame.otherLabel = otherLabel
  frame.otherEditBox = otherEditBox
  frame.label = label
  frame.editBox = editBox
  frame.button = button

  frame.OnShow =
    function(self)
      self.editBox:SetText("")
      self.dropDown:SetValue(nil)
      self.dropDown.frame:Show()
      self.otherLabel:SetAlpha(0.25)
      self.otherEditBox:SetAlpha(0.25)
      self.otherEditBox:EnableKeyboard(false)
      self.otherEditBox:EnableMouse(false)
      if self.UpdateTimeControls then
        self:UpdateTimeControls()
      end
    end
end

local function CreateEPLedgerSideFrame(self)
  local f = CreateFrame("Frame", "EPLedgerSideFrame", EPLedgerFrame)
  table.insert(SIDEFRAMES, f)

  f:Hide()
  f:SetWidth(225)
  f:SetHeight(165)
  f:SetPoint("TOPLEFT", EPLedgerFrame, "TOPRIGHT", -33, -20)

  local h = f:CreateTexture(nil, "ARTWORK")
  h:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
  h:SetWidth(300)
  h:SetHeight(68)
  h:SetPoint("TOP", -9, 12)

  f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  f.title:SetPoint("TOP", h, "TOP", 0, -15)

  local t = f:CreateTexture(nil, "OVERLAY")
  t:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Corner")
  t:SetWidth(32)
  t:SetHeight(32)
  t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -7)

  f:SetBackdrop(
    {
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true,
      tileSize = 32,
      edgeSize = 32,
      insets = { left=11, right=12, top=12, bottom=11 }
    })

  local cb = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -3)

  local epFrame = CreateFrame("Frame", nil, f)
  epFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 15, -30)
  epFrame:SetPoint("TOPRIGHT", f, "TOPRIGHT", -15, -30)

  f:SetScript("OnShow", function(self)
    self.title:SetText(self.name)
    if not epFrame.button then
      AddEPControls(epFrame)
      epFrame.button:SetScript(
        "OnClick",
        function(self)
          local reason = epFrame.dropDown.text:GetText()
          if reason == OTHER then
            reason = epFrame.otherEditBox:GetText()
          end
          local amount = epFrame.editBox:GetNumber()
          EPLedger:IncEPBy(f.name, reason, amount)
        end)
    end
    self:SetHeight(epFrame:GetHeight() + 45)
    if epFrame.OnShow then epFrame:OnShow() end
  end)
end

local function CreateEPLedgerSideFrame2()
  local f = CreateFrame("Frame", "EPLedgerSideFrame2", EPLedgerFrame)
  table.insert(SIDEFRAMES, f)

  f:Hide()
  f:SetWidth(225)
  f:SetHeight(165)
  f:SetPoint("BOTTOMLEFT", EPLedgerFrame, "BOTTOMRIGHT", -33, 72)

  f:SetBackdrop(
    {
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true,
      tileSize = 32,
      edgeSize = 32,
      insets = { left=11, right=12, top=12, bottom=11 }
    })

  local cb = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -3)

  local epFrame = CreateFrame("Frame", nil, f)
  epFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 15, -15)
  epFrame:SetPoint("TOPRIGHT", f, "TOPRIGHT", -15, -15)
  epFrame:SetScript("OnShow", function()
    if not epFrame.button then
      AddEPControls(epFrame, true)
      epFrame.button:SetScript(
        "OnClick",
        function(self)
          local reason = epFrame.dropDown.text:GetText()
          if reason == OTHER then
            reason = epFrame.otherEditBox:GetText()
          end
          local amount = epFrame.editBox:GetNumber()
          EPLedger:IncMassEPBy(reason, amount)
        end)
      epFrame.recurring:SetScript(
        "OnClick",
        function(self)
          if not EPLedger:RunningRecurringEP() then
            local reason = epFrame.dropDown.text:GetText()
            if reason == OTHER then
              reason = epFrame.otherEditBox:GetText()
            end
            local amount = epFrame.editBox:GetNumber()
            EPLedger:StartRecurringEP(reason, amount)
          else
            EPLedger:StopRecurringEP()
          end
          self:GetParent():UpdateTimeControls()
        end)
    end
    if epFrame.OnShow then epFrame:OnShow() end
  end)
end

local function CreateEPLedgerFrameStandings()
  -- Make the show everyone checkbox
  local f = CreateFrame("Frame", nil, EPLedgerFrame)
  f:SetHeight(28)
  f:SetPoint("TOPRIGHT", EPLedgerFrame, "TOPRIGHT", -42, -38)

  local tr = f:CreateTexture(nil, "BACKGROUND")
  tr:SetTexture("Interface\\ClassTrainerFrame\\UI-ClassTrainer-FilterBorder")
  tr:SetWidth(12)
  tr:SetHeight(28)
  tr:SetPoint("TOPRIGHT")
  tr:SetTexCoord(0.90625, 1, 0, 1)

  local tl = f:CreateTexture(nil, "BACKGROUND")
  tl:SetTexture("Interface\\ClassTrainerFrame\\UI-ClassTrainer-FilterBorder")
  tl:SetWidth(12)
  tl:SetHeight(28)
  tl:SetPoint("TOPLEFT")
  tl:SetTexCoord(0, 0.09375, 0, 1)

  local tm = f:CreateTexture(nil, "BACKGROUND")
  tm:SetTexture("Interface\\ClassTrainerFrame\\UI-ClassTrainer-FilterBorder")
  tm:SetHeight(28)
  tm:SetPoint("RIGHT", tr, "LEFT")
  tm:SetPoint("LEFT", tl, "RIGHT")
  tm:SetTexCoord(0.09375, 0.90625, 0, 1)

  local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  cb:SetWidth(20)
  cb:SetHeight(20)
  cb:SetPoint("RIGHT", f, "RIGHT", -8, 0)
  cb:SetScript(
    "OnShow",
    function(self)
      self:SetChecked(EPLedger:StandingsShowEveryone())
    end)
  cb:SetScript(
    "OnClick",
    function(self)
      EPLedger:StandingsShowEveryone(not not self:GetChecked())
    end)
  local t = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  t:SetText(L["Show everyone"])
  t:SetPoint("RIGHT", cb, "LEFT", 0, 2)
  f:SetWidth(t:GetStringWidth() + 4 * tl:GetWidth() + cb:GetWidth())

  local function HideWhileNotInRaid(self)
    if UnitInRaid("player") then
      self:Show()
    else
      self:Hide()
    end
  end

  f:RegisterEvent("RAID_ROSTER_UPDATE")
  f:SetScript("OnEvent", HideWhileNotInRaid)
  f:SetScript("OnShow", HideWhileNotInRaid)

  -- Make the log frame
  CreateEPLedgerLogFrame()

  -- Make the side frame
  CreateEPLedgerSideFrame()

  -- Make the second side frame
  CreateEPLedgerSideFrame2()

  -- Make the main frame
  local main = CreateFrame("Frame", nil, EPLedgerFrame)
  main:SetWidth(325)
  main:SetHeight(358)
  main:SetPoint("TOPLEFT", EPLedgerFrame, 19, -72)

  local searchLabel = main:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  searchLabel:SetText(L["Search roster"])
  searchLabel:SetPoint("TOPLEFT", main, "TOPLEFT", 0, -3)

  local searchBox = CreateFrame("EditBox", "$parentSearchBox", main, "InputBoxTemplate")
  searchBox:SetFontObject("GameFontHighlightSmall")
  searchBox:SetHeight(22)
  searchBox:SetAutoFocus(false)
  searchBox:SetMaxLetters(60)
  searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 6, 0)
  searchBox:SetPoint("RIGHT", main, "RIGHT", -4, 0)
  searchBox:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
  end)
  searchBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)

  local award = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
  award:SetNormalFontObject("GameFontNormalSmall")
  award:SetHighlightFontObject("GameFontHighlightSmall")
  award:SetDisabledFontObject("GameFontDisableSmall")
  award:SetHeight(BUTTON_HEIGHT)
  award:SetPoint("BOTTOMLEFT")
  award:SetText(L["Mass EP Award"])
  award:SetWidth(award:GetTextWidth() + BUTTON_TEXT_PADDING)
  award:RegisterEvent("RAID_ROSTER_UPDATE")
  award:SetScript(
    "OnClick",
    function()
      ToggleOnlySideFrame(EPLedgerSideFrame2)
    end)

  local log = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
  log:SetNormalFontObject("GameFontNormalSmall")
  log:SetHighlightFontObject("GameFontHighlightSmall")
  log:SetDisabledFontObject("GameFontDisableSmall")
  log:SetHeight(BUTTON_HEIGHT)
  log:SetPoint("BOTTOMRIGHT")
  log:SetText(L["Journal"])
  log:SetWidth(log:GetTextWidth() + BUTTON_TEXT_PADDING)
  log:SetScript(
    "OnClick",
    function(self, button, down)
      ToggleOnlySideFrame(EPLedgerLogFrame)
    end)

  local decay = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
  decay:SetNormalFontObject("GameFontNormalSmall")
  decay:SetHighlightFontObject("GameFontHighlightSmall")
  decay:SetDisabledFontObject("GameFontDisableSmall")
  decay:SetHeight(BUTTON_HEIGHT)
  decay:SetPoint("RIGHT", log, "LEFT")
  decay:SetText(L["Decay"])
  decay:SetWidth(decay:GetTextWidth() + BUTTON_TEXT_PADDING)
  decay:SetScript(
    "OnClick",
    function(self, button, down)
      DLG:Spawn("EPLedger_DECAY", EPLedger:GetDecayPercent())
    end)
  decay:SetScript(
    "OnUpdate",
    function(self)
      if EPLedger:CanDecayEPGP() then
        self:Enable()
      else
        self:Disable()
      end
    end)

  local fontHeight = select(2, GameFontNormal:GetFont())

  local recurringTime = main:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  recurringTime:SetHeight(fontHeight)
  recurringTime:SetJustifyH("CENTER")
  recurringTime:SetPoint("LEFT", award, "RIGHT")
  recurringTime:SetPoint("RIGHT", decay, "LEFT")
  recurringTime:Hide()
  function recurringTime:StartRecurringAward()
    self:Show()
  end
  function recurringTime:ResumeRecurringAward()
    self:Show()
  end
  function recurringTime:StopRecurringAward()
    self:Hide()
  end
  function recurringTime:RecurringAwardUpdate(
      event_type, reason, amount, time_left)
    local fmt, val = SecondsToTimeAbbrev(time_left)
    self:SetFormattedText(L["Next award in "] .. fmt, val)
  end

  EPLedger.RegisterCallback(recurringTime, "StartRecurringAward")
  EPLedger.RegisterCallback(recurringTime, "ResumeRecurringAward")
  EPLedger.RegisterCallback(recurringTime, "StopRecurringAward")
  EPLedger.RegisterCallback(recurringTime, "RecurringAwardUpdate")

  -- Make the status text
  local statusText = main:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  statusText:SetHeight(fontHeight)
  statusText:SetJustifyH("CENTER")
  statusText:SetPoint("BOTTOMLEFT", award, "TOPLEFT")
  statusText:SetPoint("BOTTOMRIGHT", log, "TOPRIGHT")

  function statusText:TextUpdate()
    self:SetFormattedText(
      L["Decay=%s%% Extras=%s%%"],
      "|cFFFFFFFF"..EPLedger:GetDecayPercent().."|r",
      "|cFFFFFFFF"..EPLedger:GetExtrasPercent().."|r")
  end
  EPLedger.RegisterCallback(statusText, "DecayPercentChanged", "TextUpdate")
  EPLedger.RegisterCallback(statusText, "ExtrasPercentChanged", "TextUpdate")

  -- Make the mode text
  local modeText = main:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  modeText:SetHeight(fontHeight)
  modeText:SetJustifyH("CENTER")
  modeText:SetPoint("BOTTOMLEFT", statusText, "TOPLEFT")
  modeText:SetPoint("BOTTOMRIGHT", statusText, "TOPRIGHT")

  function modeText:TextUpdate()
    local mode
    if UnitInRaid("player") then
      mode = "|cFFFF0000"..RAID.."|r"
    else
      mode = "|cFF00FF00"..GUILD.."|r"
    end
    self:SetFormattedText("%s (%s)", mode,
                          "|cFFFFFFFF"..EPLedger:GetNumMembersInAwardList().."|r")
  end

  -- Make the table frame (below the search box)
  local tabl = CreateFrame("Frame", nil, main)
  tabl:SetPoint("TOPLEFT", main, "TOPLEFT", 0, -26)
  tabl:SetPoint("TOPRIGHT", main, "TOPRIGHT", 0, -26)
  tabl:SetPoint("BOTTOM", modeText, "TOP")
  -- Also hook the status texts to update on show
  tabl:SetScript(
    "OnShow",
    function (self)
      statusText:TextUpdate()
      modeText:TextUpdate()
    end)

  -- Populate the table
  CreateTable(tabl,
              {"Name", "EP"},
              {0, 64},
              {"LEFT", "RIGHT"},
              27)  -- The scrollBarWidth

  -- Make the scrollbar
  local rowFrame = tabl.rowFrame
  rowFrame.needUpdate = true
  local scrollBar = CreateFrame("ScrollFrame", "EPLedgerScrollFrame",
                                rowFrame, "FauxScrollFrameTemplateLight")
  scrollBar:SetWidth(rowFrame:GetWidth())
  scrollBar:SetPoint("TOPRIGHT", rowFrame, "TOPRIGHT", 0, -2)
  scrollBar:SetPoint("BOTTOMRIGHT")

  -- Make all our rows have a check on them and setup the OnClick
  -- handler for each row.
  for i,r in ipairs(rowFrame.rows) do
    r.check = r:CreateTexture(nil, "BACKGROUND")
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.check:SetWidth(r:GetHeight())
    r.check:SetHeight(r:GetHeight())
    r.check:SetPoint("RIGHT", r.cells[1])

    r:RegisterForClicks("LeftButtonDown")
    r:SetScript(
      "OnClick",
      function(self, value)
        if IsModifiedClick("QUESTWATCHTOGGLE") then
          if self.check:IsShown() then
            EPLedger:DeSelectMember(self.name)
          else
            EPLedger:SelectMember(self.name)
          end
        else
          if EPLedgerSideFrame.name ~= self.name then
            self:LockHighlight()
            EPLedgerSideFrame:Hide()
            EPLedgerSideFrame.name = self.name
          end
          ToggleOnlySideFrame(EPLedgerSideFrame)
        end
      end)

    r:SetScript(
      "OnEnter",
      function(self)
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
        GameTooltip:AddLine(GS:GetRank(self.name))
        if EPLedger:GetNumAlts(self.name) > 0 then
          GameTooltip:AddLine("\n"..L["Alts"])
          for i=1,EPLedger:GetNumAlts(self.name) do
            GameTooltip:AddLine(EPLedger:GetAlt(self.name, i), 1, 1, 1)
          end
        end
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT")
        GameTooltip:Show()
      end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  -- Hook up the headers
  tabl.headers[1]:SetScript(
    "OnClick", function(self) EPLedger:StandingsSort("NAME") end)
  tabl.headers[2]:SetScript(
    "OnClick", function(self) EPLedger:StandingsSort("EP") end)

  -- Install the update function on rowFrame.
  local function UpdateStandings()
    if not rowFrame.needUpdate then return end
    modeText:TextUpdate()

    local offset = FauxScrollFrame_GetOffset(EPLedgerScrollFrame)
    local query = rowFrame.searchText
    local results
    if query and query ~= "" then
      results = EPLedger:SearchMembers(query)
    end
    local numMembers
    if results then
      numMembers = #results
    else
      numMembers = EPLedger:GetNumMembers()
    end
    local numDisplayedMembers = math.min(#rowFrame.rows, numMembers - offset)
    for i=1,#rowFrame.rows do
      local row = rowFrame.rows[i]
      local j = i + offset
      if j <= numMembers then
        if results then
          row.name = results[j]
        else
          row.name = EPLedger:GetMember(j)
        end
        row.cells[1]:SetText(row.name)
        local c = RAID_CLASS_COLORS[EPLedger:GetClass(row.name)]
        row.cells[1]:SetTextColor(c.r, c.g, c.b)
        local ep = EPLedger:GetEPGP(row.name)
        row.cells[2]:SetText(ep)
        row.check:Hide()
        if UnitInRaid("player") and EPLedger:StandingsShowEveryone() then
          if EPLedger:IsMemberInAwardList(row.name) then
            row.check:Show()
          end
        elseif EPLedger:IsAnyMemberInExtrasList() then
          if EPLedger:IsMemberInAwardList(row.name) then
            row.check:Show()
          end
        end
        row:Show()
      else
        row:Hide()
      end
      -- Fix the highlighting of the rows
      if row.name == EPLedgerSideFrame.name then
        row:LockHighlight()
      else
        row:UnlockHighlight()
      end
    end

    FauxScrollFrame_Update(EPLedgerScrollFrame, numMembers, numDisplayedMembers,
                           rowFrame.rowHeight, nil, nil, nil, nil,
                           nil, nil, true)
    EPLedgerSideFrame:SetScript(
      "OnHide",
      function(self)
        self.name = nil
        rowFrame.needUpdate = true
        UpdateStandings()
      end)
    rowFrame.needUpdate = nil
  end

  rowFrame:SetScript("OnUpdate", UpdateStandings)
  EPLedger.RegisterCallback(rowFrame, "StandingsChanged",
                        function() rowFrame.needUpdate = true end)
  rowFrame:SetScript("OnShow", UpdateStandings)
  searchBox:SetScript("OnTextChanged", function(self)
    rowFrame.searchText = self:GetText()
    rowFrame.needUpdate = true
    if FauxScrollFrame_SetOffset then
      FauxScrollFrame_SetOffset(scrollBar, 0)
    end
  end)
  scrollBar:SetScript(
    "OnVerticalScroll",
    function(self, value)
      rowFrame.needUpdate = true
      FauxScrollFrame_OnVerticalScroll(
        self, value, rowFrame.rowHeight, UpdateStandings)
    end)
end

function mod:OnEnable()
  if not EPLedgerFrame then
    CreateEPLedgerFrame()
    CreateEPLedgerFrameStandings()
  end

  HideUIPanel(EPLedgerFrame)
  EPLedgerFrame:SetScript("OnShow", GuildRoster)
end
