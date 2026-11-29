t = (t or 0) + 1
wins = wins or 0
draws = draws or 0
losses = losses or 0
depth = depth or 3

local ROWS, COLS = 6, 7
local SIZE = 7
local ORDER = { 3, 2, 4, 1, 5, 0, 6 }

local FONT = {
  F = { "111", "100", "110", "100", "100" },
  O = { "111", "101", "101", "101", "111" },
  U = { "101", "101", "101", "101", "111" },
  R = { "110", "101", "110", "101", "101" },
}
local TITLE = "FOUR"
local TITLE_COLORS = { "Orange", "Cream", "Orange", "Cream" }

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
  for r = 0, ROWS - 1 do
    b[r] = {}
    for c = 0, COLS - 1 do
      b[r][c] = 0
    end
  end
  return b
end

local function lowest(b, c)
  for r = ROWS - 1, 0, -1 do
    if b[r][c] == 0 then
      return r
    end
  end
  return nil
end

local DIRS4 = { { 0, 1 }, { 1, 0 }, { 1, 1 }, { 1, -1 } }

local function line_from(b, r, c, who)
  for _, d in ipairs(DIRS4) do
    local cells = { { r, c } }
    for sign = -1, 1, 2 do
      local rr, cc = r + sign * d[1], c + sign * d[2]
      while
        rr >= 0
        and rr < ROWS
        and cc >= 0
        and cc < COLS
        and b[rr][cc] == who
      do
        cells[#cells + 1] = { rr, cc }
        rr, cc = rr + sign * d[1], cc + sign * d[2]
      end
    end
    if #cells >= 4 then
      return cells
    end
  end
  return nil
end

local function is_full(b)
  for c = 0, COLS - 1 do
    if b[0][c] == 0 then
      return false
    end
  end
  return true
end

local WINDOWS = {}
for r = 0, ROWS - 1 do
  for c = 0, COLS - 1 do
    for _, d in ipairs(DIRS4) do
      local er, ec = r + 3 * d[1], c + 3 * d[2]
      if er >= 0 and er < ROWS and ec >= 0 and ec < COLS then
        local w = {}
        for k = 0, 3 do
          w[#w + 1] = { r + k * d[1], c + k * d[2] }
        end
        WINDOWS[#WINDOWS + 1] = w
      end
    end
  end
end

local function evaluate(b, who)
  local other = 3 - who
  local score = 0
  for r = 0, ROWS - 1 do
    if b[r][3] == who then
      score = score + 3
    elseif b[r][3] == other then
      score = score - 3
    end
  end
  for _, w in ipairs(WINDOWS) do
    local mine, theirs = 0, 0
    for k = 1, 4 do
      local v = b[w[k][1]][w[k][2]]
      if v == who then
        mine = mine + 1
      elseif v == other then
        theirs = theirs + 1
      end
    end
    if theirs == 0 then
      if mine == 3 then
        score = score + 6
      elseif mine == 2 then
        score = score + 2
      end
    elseif mine == 0 then
      if theirs == 3 then
        score = score - 8
      elseif theirs == 2 then
        score = score - 2
      end
    end
  end
  return score
end

local function search(b, d, alpha, beta, who, lr, lc, lwho)
  if lr and line_from(b, lr, lc, lwho) then
    return -(1000 + d)
  end
  if is_full(b) then
    return 0
  end
  if d == 0 then
    return evaluate(b, who)
  end
  local best_v = -100000
  for _, c in ipairs(ORDER) do
    local r = lowest(b, c)
    if r then
      b[r][c] = who
      local v = -search(b, d - 1, -beta, -alpha, 3 - who, r, c, who)
      b[r][c] = 0
      if v > best_v then
        best_v = v
      end
      if best_v > alpha then
        alpha = best_v
      end
      if alpha >= beta then
        break
      end
    end
  end
  return best_v
end

local function choose_cpu_column()
  local legal = {}
  for _, c in ipairs(ORDER) do
    if lowest(board, c) then
      legal[#legal + 1] = c
    end
  end
  if math.random() < 0.08 then
    return legal[math.random(1, #legal)]
  end
  local best_v, best_cols = -100000, {}
  for _, c in ipairs(legal) do
    local r = lowest(board, c)
    board[r][c] = 2
    local v = -search(board, depth - 1, -100000, 100000, 1, r, c, 2)
    board[r][c] = 0
    if v > best_v then
      best_v = v
      best_cols = { c }
    elseif v == best_v then
      best_cols[#best_cols + 1] = c
    end
  end
  return best_cols[math.random(1, #best_cols)]
end

local function start_drop(c, who)
  local r = lowest(board, c)
  fall = { c = c, row = -1, target = r, who = who, clock = 0 }
  phase = "drop"
end

local function start_round()
  board = empty_board()
  fall = nil
  win_cells = nil
  result = nil
  result_wait = 0
  sel = 3
  timer = 0
  if starter == 2 then
    phase = "ai"
    timer = 30
  else
    phase = "player"
  end
end

local function new_session()
  starter = 1
  start_round()
end

local function finish_drop()
  local f = fall
  board[f.target][f.c] = f.who
  fall = nil
  local cells = line_from(board, f.target, f.c, f.who)
  if cells then
    win_cells = cells
    if f.who == 1 then
      result = "win"
      wins = wins + 1
      depth = math.min(5, depth + 1)
    else
      result = "loss"
      losses = losses + 1
      depth = math.max(2, depth - 1)
    end
  elseif is_full(board) then
    result = "draw"
    draws = draws + 1
  end
  if result then
    phase = "result"
    result_wait = 30
    starter = (starter == 1) and 2 or 1
  elseif f.who == 1 then
    phase = "ai"
    timer = 30
  else
    phase = "player"
  end
end

if not phase then
  new_session()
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
  if clicked_any or bar or any_key then
    new_session()
  end
elseif phase == "result" then
  if result_wait > 0 then
    result_wait = result_wait - 1
  elseif clicked_any or bar then
    start_round()
  end
elseif phase == "player" then
  if key_a then
    sel = clamp(sel - 1, 0, COLS - 1)
  end
  if key_d then
    sel = clamp(sel + 1, 0, COLS - 1)
  end
  local drop_col = nil
  if click_col then
    sel = click_col
    drop_col = click_col
  elseif key_w or key_s then
    drop_col = sel
  end
  if drop_col and lowest(board, drop_col) then
    start_drop(drop_col, 1)
  end
elseif phase == "ai" then
  timer = timer - 1
  if timer <= 0 then
    start_drop(choose_cpu_column(), 2)
  end
elseif phase == "drop" then
  fall.clock = fall.clock + 1
  if fall.clock >= 3 then
    fall.clock = 0
    fall.row = fall.row + 1
    if fall.row >= fall.target then
      fall.row = fall.target
      finish_drop()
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
  display.set_text("FOUR - click to start", "Midnight")
else
  display.clear()

  local blink = math.floor(t / 8) % 2 == 0
  for r = 0, ROWS - 1 do
    for c = 0, COLS - 1 do
      local color = "Navy"
      if board[r][c] == 1 then
        color = "Orange"
      elseif board[r][c] == 2 then
        color = "Cream"
      end
      if win_cells and blink then
        for _, w in ipairs(win_cells) do
          if w[1] == r and w[2] == c then
            color = "Peach"
          end
        end
      end
      display.set_cell(r + 1, c, color)
    end
  end

  if fall and fall.row < fall.target then
    display.set_cell(
      fall.row + 1,
      fall.c,
      (fall.who == 1) and "Orange" or "Cream"
    )
  end

  if phase == "player" then
    display.set_cell(0, sel, "Peach")
  end

  local tally = wins .. "-" .. draws .. "-" .. losses
  if phase == "result" then
    if result == "win" then
      display.set_text(
        "You win! (" .. tally .. ") - click for next",
        "Terracotta"
      )
    elseif result == "loss" then
      display.set_text(
        "CPU wins (" .. tally .. ") - click for next",
        "DustyRose"
      )
    else
      display.set_text("Draw (" .. tally .. ") - click for next", "SlatePurple")
    end
  elseif phase == "ai" or (phase == "drop" and fall and fall.who == 2) then
    display.set_text("CPU thinking...  " .. tally, "Navy")
  else
    display.set_text("Your move  " .. tally, "Navy")
  end
end
