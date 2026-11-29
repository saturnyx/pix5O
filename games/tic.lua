t = (t or 0) + 1
wins = wins or 0
draws = draws or 0
losses = losses or 0
smart = smart or 0.6

local SIZE = 7
local X, O = 1, 2
local LINES = {
  { 1, 2, 3 },
  { 4, 5, 6 },
  { 7, 8, 9 },
  { 1, 4, 7 },
  { 2, 5, 8 },
  { 3, 6, 9 },
  { 1, 5, 9 },
  { 3, 5, 7 },
}

local FONT = {
  T = { "111", "010", "010", "010", "010" },
  I = { "111", "010", "010", "010", "111" },
  C = { "011", "100", "100", "100", "011" },
}
local TITLE = "TIC"
local TITLE_COLORS = { "Orange", "Cream", "Orange" }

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

local function winner_of(b)
  for _, line in ipairs(LINES) do
    local a = b[line[1]]
    if a ~= 0 and a == b[line[2]] and a == b[line[3]] then
      return a, line
    end
  end
  return 0, nil
end

local function is_full(b)
  for i = 1, 9 do
    if b[i] == 0 then
      return false
    end
  end
  return true
end

local function minimax(b, turn, alpha, beta)
  local w = winner_of(b)
  if w == O then
    return 1
  elseif w == X then
    return -1
  end
  if is_full(b) then
    return 0
  end
  local best_v = (turn == O) and -2 or 2
  for i = 1, 9 do
    if b[i] == 0 then
      b[i] = turn
      local v = minimax(b, 3 - turn, alpha, beta)
      b[i] = 0
      if turn == O then
        best_v = math.max(best_v, v)
        alpha = math.max(alpha, best_v)
      else
        best_v = math.min(best_v, v)
        beta = math.min(beta, best_v)
      end
      if alpha >= beta then
        break
      end
    end
  end
  return best_v
end

local function empty_cells(b)
  local list = {}
  for i = 1, 9 do
    if b[i] == 0 then
      list[#list + 1] = i
    end
  end
  return list
end

local function choose_cpu_move()
  local empties = empty_cells(board)
  if #empties == 9 then
    local openers = { 5, 1, 3, 7, 9 }
    return openers[math.random(1, #openers)]
  end
  if math.random() > smart then
    return empties[math.random(1, #empties)]
  end
  local best_v, best_moves = -2, {}
  for _, i in ipairs(empties) do
    board[i] = O
    local v = minimax(board, X, -2, 2)
    board[i] = 0
    if v > best_v then
      best_v = v
      best_moves = { i }
    elseif v == best_v then
      best_moves[#best_moves + 1] = i
    end
  end
  return best_moves[math.random(1, #best_moves)]
end

local function start_round()
  board = {}
  for i = 1, 9 do
    board[i] = 0
  end
  win_line = nil
  result = nil
  result_wait = 0
  timer = 0
  if starter == O then
    phase = "ai"
    timer = 35
  else
    phase = "player"
  end
end

local function new_session()
  starter = X
  start_round()
end

local function check_end(who)
  local w, line = winner_of(board)
  if w ~= 0 then
    win_line = line
    result = (w == X) and "win" or "loss"
    if w == X then
      wins = wins + 1
      smart = math.min(0.95, smart + 0.1)
    else
      losses = losses + 1
      smart = math.max(0.3, smart - 0.1)
    end
  elseif is_full(board) then
    result = "draw"
    draws = draws + 1
  else
    return false
  end
  phase = "result"
  result_wait = 30
  starter = (starter == X) and O or X
  return true
end

if not phase then
  new_session()
  phase = "title"
end

local function bucket(v)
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
local click_idx = nil
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if not click_idx then
        click_idx = bucket(row) * 3 + bucket(col) + 1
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
  if click_idx and board[click_idx] == 0 then
    board[click_idx] = X
    if not check_end(X) then
      phase = "ai"
      timer = 35
    end
  end
elseif phase == "ai" then
  timer = timer - 1
  if timer <= 0 then
    board[choose_cpu_move()] = O
    if not check_end(O) then
      phase = "player"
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
  display.set_text("TIC - click to start", "Midnight")
else
  display.clear()

  for i = 1, 5 do
    display.set_cell(2, i, "Navy")
    display.set_cell(4, i, "Navy")
    display.set_cell(i, 2, "Navy")
    display.set_cell(i, 4, "Navy")
  end

  local blink = math.floor(t / 8) % 2 == 0
  for i = 1, 9 do
    if board[i] ~= 0 then
      local color = (board[i] == X) and "Orange" or "Cream"
      if win_line and blink then
        for _, j in ipairs(win_line) do
          if j == i then
            color = "Peach"
          end
        end
      end
      local r, c = math.floor((i - 1) / 3), (i - 1) % 3
      display.set_cell(1 + 2 * r, 1 + 2 * c, color)
    end
  end

  if phase == "ai" and math.floor(t / 10) % 2 == 0 then
    display.set_cell(0, 0, "SlatePurple")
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
  elseif phase == "ai" then
    display.set_text("CPU thinking...  " .. tally, "Navy")
  else
    display.set_text("Your move (X)  " .. tally, "Navy")
  end
end
