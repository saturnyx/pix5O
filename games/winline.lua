SIZE = 7
LINE_LENGTH = 4
SPAWN_COUNT = 3

BALL_COLORS = {
  "DustyRose",
  "Terracotta",
  "Orange",
  "Peach",
  "SlatePurple",
}

EMPTY_COLOR = "Navy"

MOVE_STEP_FRAMES = 3
CLEAR_FRAMES = 12
SPAWN_FRAMES = 12

function inside(r, c)
  return r >= 1 and r <= SIZE and c >= 1 and c <= SIZE
end

function random_color()
  return BALL_COLORS[math.random(#BALL_COLORS)]
end

function empty_cells()
  local cells = {}

  for r = 1, SIZE do
    for c = 1, SIZE do
      if board[r][c] == nil then
        cells[#cells + 1] = { r, c }
      end
    end
  end

  return cells
end

function spawn_ball()
  local cells = empty_cells()

  if #cells == 0 then
    return nil
  end

  local pos = cells[math.random(#cells)]
  local color = random_color()

  board[pos[1]][pos[2]] = color

  return {
    r = pos[1],
    c = pos[2],
    color = color,
  }
end

function spawn_balls(count)
  local spawned = {}

  for i = 1, count do
    local ball = spawn_ball()

    if ball == nil then
      break
    end

    spawned[#spawned + 1] = ball
  end

  return spawned
end

function reset_game()
  board = {}
  score = 0
  selected = nil
  game_over = false
  animation = nil
  message = "Score: 0"

  for r = 1, SIZE do
    board[r] = {}

    for c = 1, SIZE do
      board[r][c] = nil
    end
  end

  spawn_balls(5)
end

function find_path(sr, sc, tr, tc)
  if not inside(sr, sc) or not inside(tr, tc) then
    return nil
  end

  if board[tr][tc] ~= nil then
    return nil
  end

  local queue = { { sr, sc } }
  local head = 1

  local visited = {}
  local parent = {}

  local function key(r, c)
    return r .. "," .. c
  end

  visited[key(sr, sc)] = true

  local directions = {
    { 1, 0 },
    { -1, 0 },
    { 0, 1 },
    { 0, -1 },
  }

  while head <= #queue do
    local pos = queue[head]
    head = head + 1

    local r = pos[1]
    local c = pos[2]

    if r == tr and c == tc then
      local path = {}
      local current = key(tr, tc)

      while current ~= nil do
        local cr, cc = current:match("(%d+),(%d+)")

        path[#path + 1] = {
          tonumber(cr),
          tonumber(cc),
        }

        current = parent[current]
      end

      local reversed = {}

      for i = #path, 1, -1 do
        reversed[#reversed + 1] = path[i]
      end

      return reversed
    end

    for i = 1, #directions do
      local nr = r + directions[i][1]
      local nc = c + directions[i][2]

      if inside(nr, nc) then
        local nk = key(nr, nc)

        if not visited[nk] then
          if board[nr][nc] == nil or (nr == sr and nc == sc) then
            visited[nk] = true
            parent[nk] = key(r, c)

            queue[#queue + 1] = { nr, nc }
          end
        end
      end
    end
  end

  return nil
end

function find_matches()
  local marked = {}

  local directions = {
    { 0, 1 },
    { 1, 0 },
    { 1, 1 },
    { 1, -1 },
  }

  for r = 1, SIZE do
    for c = 1, SIZE do
      local color = board[r][c]

      if color ~= nil then
        for d = 1, #directions do
          local dr = directions[d][1]
          local dc = directions[d][2]

          local cells = { { r, c } }
          local nr = r + dr
          local nc = c + dc

          while inside(nr, nc) and board[nr][nc] == color do
            cells[#cells + 1] = { nr, nc }

            nr = nr + dr
            nc = nc + dc
          end

          if #cells >= LINE_LENGTH then
            for i = 1, #cells do
              local mr = cells[i][1]
              local mc = cells[i][2]

              marked[mr .. "," .. mc] = {
                mr,
                mc,
              }
            end
          end
        end
      end
    end
  end

  local count = 0

  for _ in pairs(marked) do
    count = count + 1
  end

  return marked, count
end

function check_game_over()
  if #empty_cells() == 0 then
    game_over = true
    animation = nil
    selected = nil
    message = "GAME OVER | Score: " .. score
  end
end

function begin_clear(matches, count)
  if matches == nil or count == nil or count <= 0 then
    return false
  end

  animation = {
    type = "clear",
    timer = 0,
    matches = matches,
    count = count,
  }

  message = "Clearing..."

  return true
end

function check_matches()
  local matches, count = find_matches()

  if count > 0 then
    return begin_clear(matches, count)
  end

  return false
end

function finish_clear()
  local anim = animation

  if anim == nil or anim.type ~= "clear" then
    return
  end

  local cleared = tonumber(anim.count) or 0
  local matches = anim.matches or {}

  for _, pos in pairs(matches) do
    if pos ~= nil and pos[1] ~= nil and pos[2] ~= nil then
      if inside(pos[1], pos[2]) then
        board[pos[1]][pos[2]] = nil
      end
    end
  end

  score = score + cleared

  animation = nil

  message = "Score: " .. score .. " | +" .. cleared

  check_game_over()
end

function begin_spawn()
  local spawned = spawn_balls(SPAWN_COUNT)

  if #spawned == 0 then
    check_game_over()
    return
  end

  animation = {
    type = "spawn",
    timer = 0,
    balls = spawned,
  }

  message = "Score: " .. score
end

function finish_spawn()
  local anim = animation

  if anim == nil or anim.type ~= "spawn" then
    return
  end

  animation = nil

  if not check_matches() then
    check_game_over()
    message = "Score: " .. score
  end
end

function move_ball(sr, sc, tr, tc)
  local path = find_path(sr, sc, tr, tc)

  if path == nil or #path < 2 then
    message = "No path! | Score: " .. score
    return false
  end

  local color = board[sr][sc]

  if color == nil then
    return false
  end

  animation = {
    type = "move",
    timer = 0,
    path = path,
    step = 1,
    color = color,
  }

  message = "Moving..."
  selected = nil

  return true
end

function finish_move()
  local anim = animation

  if anim == nil or anim.type ~= "move" then
    return
  end

  local path = anim.path

  if path == nil or #path < 2 then
    animation = nil
    return
  end

  local start = path[1]
  local destination = path[#path]

  if start == nil or destination == nil then
    animation = nil
    return
  end

  local sr, sc = start[1], start[2]
  local tr, tc = destination[1], destination[2]

  if not inside(sr, sc) or not inside(tr, tc) then
    animation = nil
    return
  end

  board[tr][tc] = anim.color
  board[sr][sc] = nil

  animation = nil
  selected = nil

  if check_matches() then
    return
  end

  begin_spawn()
end

function update_animation()
  local anim = animation

  if anim == nil then
    return
  end

  anim.timer = (anim.timer or 0) + 1

  if anim.type == "move" then
    if anim.timer >= MOVE_STEP_FRAMES then
      anim.timer = 0

      local path = anim.path

      if path == nil then
        animation = nil
        return
      end

      anim.step = (anim.step or 1) + 1

      if anim.step >= #path then
        finish_move()
      end
    end
  elseif anim.type == "clear" then
    if anim.timer >= CLEAR_FRAMES then
      finish_clear()
    end
  elseif anim.type == "spawn" then
    if anim.timer >= SPAWN_FRAMES then
      finish_spawn()
    end
  else
    animation = nil
  end
end

function handle_click(r, c)
  if game_over or animation ~= nil then
    return
  end

  if not inside(r, c) then
    return
  end

  local cell = board[r][c]

  if cell ~= nil then
    selected = { r, c }
    message = "Selected | Score: " .. score
    return
  end

  if selected ~= nil then
    move_ball(selected[1], selected[2], r, c)
  end
end

function render()
  display.clear()

  for r = 1, SIZE do
    for c = 1, SIZE do
      local color = board[r][c] or EMPTY_COLOR

      if selected ~= nil and selected[1] == r and selected[2] == c then
        color = "Cream"
      end

      display.set_cell(r - 1, c - 1, color)
    end
  end

  local anim = animation

  if anim ~= nil and anim.type == "move" then
    local path = anim.path
    local step = anim.step or 1

    if path ~= nil and path[step] ~= nil then
      local pos = path[step]

      local start = path[1]

      if start ~= nil and step > 1 then
        display.set_cell(start[1] - 1, start[2] - 1, EMPTY_COLOR)
      end

      display.set_cell(pos[1] - 1, pos[2] - 1, anim.color)
    end
  end

  if anim ~= nil and anim.type == "clear" then
    local flash = math.floor(anim.timer / 2) % 2 == 0

    for _, pos in pairs(anim.matches or {}) do
      if pos ~= nil and pos[1] ~= nil and pos[2] ~= nil then
        display.set_cell(pos[1] - 1, pos[2] - 1, flash and "Cream" or "Orange")
      end
    end
  end

  if anim ~= nil and anim.type == "spawn" then
    local pulse = math.floor(anim.timer / 2) % 2 == 0

    for _, ball in ipairs(anim.balls or {}) do
      if ball ~= nil and ball.r ~= nil and ball.c ~= nil then
        local color = ball.color

        if pulse then
          color = "Cream"
        end

        display.set_cell(ball.r - 1, ball.c - 1, color)
      end
    end
  end

  if game_over then
    display.set_text(
      "GAME OVER | Score: " .. score .. " | Restart",
      "Terracotta"
    )
  else
    display.set_text(message or ("Score: " .. score), "SlatePurple")
  end
end

if board == nil then
  math.randomseed(os.time())
  reset_game()
end

if interact.take_text() then
  reset_game()
end

if animation == nil and not game_over then
  for r = 1, SIZE do
    for c = 1, SIZE do
      if interact.take_cell(r - 1, c - 1) then
        handle_click(r, c)
      end
    end
  end
end

update_animation()

render()
