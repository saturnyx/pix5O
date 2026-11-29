t = (t or 0) + 1
flash = flash or 0

local GRADIENT = {
  "Navy",
  "SlatePurple",
  "DustyRose",
  "Terracotta",
  "Orange",
  "Peach",
  "Cream",
}

local WAVE = {
  "Navy",
  "SlatePurple",
  "DustyRose",
  "Terracotta",
  "Orange",
  "Peach",
  "Cream",
  "Midnight",
}
local DIRECTIONS = { w = { -1, 0 }, a = { 0, -1 }, s = { 1, 0 }, d = { 0, 1 } }

local function new_game()
  snake = { { 3, 3 }, { 4, 3 }, { 5, 3 } }
  dir = { 0, 1 }
  want_dir = { 0, 1 }
  food = { 5, 5 }
  score = 0
  move_clock = 0
  paused = false
  alive = true
  started = false
  flash = 0
end

if not snake then
  new_game()
end

for key, d in pairs(DIRECTIONS) do
  if interact.take_key(key) then
    started = true
    if d[1] ~= -dir[1] or d[2] ~= -dir[2] then
      want_dir = d
    end
  end
end

for row = 0, 6 do
  for col = 0, 6 do
    if interact.take_cell(row, col) and not alive then
      new_game()
    end
  end
end

if interact.take_text() then
  if not alive then
    new_game()
  elseif not started then
    started = true
  else
    paused = not paused
  end
end

local function occupied()
  local set = {}
  for _, s in ipairs(snake) do
    set[s[1] .. "," .. s[2]] = true
  end
  return set
end

if started and alive and not paused then
  move_clock = move_clock + 1
  if move_clock % 8 == 0 then
    dir = want_dir
    local head = snake[1]
    local nx = (head[1] + dir[1]) % 7
    local ny = (head[2] + dir[2]) % 7

    local crashed = false
    for i, s in ipairs(snake) do
      if i < #snake and s[1] == nx and s[2] == ny then
        crashed = true
      end
    end

    if crashed then
      alive = false
    else
      table.insert(snake, 1, { nx, ny })
      if nx == food[1] and ny == food[2] then
        score = score + 1
        flash = 20
        local occ = occupied()
        local tries = 0
        repeat
          food = { math.random(0, 6), math.random(0, 6) }
          tries = tries + 1
        until not occ[food[1] .. "," .. food[2]] or tries > 200
      else
        table.remove(snake)
      end
    end
  end
end

if not started then
  for row = 0, 6 do
    for col = 0, 6 do
      local i = (row + col + math.floor(t / 3)) % #WAVE
      display.set_cell(row, col, WAVE[i + 1])
    end
  end
  display.set_text("SNAKE - WASD to start", "Midnight")
else
  display.clear()

  local food_color = math.floor(t / 8) % 2 == 0 and "Terracotta" or "Orange"
  display.set_cell(food[1], food[2], food_color)

  local n = #snake
  for i, s in ipairs(snake) do
    local idx = 1 + math.floor((i - 1) / math.max(n - 1, 1) * (#GRADIENT - 1))
    display.set_cell(s[1], s[2], GRADIENT[#GRADIENT + 1 - idx])
  end

  if flash > 0 then
    flash = flash - 1
  end
  if not alive then
    display.set_text(
      "Game over! Score " .. score .. " - click to restart",
      "DustyRose"
    )
  elseif paused then
    display.set_text("Paused - click to resume", "Navy")
  elseif flash > 0 then
    display.set_text("Score " .. score .. "!", "Terracotta")
  else
    display.set_text("Score " .. score, "Navy")
  end
end
