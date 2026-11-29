t = (t or 0) + 1
best = best or 0

local SIZE = 7
local MAX_WIDTH = 4
local MOVER_ROW = 1
local FLOOR_COLORS =
  { "Navy", "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach" }

local FONT = {
  S = { "011", "100", "010", "001", "110" },
  T = { "111", "010", "010", "010", "010" },
  A = { "010", "101", "111", "101", "101" },
  C = { "011", "100", "100", "100", "011" },
  K = { "101", "101", "110", "101", "101" },
}
local TITLE = "STACK"
local TITLE_COLORS =
  { "Navy", "SlatePurple", "DustyRose", "Terracotta", "Orange" }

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

local function new_game()
  tower = { { 1, MAX_WIDTH } }
  cw = MAX_WIDTH
  cx = 0
  cdir = 1
  clock = 0
  score = 0
  streak = 0
  flash = 0
  msg = ""
  msg_timer = 0
  over_wait = 0
  phase = "play"
end

local function interval()
  return math.max(3, 10 - math.floor(score / 3))
end

local function drop()
  local top = tower[#tower]
  local lo = math.max(top[1], cx)
  local hi = math.min(top[1] + top[2] - 1, cx + cw - 1)

  if hi < lo then
    best = math.max(best, score)
    phase = "over"
    over_wait = 30
    return
  end

  local nw = hi - lo + 1
  local perfect = (nw == cw)
  tower[#tower + 1] = { lo, nw }
  score = score + (perfect and 2 or 1)
  best = math.max(best, score)
  cw = nw
  flash = 10

  if perfect then
    streak = streak + 1
    msg = "Perfect!"
    msg_timer = 40
    if streak >= 3 and cw < MAX_WIDTH then
      cw = cw + 1
      streak = 0
      msg = "Perfect! Block widened"
      msg_timer = 60
    end
  else
    streak = 0
  end

  cdir = -cdir
  cx = (cdir > 0) and 0 or (SIZE - cw)
  clock = 0
end

if not phase then
  new_game()
  phase = "title"
end

local any_key = false
for _, k in ipairs({ "w", "a", "s", "d" }) do
  if interact.take_key(k) then
    any_key = true
  end
end
local clicked_any = false
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
    end
  end
end
local bar = interact.take_text()
local pressed = any_key or clicked_any or bar

if phase == "title" then
  if pressed then
    new_game()
  end
elseif phase == "over" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif pressed then
    new_game()
  end
else
  if pressed then
    drop()
  end
end

if phase == "play" then
  clock = clock + 1
  if clock >= interval() then
    clock = 0
    cx = cx + cdir
    if cx <= 0 then
      cx = 0
      cdir = 1
    elseif cx >= SIZE - cw then
      cx = SIZE - cw
      cdir = -1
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
  display.set_text("STACK - press any key", "Midnight")
else
  display.clear()

  if flash > 0 then
    flash = flash - 1
  end
  if msg_timer > 0 then
    msg_timer = msg_timer - 1
  end

  for i = 0, 4 do
    local idx = #tower - i
    if idx >= 1 then
      local floor = tower[idx]
      local color = FLOOR_COLORS[idx % #FLOOR_COLORS + 1]
      if i == 0 and flash > 0 then
        color = "Cream"
      end
      for col = floor[1], floor[1] + floor[2] - 1 do
        display.set_cell(2 + i, col, color)
      end
    end
  end

  local mover_color = "Cream"
  if phase == "over" then
    mover_color = (math.floor(t / 6) % 2 == 0) and "DustyRose" or "Midnight"
  end
  for col = cx, cx + cw - 1 do
    display.set_cell(MOVER_ROW, col, mover_color)
  end

  if phase == "over" then
    display.set_text(
      "Game over! Score " .. score .. ", best " .. best .. " - click to restart",
      "DustyRose"
    )
  elseif msg_timer > 0 then
    display.set_text(msg, "Terracotta")
  else
    display.set_text("Score " .. score .. "  Floors " .. (#tower - 1), "Navy")
  end
end
