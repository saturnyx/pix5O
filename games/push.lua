t = (t or 0) + 1
best_level = best_level or 1

local SIZE = 7
local KEYS = { "w", "a", "s", "d" }
local KEY_DIRS = { w = { -1, 0 }, a = { 0, -1 }, s = { 1, 0 }, d = { 0, 1 } }
local WAVE = {
  "Navy",
  "SlatePurple",
  "DustyRose",
  "Terracotta",
  "Orange",
  "Peach",
  "Cream",
}

local LEVELS = {
  {
    "#######",
    "#     #",
    "#     #",
    "# @$. #",
    "#     #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#     #",
    "#.$ $.#",
    "#  @  #",
    "#     #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#.    #",
    "#     #",
    "#  $  #",
    "#  @  #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#     #",
    "# $@  #",
    "#  $  #",
    "#.  . #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#     #",
    "#.$.$.#",
    "#  @  #",
    "#  $  #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#     #",
    "# $#$ #",
    "#  @  #",
    "# .#. #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "##.   #",
    "#.  $ #",
    "##  $ #",
    "#.@ $ #",
    "#     #",
    "#######",
  },
  {
    "#######",
    "#@    #",
    "# # $ #",
    "# $   #",
    "##    #",
    "# ..$.#",
    "#######",
  },
  {
    "#######",
    "#     #",
    "# $#  #",
    "#@   $#",
    "#  ##.#",
    "# $ ..#",
    "#######",
  },
}

local FONT = {
  P = { "110", "101", "110", "100", "100" },
  U = { "101", "101", "101", "101", "111" },
  S = { "011", "100", "010", "001", "110" },
  H = { "101", "101", "111", "101", "101" },
}
local TITLE = "PUSH"
local TITLE_COLORS = { "Orange", "Peach", "Orange", "Peach" }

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

local function is_wall(r, c)
  if r < 0 or r > SIZE - 1 or c < 0 or c > SIZE - 1 then
    return true
  end
  return walls[r][c]
end

local function crate_at(r, c)
  for i, cr in ipairs(crates) do
    if cr[1] == r and cr[2] == c then
      return i
    end
  end
  return nil
end

local function is_solved()
  for _, cr in ipairs(crates) do
    if not targets[cr[1]][cr[2]] then
      return false
    end
  end
  return true
end

local function load_level(n)
  level = n
  walls, targets, crates = {}, {}, {}
  for r = 0, SIZE - 1 do
    walls[r], targets[r] = {}, {}
    local line = LEVELS[n][r + 1]
    for c = 0, SIZE - 1 do
      local ch = line:sub(c + 1, c + 1)
      walls[r][c] = (ch == "#")
      targets[r][c] = (ch == "." or ch == "*" or ch == "+")
      if ch == "$" or ch == "*" then
        crates[#crates + 1] = { r, c }
      end
      if ch == "@" or ch == "+" then
        pr, pc = r, c
      end
    end
  end
  undo = {}
  moves = 0
  over_wait = 0
  best_level = math.max(best_level, n)
  phase = "play"
end

local function snapshot()
  local copy = {}
  for i, cr in ipairs(crates) do
    copy[i] = { cr[1], cr[2] }
  end
  return { pr = pr, pc = pc, crates = copy, moves = moves }
end

local function undo_move()
  local s = table.remove(undo)
  if s then
    pr, pc, crates, moves = s.pr, s.pc, s.crates, s.moves
  end
end

local function move(dr, dc)
  local nr, nc = pr + dr, pc + dc
  if is_wall(nr, nc) then
    return
  end
  local ci = crate_at(nr, nc)
  local before = snapshot()
  if ci then
    local br, bc = nr + dr, nc + dc
    if is_wall(br, bc) or crate_at(br, bc) then
      return
    end
    crates[ci] = { br, bc }
  end
  undo[#undo + 1] = before
  if #undo > 300 then
    table.remove(undo, 1)
  end
  pr, pc = nr, nc
  moves = moves + 1
  if is_solved() then
    if level >= #LEVELS then
      phase = "done"
    else
      phase = "solved"
    end
    over_wait = 40
  end
end

if not phase then
  load_level(1)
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
    end
  end
end
local bar = interact.take_text()

if phase == "title" then
  if any_key or clicked_any or bar then
    load_level(1)
  end
elseif phase == "solved" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif any_key or clicked_any or bar then
    load_level(level + 1)
  end
elseif phase == "done" then
  if over_wait > 0 then
    over_wait = over_wait - 1
  elseif clicked_any or bar then
    load_level(1)
  end
else
  if bar then
    load_level(level)
  elseif dir then
    move(dir[1], dir[2])
  elseif clicked_any then
    undo_move()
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
  display.set_text("PUSH - WASD to start", "Midnight")
elseif phase == "solved" or phase == "done" then
  for row = 0, SIZE - 1 do
    for col = 0, SIZE - 1 do
      local i = (row + col + math.floor(t / 3)) % #WAVE
      display.set_cell(row, col, WAVE[i + 1])
    end
  end
  if phase == "done" then
    display.set_text(
      "All " .. #LEVELS .. " levels solved! - click to play again",
      "Terracotta"
    )
  else
    display.set_text(
      "Level " .. level .. " solved in " .. moves .. " moves - press a key",
      "Terracotta"
    )
  end
else
  display.clear()

  for r = 0, SIZE - 1 do
    for c = 0, SIZE - 1 do
      if walls[r][c] then
        display.set_cell(r, c, "SlatePurple")
      elseif targets[r][c] then
        display.set_cell(r, c, "DustyRose")
      end
    end
  end
  for _, cr in ipairs(crates) do
    display.set_cell(
      cr[1],
      cr[2],
      targets[cr[1]][cr[2]] and "Peach" or "Orange"
    )
  end
  display.set_cell(pr, pc, "Cream")

  display.set_text(
    "Lv " .. level .. "/" .. #LEVELS .. "  Moves " .. moves,
    "Navy"
  )
end
