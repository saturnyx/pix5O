t = (t or 0) + 1

local SIZE = 7
local PADDLE_W = 3
local PADDLE_ROW = 6
local BRICK_ROWS = 3

local BRICK_COLORS = { [0] = "Orange", [1] = "Terracotta", [2] = "DustyRose" }

local FONT = {
  B = { "110", "101", "110", "101", "110" },
  R = { "110", "101", "110", "101", "101" },
  I = { "111", "010", "010", "010", "111" },
  C = { "011", "100", "100", "100", "011" },
  K = { "101", "101", "110", "101", "101" },
  S = { "011", "100", "010", "001", "110" },
}
local TITLE = "BRICKS"
local TITLE_COLORS =
  { "Orange", "Terracotta", "Peach", "DustyRose", "Orange", "Cream" }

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

local function build_bricks()
  bricks = {}
  for r = 0, BRICK_ROWS - 1 do
    bricks[r] = {}
    for c = 0, SIZE - 1 do
      bricks[r][c] = true
    end
  end
  bricks_left = BRICK_ROWS * SIZE
  cleared = 0
end

local function reset_ball()
  ball = { PADDLE_ROW - 1, paddle_x + 1 }
  vel = { -1, (math.random(0, 1) == 0) and -1 or 1 }
  step_clock = 0
  state = "ready"
end

local function new_game()
  score = 0
  lives = 3
  level = 1
  paddle_x = 2
  paused = false
  msg = ""
  msg_timer = 0
  build_bricks()
  reset_ball()
end

if not state then
  new_game()
  state = "title"
end

local function step_interval()
  return math.max(4, 11 - (level - 1) - math.floor(cleared / 7))
end

local function lose_life()
  lives = lives - 1
  if lives <= 0 then
    state = "over"
  else
    reset_ball()
    msg = "Ouch! " .. lives .. (lives == 1 and " life left" or " lives left")
    msg_timer = 60
  end
end

local function do_step()
  local r, c = ball[1], ball[2]
  local dr, dc = vel[1], vel[2]

  local nc = c + dc
  if nc < 0 or nc > SIZE - 1 then
    dc = -dc
    nc = c + dc
  end

  local nr = r + dr
  if nr < 0 then
    dr = -dr
    nr = r + dr
  end

  if nr <= BRICK_ROWS - 1 and bricks[nr][nc] then
    bricks[nr][nc] = false
    bricks_left = bricks_left - 1
    score = score + 1
    cleared = cleared + 1
    dr = -dr
    nr = r
  end

  if nr >= PADDLE_ROW then
    if nc >= paddle_x and nc <= paddle_x + PADDLE_W - 1 then
      dr = -1
      nr = PADDLE_ROW - 1

      if nc == paddle_x then
        dc = -1
      elseif nc == paddle_x + PADDLE_W - 1 then
        dc = 1
      end
    else
      lose_life()
      return
    end
  end

  ball = { nr, nc }
  vel = { dr, dc }

  if bricks_left == 0 then
    level = level + 1
    build_bricks()
    reset_ball()
    msg = "Level " .. level .. "!"
    msg_timer = 90
  end
end

local keys = {}
for _, k in ipairs({ "w", "a", "s", "d" }) do
  keys[k] = interact.take_key(k)
end
local any_key = keys.w or keys.a or keys.s or keys.d

local clicked_any = false
local click_col = nil
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if row == PADDLE_ROW then
        click_col = col
      end
    end
  end
end
local bar = interact.take_text()

if state == "title" then
  if any_key or bar then
    state = "ready"
  end
elseif state == "over" then
  if clicked_any or bar then
    new_game()
  end
else
  if bar and state == "play" then
    paused = not paused
  end

  if not paused then
    if keys.a then
      paddle_x = clamp(paddle_x - 1, 0, SIZE - PADDLE_W)
    end
    if keys.d then
      paddle_x = clamp(paddle_x + 1, 0, SIZE - PADDLE_W)
    end
    if click_col then
      paddle_x = clamp(click_col - 1, 0, SIZE - PADDLE_W)
    end

    if state == "ready" then
      ball = { PADDLE_ROW - 1, paddle_x + 1 }
      if keys.w or keys.s or bar then
        state = "play"
      end
    end
  end
end

if state == "play" and not paused then
  step_clock = step_clock + 1
  if step_clock >= step_interval() then
    step_clock = 0
    do_step()
  end
end

if state == "title" then
  local offset = math.floor(t / 5) % #strip
  for col = 0, SIZE - 1 do
    local column = strip[(offset + col) % #strip + 1]
    for row = 0, SIZE - 1 do
      display.set_cell(row, col, column[row] or "Midnight")
    end
  end
  display.set_text("BRICKS - A/D to start", "Midnight")
else
  display.clear()

  for r = 0, BRICK_ROWS - 1 do
    for c = 0, SIZE - 1 do
      if bricks[r][c] then
        display.set_cell(r, c, BRICK_COLORS[r])
      end
    end
  end

  for c = paddle_x, paddle_x + PADDLE_W - 1 do
    display.set_cell(PADDLE_ROW, c, "SlatePurple")
  end

  if state ~= "over" then
    local blink = state == "ready" and math.floor(t / 10) % 2 == 1
    display.set_cell(ball[1], ball[2], blink and "Peach" or "Cream")
  end

  if msg_timer > 0 and not paused then
    msg_timer = msg_timer - 1
  end
  if state == "over" then
    display.set_text(
      "Game over! Score " .. score .. " - click to restart",
      "DustyRose"
    )
  elseif paused then
    display.set_text("Paused - click to resume", "Navy")
  elseif msg_timer > 0 then
    display.set_text(msg, "Terracotta")
  elseif state == "ready" then
    display.set_text("W to launch, A/D to move", "SlatePurple")
  else
    display.set_text(
      "Score " .. score .. "  Lives " .. lives .. "  Lv " .. level,
      "Navy"
    )
  end
end
