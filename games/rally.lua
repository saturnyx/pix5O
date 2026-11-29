t = (t or 0) + 1
wins = wins or 0
losses = losses or 0

local SIZE = 7
local PADDLE = 3
local WIN_SCORE = 5

local FONT = {
  R = { "110", "101", "110", "101", "101" },
  A = { "010", "101", "111", "101", "101" },
  L = { "100", "100", "100", "100", "111" },
  Y = { "101", "101", "010", "010", "010" },
}
local TITLE = "RALLY"
local TITLE_COLORS =
  { "Peach", "Orange", "Terracotta", "DustyRose", "SlatePurple" }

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

local function serve(toward)
  ball = { 3, 3 }
  vel = { (math.random(0, 1) == 0) and -1 or 1, toward }
  step_clock = 0
  rally = 0
  phase = "serve"
  pause_timer = 45
end

local function new_game()
  pscore, cscore = 0, 0
  pp, ap = 2, 2
  ai_clock = 0
  over_wait = 0
  serve((math.random(0, 1) == 0) and -1 or 1)
end

local function point_scored(player_scored)
  if player_scored then
    pscore = pscore + 1
  else
    cscore = cscore + 1
  end
  if pscore >= WIN_SCORE or cscore >= WIN_SCORE then
    if pscore > cscore then
      wins = wins + 1
    else
      losses = losses + 1
    end
    phase = "over"
    over_wait = 30
  else
    serve(player_scored and 1 or -1)
  end
end

local function ball_interval()
  return math.max(5, 10 - math.floor(rally / 3))
end

local function ball_step()
  local r, c = ball[1], ball[2]
  local vr, vc = vel[1], vel[2]

  local nr = r + vr
  if nr < 0 or nr > SIZE - 1 then
    vr = -vr
    nr = r + vr
  end

  local nc = c + vc
  if nc <= 0 then
    if nr >= pp and nr <= pp + PADDLE - 1 then
      vc = 1
      nc = 1
      if nr == pp then
        vr = -1
      elseif nr == pp + PADDLE - 1 then
        vr = 1
      end
      rally = rally + 1
    else
      point_scored(false)
      return
    end
  elseif nc >= SIZE - 1 then
    if nr >= ap and nr <= ap + PADDLE - 1 then
      vc = -1
      nc = SIZE - 2
      if nr == ap then
        vr = -1
      elseif nr == ap + PADDLE - 1 then
        vr = 1
      end
      rally = rally + 1
    else
      point_scored(true)
      return
    end
  end

  ball = { nr, nc }
  vel = { vr, vc }
end

local function ai_step()
  if math.random() < 0.12 then
    return
  end
  local target = (vel[2] > 0) and ball[1] or 3
  local center = ap + 1
  if center < target then
    ap = ap + 1
  elseif center > target then
    ap = ap - 1
  end
  ap = clamp(ap, 0, SIZE - PADDLE)
end

if not phase then
  new_game()
  phase = "title"
end

local key_w = interact.take_key("w")
local key_s = interact.take_key("s")
local key_a = interact.take_key("a")
local key_d = interact.take_key("d")
local any_key = key_w or key_s or key_a or key_d

local clicked_any = false
local click_row = nil
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if not click_row then
        click_row = row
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
  if key_w then
    pp = pp - 1
  end
  if key_s then
    pp = pp + 1
  end
  if click_row then
    pp = click_row - 1
  end
  pp = clamp(pp, 0, SIZE - PADDLE)

  if phase == "serve" then
    pause_timer = pause_timer - 1
    if pause_timer <= 0 then
      phase = "play"
    end
  else
    step_clock = step_clock + 1
    if step_clock >= ball_interval() then
      step_clock = 0
      ball_step()
    end
    if phase == "play" then
      ai_clock = ai_clock + 1
      if ai_clock >= 8 then
        ai_clock = 0
        ai_step()
      end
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
  display.set_text("RALLY - W/S to start", "Midnight")
else
  display.clear()

  for row = 0, SIZE - 1, 2 do
    display.set_cell(row, 3, "Navy")
  end

  for i = 0, PADDLE - 1 do
    display.set_cell(pp + i, 0, "Peach")
    display.set_cell(ap + i, SIZE - 1, "DustyRose")
  end

  if not (phase == "serve" and math.floor(t / 8) % 2 == 1) then
    display.set_cell(ball[1], ball[2], "Cream")
  end

  if phase == "over" then
    if pscore > cscore then
      display.set_text(
        "You win " .. pscore .. "-" .. cscore .. "! - click to restart",
        "Terracotta"
      )
    else
      display.set_text(
        "CPU wins " .. cscore .. "-" .. pscore .. " - click to restart",
        "DustyRose"
      )
    end
  else
    display.set_text("You " .. pscore .. " - " .. cscore .. " CPU", "Navy")
  end
end
