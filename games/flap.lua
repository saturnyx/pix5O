t = (t or 0) + 1
best = best or 0

local SIZE = 7
local BIRD_COL = 1
local GAP = 3
local GRAVITY = 20
local FLAP_LIFT = 2

local FONT = {
  F = { "111", "100", "110", "100", "100" },
  L = { "100", "100", "100", "100", "111" },
  A = { "010", "101", "111", "101", "101" },
  P = { "110", "101", "110", "100", "100" },
}
local TITLE = "FLAP"
local TITLE_COLORS = { "Orange", "Terracotta", "Peach", "DustyRose" }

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
  br = 3
  fall_clock = 0
  scroll_clock = 0
  flap_timer = 0
  pipes = {}
  last_gap = 2
  score = 0
  over_wait = 0
  phase = "ready"
end

local function spawn_pipe()
  local g = clamp(last_gap + math.random(-2, 2), 0, SIZE - GAP)
  last_gap = g
  pipes[#pipes + 1] = { col = SIZE, gap = g, scored = false }
end

local function scroll_interval()
  return math.max(10, 24 - math.floor(score / 2))
end

local function die()
  best = math.max(best, score)
  phase = "over"
  over_wait = 40
end

local function scroll_step()
  if #pipes == 0 or pipes[#pipes].col <= SIZE - 4 then
    spawn_pipe()
  end
  for i = #pipes, 1, -1 do
    local p = pipes[i]
    p.col = p.col - 1
    if p.col < BIRD_COL and not p.scored then
      p.scored = true
      score = score + 1
      best = math.max(best, score)
    end
    if p.col < 0 then
      table.remove(pipes, i)
    end
  end
end

local function crashed()
  if br > SIZE - 1 then
    return true
  end
  for _, p in ipairs(pipes) do
    if p.col == BIRD_COL and (br < p.gap or br >= p.gap + GAP) then
      return true
    end
  end
  return false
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
    phase = "play"
    br = math.max(0, br - FLAP_LIFT)
    fall_clock = 0
    flap_timer = 8
  end
end

if phase == "play" then
  fall_clock = fall_clock + 1
  if fall_clock >= GRAVITY then
    fall_clock = 0
    br = br + 1
  end

  scroll_clock = scroll_clock + 1
  if scroll_clock >= scroll_interval() then
    scroll_clock = 0
    scroll_step()
  end

  if crashed() then
    die()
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
  display.set_text("FLAP - press any key", "Midnight")
else
  display.clear()

  if flap_timer > 0 then
    flap_timer = flap_timer - 1
  end

  for _, p in ipairs(pipes) do
    if p.col >= 0 and p.col < SIZE then
      for row = 0, SIZE - 1 do
        if row < p.gap or row >= p.gap + GAP then
          local capped = (row == p.gap - 1) or (row == p.gap + GAP)
          display.set_cell(row, p.col, capped and "Orange" or "Terracotta")
        end
      end
    end
  end

  local bird_row = clamp(br, 0, SIZE - 1)
  if phase == "ready" and math.floor(t / 20) % 2 == 1 then
    bird_row = clamp(br - 1, 0, SIZE - 1)
  end
  local bird_color = (flap_timer > 0) and "Cream" or "Peach"
  if phase == "over" and math.floor(t / 6) % 2 == 1 then
    bird_color = "DustyRose"
  end
  display.set_cell(bird_row, BIRD_COL, bird_color)

  if phase == "over" then
    display.set_text(
      "Game over! Score " .. score .. ", best " .. best .. " - click to restart",
      "DustyRose"
    )
  elseif phase == "ready" then
    display.set_text("Press any key to flap", "SlatePurple")
  else
    display.set_text("Score " .. score, "Navy")
  end
end
