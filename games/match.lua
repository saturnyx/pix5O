t = (t or 0) + 1
best_turns = best_turns or nil

local SIZE = 7
local CARD_ROWS, CARD_COLS = 4, 3
local PAIR_COLORS =
  { "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach", "Cream" }
local WAVE = {
  "Navy",
  "SlatePurple",
  "DustyRose",
  "Terracotta",
  "Orange",
  "Peach",
  "Cream",
}

local FONT = {
  M = { "101", "111", "111", "101", "101" },
  A = { "010", "101", "111", "101", "101" },
  T = { "111", "010", "010", "010", "010" },
  C = { "011", "100", "100", "100", "011" },
  H = { "101", "101", "111", "101", "101" },
}
local TITLE = "MATCH"
local TITLE_COLORS =
  { "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach" }

if not strip then
  strip = {}
  local function blank()
    strip[#strip + 1] = {}
  end
  for _ = 1, SIZE do
    blank()
  end
  for i = 1, #TITLE do
    local glyph = FONT[TITLE:sub(i, i)]
    local color = TITLE_COLORS[(i - 1) % #TITLE_COLORS + 1]
    for col = 1, 3 do
      local column = {}
      for row = 1, 5 do
        if glyph[row]:sub(col, col) == "1" then
          column[row] = color
        end
      end
      strip[#strip + 1] = column
    end
    blank()
  end
  for _ = 1, SIZE - 1 do
    blank()
  end
end

local function new_game()
  local deck = {}
  for i = 1, #PAIR_COLORS do
    deck[#deck + 1] = i
    deck[#deck + 1] = i
  end
  for i = #deck, 2, -1 do
    local j = math.random(1, i)
    deck[i], deck[j] = deck[j], deck[i]
  end
  cards = deck
  face = {}
  for i = 1, #deck do
    face[i] = "up"
  end
  turns = 0
  matched = 0
  first, second = nil, nil
  timer = 120
  over_wait = 0
  phase = "peek"
end

if not phase then
  new_game()
  phase = "title"
end

local function col_bucket(v)
  if v < 2 then
    return 0
  elseif v < 4 then
    return 1
  end
  return 2
end

local any_key = false
for _, k in ipairs({ "w", "a", "s", "d" }) do
  if interact.take_key(k) then
    any_key = true
  end
end

local clicked_any = false
local click_card = nil
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if not click_card then
        click_card = math.floor(row / 2) * CARD_COLS + col_bucket(col) + 1
      end
    end
  end
end
local bar = interact.take_text()

if phase == "title" then
  if clicked_any or bar or any_key then
    new_game()
  end
elseif phase == "won" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif clicked_any or bar then
    new_game()
  end
elseif phase == "peek" then
  timer = timer - 1
  if timer <= 0 then
    for i = 1, #cards do
      face[i] = "down"
    end
    phase = "pick1"
  end
elseif phase == "pick1" then
  if click_card and face[click_card] == "down" then
    face[click_card] = "up"
    first = click_card
    phase = "pick2"
  end
elseif phase == "pick2" then
  if click_card and face[click_card] == "down" then
    face[click_card] = "up"
    second = click_card
    turns = turns + 1
    timer = 45
    phase = "check"
  end
elseif phase == "check" then
  timer = timer - 1
  if timer <= 0 then
    if cards[first] == cards[second] then
      face[first] = "gone"
      face[second] = "gone"
      matched = matched + 1
    else
      face[first] = "down"
      face[second] = "down"
    end
    first, second = nil, nil
    if matched == #PAIR_COLORS then
      if not best_turns or turns < best_turns then
        best_turns = turns
      end
      phase = "won"
      over_wait = 40
    else
      phase = "pick1"
    end
  end
end

if phase == "title" then
  local offset = math.floor(t / 5) % #strip
  for col = 0, SIZE - 1 do
    local column = strip[(offset + col) % #strip + 1]
    for row = 0, SIZE - 1 do
      display.set_cell(row, col, column[row] or "Midnight")
    end
  end
  display.set_text("MATCH - click to start", "Midnight")
elseif phase == "won" then
  for row = 0, SIZE - 1 do
    for col = 0, SIZE - 1 do
      local i = (row + col + math.floor(t / 3)) % #WAVE
      display.set_cell(row, col, WAVE[i + 1])
    end
  end
  display.set_text(
    "Cleared in "
      .. turns
      .. " turns! Best "
      .. best_turns
      .. " - click to replay",
    "Terracotta"
  )
else
  display.clear()

  for i = 1, #cards do
    local cr = math.floor((i - 1) / CARD_COLS)
    local cc = (i - 1) % CARD_COLS
    local color
    if face[i] == "up" then
      color = PAIR_COLORS[cards[i]]
    elseif face[i] == "down" then
      color = "Navy"
    end
    if color then
      display.set_cell(cr * 2, 1 + cc * 2, color)
    end
  end

  if phase == "peek" then
    display.set_text("Memorize the colors!", "Terracotta")
  elseif phase == "check" then
    if cards[first] == cards[second] then
      display.set_text("Match!", "Terracotta")
    else
      display.set_text("No match...", "SlatePurple")
    end
  else
    display.set_text(
      "Turns " .. turns .. "  Pairs " .. matched .. "/" .. #PAIR_COLORS,
      "Navy"
    )
  end
end
