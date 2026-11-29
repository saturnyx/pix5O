t = (t or 0) + 1
best = best or 0

local SIZE = 7

local FONT = {
  P = { "110", "101", "110", "100", "100" },
  O = { "111", "101", "101", "101", "111" },
}
local TITLE = "POP"
local TITLE_COLORS = { "Peach", "Orange", "Terracotta" }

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

local function level_of(s)
  return 1 + math.floor(s / 10)
end

local function new_game()
  targets = {}
  effects = {}
  score = 0
  lives = 3
  spawn_interval = 20
  spawn_clock = 20
  over_wait = 0
  msg = ""
  msg_timer = 0
  phase = "play"
end

local function target_at(r, c)
  for i, tg in ipairs(targets) do
    if tg.r == r and tg.c == c then
      return i
    end
  end
  return nil
end

local function add_effect(r, c, color)
  effects[#effects + 1] = { r = r, c = c, timer = 8, color = color }
end

local function lose_life(text)
  lives = lives - 1
  msg = text
  msg_timer = 40
  if lives <= 0 then
    best = math.max(best, score)
    phase = "over"
    over_wait = 30
  end
end

local function spawn_target()
  local level = level_of(score)
  local free = {}
  for r = 0, SIZE - 1 do
    for c = 0, SIZE - 1 do
      if not target_at(r, c) then
        free[#free + 1] = { r, c }
      end
    end
  end
  if #free == 0 then
    return
  end
  local p = free[math.random(1, #free)]
  local decoy = level >= 2 and math.random() < 0.2
  local life = decoy and 120 or math.max(35, 110 - score * 2)
  targets[#targets + 1] =
    { r = p[1], c = p[2], ttl = life, max = life, decoy = decoy }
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

local clicks = {}
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicks[#clicks + 1] = { row, col }
    end
  end
end
local clicked_any = #clicks > 0
local bar = interact.take_text()

if phase == "title" then
  if clicked_any or bar or any_key then
    new_game()
  end
elseif phase == "over" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif clicked_any or bar then
    new_game()
  end
else
  for _, click in ipairs(clicks) do
    if phase == "play" then
      local i = target_at(click[1], click[2])
      if i then
        local tg = targets[i]
        table.remove(targets, i)
        if tg.decoy then
          add_effect(tg.r, tg.c, "DustyRose")
          lose_life("Oops, a decoy!")
        else
          add_effect(tg.r, tg.c, "Cream")
          score = score + 1
          best = math.max(best, score)
          if score % 10 == 0 then
            msg = "Level " .. level_of(score) .. "!"
            msg_timer = 50
          end
        end
      end
    end
  end
end

if phase == "play" then
  local level = level_of(score)
  local max_active = math.min(1 + math.floor(score / 8), 4)
  spawn_clock = spawn_clock + 1
  if spawn_clock >= spawn_interval then
    spawn_clock = 0
    spawn_interval = math.max(18, 55 - level * 4) + math.random(0, 15)
    if #targets < max_active then
      spawn_target()
    end
  end

  for i = #targets, 1, -1 do
    local tg = targets[i]
    tg.ttl = tg.ttl - 1
    if tg.ttl <= 0 then
      table.remove(targets, i)
      if not tg.decoy and phase == "play" then
        add_effect(tg.r, tg.c, "Terracotta")
        lose_life("Missed one!")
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
  display.set_text("POP - click to start", "Midnight")
else
  display.clear()

  if msg_timer > 0 then
    msg_timer = msg_timer - 1
  end

  for i = #effects, 1, -1 do
    local e = effects[i]
    display.set_cell(e.r, e.c, e.color)
    e.timer = e.timer - 1
    if e.timer <= 0 then
      table.remove(effects, i)
    end
  end

  for _, tg in ipairs(targets) do
    local color
    if tg.decoy then
      color = "SlatePurple"
    else
      local frac = tg.ttl / tg.max
      if frac > 0.66 then
        color = "Peach"
      elseif frac > 0.33 then
        color = "Orange"
      else
        color = "Terracotta"
      end

      if tg.ttl < 15 and math.floor(tg.ttl / 4) % 2 == 0 then
        color = "Midnight"
      end
    end
    display.set_cell(tg.r, tg.c, color)
  end

  if phase == "over" then
    display.set_text(
      "Game over! Score " .. score .. ", best " .. best .. " - click to restart",
      "DustyRose"
    )
  elseif msg_timer > 0 then
    display.set_text(msg, "Terracotta")
  else
    display.set_text(
      "Score " .. score .. "  Lives " .. lives .. "  Lv " .. level_of(score),
      "Navy"
    )
  end
end
