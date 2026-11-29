t = (t or 0) + 1
wins = wins or 0
losses = losses or 0

local SIZE = 7
local WIN_ROUNDS = 3
local KEY_DIRS = { w = { -1, 0 }, a = { 0, -1 }, s = { 1, 0 }, d = { 0, 1 } }
local KEYS = { "w", "a", "s", "d" }

local FONT = {
  C = { "011", "100", "100", "100", "011" },
  Y = { "101", "101", "010", "010", "010" },
  L = { "100", "100", "100", "100", "111" },
  E = { "111", "100", "110", "100", "111" },
}
local TITLE = "CYCLE"
local TITLE_COLORS = { "Orange", "Peach", "Cream", "DustyRose", "SlatePurple" }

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

local function empty_grid()
  local g = {}
  for r = 0, SIZE - 1 do
    g[r] = {}
    for c = 0, SIZE - 1 do
      g[r][c] = 0
    end
  end
  return g
end

local function blocked(r, c)
  return r < 0 or r > SIZE - 1 or c < 0 or c > SIZE - 1 or occ[r][c] ~= 0
end

local function distances(sr, sc)
  local dist = { [sr * SIZE + sc] = 0 }
  local queue = { { sr, sc } }
  local head = 1
  while head <= #queue do
    local cell = queue[head]
    head = head + 1
    local steps = dist[cell[1] * SIZE + cell[2]]
    for _, d in pairs(KEY_DIRS) do
      local nr, nc = cell[1] + d[1], cell[2] + d[2]
      if not blocked(nr, nc) and dist[nr * SIZE + nc] == nil then
        dist[nr * SIZE + nc] = steps + 1
        queue[#queue + 1] = { nr, nc }
      end
    end
  end
  return dist
end

local function territory(ar, ac)
  local mine = distances(ar, ac)
  local yours = distances(p[1], p[2])
  local score = 0
  for r = 0, SIZE - 1 do
    for c = 0, SIZE - 1 do
      local k = r * SIZE + c
      if occ[r][c] == 0 then
        local da, dp = mine[k], yours[k]
        if da and (not dp or da < dp) then
          score = score + 1
        elseif dp and (not da or dp < da) then
          score = score - 1
        end
      end
    end
  end
  return score
end

local function ai_choose()
  local options = {
    { adir[1], adir[2] },
    { -adir[2], adir[1] },
    { adir[2], -adir[1] },
  }
  local safe = {}
  for i, d in ipairs(options) do
    local nr, nc = a[1] + d[1], a[2] + d[2]
    if not blocked(nr, nc) then
      occ[nr][nc] = 2
      local score = territory(nr, nc)
      occ[nr][nc] = 0

      safe[#safe + 1] = { dir = d, score = score + ((i == 1) and 0.5 or 0) }
    end
  end
  if #safe == 0 then
    return adir
  end
  if #safe > 1 and math.random() < 0.08 then
    return safe[math.random(1, #safe)].dir
  end
  local pick = safe[1]
  for _, s in ipairs(safe) do
    if s.score > pick.score then
      pick = s
    end
  end
  return pick.dir
end

local function new_round()
  occ = empty_grid()
  p = { 3, 1 }
  pdir = { 0, 1 }
  a = { 3, 5 }
  adir = { 0, -1 }
  occ[p[1]][p[2]] = 1
  occ[a[1]][a[2]] = 2
  want = pdir
  clock = 0
  crashed_p, crashed_a = false, false
  pause_timer = 45
  phase = "ready"
end

local function new_match()
  pscore, cscore = 0, 0
  over_wait = 0
  new_round()
end

local function step_interval()
  return math.max(6, 11 - (pscore + cscore))
end

local function do_step()
  pdir = want
  adir = ai_choose()
  local np = { p[1] + pdir[1], p[2] + pdir[2] }
  local na = { a[1] + adir[1], a[2] + adir[2] }

  crashed_p = blocked(np[1], np[2])
  crashed_a = blocked(na[1], na[2])
  if np[1] == na[1] and np[2] == na[2] then
    crashed_p, crashed_a = true, true
  end

  if not crashed_p then
    if np[1] >= 0 and np[1] < SIZE and np[2] >= 0 and np[2] < SIZE then
      occ[np[1]][np[2]] = 1
    end
    p = np
  end
  if not crashed_a then
    if na[1] >= 0 and na[1] < SIZE and na[2] >= 0 and na[2] < SIZE then
      occ[na[1]][na[2]] = 2
    end
    a = na
  end

  if crashed_p or crashed_a then
    if crashed_a and not crashed_p then
      pscore = pscore + 1
      round_msg = "You win the round!"
    elseif crashed_p and not crashed_a then
      cscore = cscore + 1
      round_msg = "CPU wins the round"
    else
      round_msg = "Both crashed - draw"
    end
    if pscore >= WIN_ROUNDS or cscore >= WIN_ROUNDS then
      if pscore > cscore then
        wins = wins + 1
      else
        losses = losses + 1
      end
      phase = "over"
      over_wait = 40
    else
      phase = "round"
      pause_timer = 70
    end
  end
end

if not phase then
  new_match()
  phase = "title"
end

local dir = nil
local any_key = false
for _, k in ipairs(KEYS) do
  if interact.take_key(k) then
    any_key = true
    if not dir then
      dir = KEY_DIRS[k]
    end
  end
end

local clicked_any = false
for row = 0, SIZE - 1 do
  for col = 0, SIZE - 1 do
    if interact.take_cell(row, col) then
      clicked_any = true
      if not dir then
        local dr, dc = row - p[1], col - p[2]
        if math.abs(dr) >= math.abs(dc) then
          if dr ~= 0 then
            dir = { dr < 0 and -1 or 1, 0 }
          end
        else
          dir = { 0, dc < 0 and -1 or 1 }
        end
      end
    end
  end
end
local bar = interact.take_text()

if phase == "title" then
  if any_key or clicked_any or bar then
    new_match()
  end
elseif phase == "over" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif clicked_any or bar then
    new_match()
  end
elseif phase == "round" then
  pause_timer = pause_timer - 1
  if pause_timer <= 0 then
    new_round()
  end
else
  if dir and (dir[1] ~= -pdir[1] or dir[2] ~= -pdir[2]) then
    want = dir
  end

  if phase == "ready" then
    pause_timer = pause_timer - 1
    if pause_timer <= 0 then
      phase = "play"
    end
  else
    clock = clock + 1
    if clock >= step_interval() then
      clock = 0
      do_step()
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
  display.set_text("CYCLE - WASD to start", "Midnight")
else
  display.clear()

  for r = 0, SIZE - 1 do
    for c = 0, SIZE - 1 do
      if occ[r][c] == 1 then
        display.set_cell(r, c, "Orange")
      elseif occ[r][c] == 2 then
        display.set_cell(r, c, "SlatePurple")
      end
    end
  end

  local blink = math.floor(t / 6) % 2 == 0
  display.set_cell(
    p[1],
    p[2],
    (crashed_p and not blink) and "Terracotta" or "Cream"
  )
  display.set_cell(
    a[1],
    a[2],
    (crashed_a and not blink) and "Terracotta" or "DustyRose"
  )

  if phase == "over" then
    if pscore > cscore then
      display.set_text(
        "You win the match "
          .. pscore
          .. "-"
          .. cscore
          .. "! - click to restart",
        "Terracotta"
      )
    else
      display.set_text(
        "CPU wins the match "
          .. cscore
          .. "-"
          .. pscore
          .. " - click to restart",
        "DustyRose"
      )
    end
  elseif phase == "round" then
    display.set_text(round_msg, "Terracotta")
  elseif phase == "ready" then
    display.set_text(
      "Get ready!  You " .. pscore .. " - " .. cscore .. " CPU",
      "SlatePurple"
    )
  else
    display.set_text("You " .. pscore .. " - " .. cscore .. " CPU", "Navy")
  end
end
