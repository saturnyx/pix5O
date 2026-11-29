t = (t or 0) + 1
best = best or 0

local SIZE = 7

local PIECES = {
  {
    name = "Bar3",
    color = "SlatePurple",
    rots = {
      { { 0, 0 }, { 0, 1 }, { 0, 2 } },
      { { 0, 0 }, { 1, 0 }, { 2, 0 } },
    },
  },
  {
    name = "Corner",
    color = "DustyRose",
    rots = {
      { { 0, 0 }, { 1, 0 }, { 1, 1 } },
      { { 0, 0 }, { 0, 1 }, { 1, 0 } },
      { { 0, 0 }, { 0, 1 }, { 1, 1 } },
      { { 0, 1 }, { 1, 0 }, { 1, 1 } },
    },
  },
  {
    name = "Square",
    color = "Orange",
    rots = {
      { { 0, 0 }, { 0, 1 }, { 1, 0 }, { 1, 1 } },
    },
  },
  {
    name = "T",
    color = "Peach",
    rots = {
      { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 1, 1 } },
      { { 0, 1 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },
      { { 0, 1 }, { 1, 0 }, { 1, 1 }, { 1, 2 } },
      { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 0 } },
    },
  },
  {
    name = "Bar2",
    color = "Cream",
    rots = {
      { { 0, 0 }, { 0, 1 } },
      { { 0, 0 }, { 1, 0 } },
    },
  },
}

local FONT = {
  B = { "110", "101", "110", "101", "110" },
  L = { "100", "100", "100", "100", "111" },
  O = { "111", "101", "101", "101", "111" },
  X = { "101", "101", "010", "101", "101" },
}
local TITLE = "BLOX"
local TITLE_COLORS = { "SlatePurple", "DustyRose", "Orange", "Peach" }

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

local function clamp(v, lo, hi)
  return math.max(lo, math.min(hi, v))
end

local function empty_board()
  local b = {}
  for r = 0, SIZE - 1 do
    b[r] = {}
    for c = 0, SIZE - 1 do
      b[r][c] = 0
    end
  end
  return b
end

local function fits(p, rt, r, c)
  for _, cell in ipairs(PIECES[p].rots[rt]) do
    local rr, cc = r + cell[1], c + cell[2]
    if cc < 0 or cc > SIZE - 1 or rr > SIZE - 1 then
      return false
    end
    if rr >= 0 and board[rr][cc] ~= 0 then
      return false
    end
  end
  return true
end

local function interval()
  return math.max(8, 32 - lines * 2)
end

local function spawn()
  cur = nxt
  nxt = math.random(1, #PIECES)
  rot = 1
  pr, pc = 0, 2
  fall_clock = 0
  if not fits(cur, rot, pr, pc) then
    best = math.max(best, lines)
    phase = "over"
    over_wait = 30
  end
end

local function new_game()
  board = empty_board()
  lines = 0
  nxt = math.random(1, #PIECES)
  paused = false
  over_wait = 0
  flash = 0
  phase = "play"
  spawn()
end

local function lock_piece()
  local color = PIECES[cur].color
  for _, cell in ipairs(PIECES[cur].rots[rot]) do
    local rr, cc = pr + cell[1], pc + cell[2]
    if rr >= 0 then
      board[rr][cc] = color
    end
  end

  local kept = {}
  local cleared = 0
  for r = 0, SIZE - 1 do
    local full = true
    for c = 0, SIZE - 1 do
      if board[r][c] == 0 then
        full = false
      end
    end
    if full then
      cleared = cleared + 1
    else
      kept[#kept + 1] = board[r]
    end
  end
  if cleared > 0 then
    local nb = {}
    for i = 1, cleared do
      local row = {}
      for c = 0, SIZE - 1 do
        row[c] = 0
      end
      nb[i - 1] = row
    end
    for i, row in ipairs(kept) do
      nb[cleared + i - 1] = row
    end
    board = nb
    lines = lines + cleared
    best = math.max(best, lines)
    flash = 20
  end

  if phase == "play" then
    spawn()
  end
end

local function step_down()
  if fits(cur, rot, pr + 1, pc) then
    pr = pr + 1
    fall_clock = 0
  else
    lock_piece()
  end
end

local function hard_drop()
  while fits(cur, rot, pr + 1, pc) do
    pr = pr + 1
  end
  lock_piece()
end

local function rotate()
  local nr = rot % #PIECES[cur].rots + 1
  for _, kick in ipairs({ 0, -1, 1, -2, 2 }) do
    if fits(cur, nr, pr, pc + kick) then
      rot = nr
      pc = pc + kick
      return
    end
  end
end

local function landing_row()
  local r = pr
  while fits(cur, rot, r + 1, pc) do
    r = r + 1
  end
  return r
end

if not phase then
  new_game()
  phase = "title"
end

local key_a = interact.take_key("a")
local key_d = interact.take_key("d")
local key_w = interact.take_key("w")
local key_s = interact.take_key("s")
local any_key = key_a or key_d or key_w or key_s

local clicked_any = false
local click_col = nil
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if not click_col then
        click_col = col
      end
    end
  end
end
local bar = interact.take_text()

if phase == "title" then
  if any_key or clicked_any or bar then
    new_game()
  end
elseif phase == "over" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif clicked_any or bar then
    new_game()
  end
else
  if bar then
    paused = not paused
  end

  if not paused then
    if key_a and fits(cur, rot, pr, pc - 1) then
      pc = pc - 1
    end
    if key_d and fits(cur, rot, pr, pc + 1) then
      pc = pc + 1
    end
    if key_w then
      rotate()
    end
    if key_s then
      step_down()
    end
    if click_col and phase == "play" then
      local target = clamp(click_col - 1, 0, SIZE - 1)
      while pc ~= target do
        local step = (target > pc) and 1 or -1
        if fits(cur, rot, pr, pc + step) then
          pc = pc + step
        else
          break
        end
      end
      hard_drop()
    end
  end
end

if phase == "play" and not paused then
  fall_clock = fall_clock + 1
  if fall_clock >= interval() then
    fall_clock = 0
    step_down()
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
  display.set_text("BLOX - A/D to start", "Midnight")
else
  display.clear()

  if flash > 0 then
    flash = flash - 1
  end

  for r = 0, SIZE - 1 do
    for c = 0, SIZE - 1 do
      if board[r][c] ~= 0 then
        display.set_cell(r, c, board[r][c])
      end
    end
  end

  if phase == "play" then
    local lr = landing_row()
    if lr ~= pr then
      for _, cell in ipairs(PIECES[cur].rots[rot]) do
        local rr, cc = lr + cell[1], pc + cell[2]
        if rr >= 0 and board[rr][cc] == 0 then
          display.set_cell(rr, cc, "Navy")
        end
      end
    end
    for _, cell in ipairs(PIECES[cur].rots[rot]) do
      local rr, cc = pr + cell[1], pc + cell[2]
      if rr >= 0 then
        display.set_cell(rr, cc, PIECES[cur].color)
      end
    end
  end

  if phase == "over" then
    display.set_text(
      "Game over! Lines " .. lines .. ", best " .. best .. " - click to restart",
      "DustyRose"
    )
  elseif paused then
    display.set_text("Paused - click to resume", "Navy")
  elseif flash > 0 then
    display.set_text("Line! " .. lines, "Terracotta")
  else
    display.set_text("Lines " .. lines .. "  Next " .. PIECES[nxt].name, "Navy")
  end
end
