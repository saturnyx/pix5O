SIZE = 7

BG = "Midnight"
GROUND = "SlatePurple"
DINO_COLOR = "Cream"
OBSTACLE_COLOR = "Terracotta"

INITIAL_SPEED = 16
MIN_SPEED = 2
JUMP_DURATION = 30

DINO_COL = 2
GROUND_ROW = 5

function reset_game()
  score = 0
  speed = INITIAL_SPEED
  frame = 0
  obstacle_timer = 0
  spawn_timer = 0

  obstacles = {}

  jump_timer = 0
  game_over = false

  message = "Score: 0 | W: Jump"
end

if game_started == nil then
  game_started = false
  title_screen = true
  reset_game()
end

function dinosaur_row()
  if jump_timer > 0 then
    return GROUND_ROW - 3
  end

  return GROUND_ROW - 1
end

function start_jump()
  if jump_timer == 0 then
    jump_timer = JUMP_DURATION
  end
end

function update_jump()
  if jump_timer > 0 then
    jump_timer = jump_timer - 1
  end
end

function draw_dinosaur()
  display.set_cell(dinosaur_row(), DINO_COL, DINO_COLOR)
end

function spawn_obstacle()
  local height = 1

  if math.random(1, 4) == 1 then
    height = 2
  end

  table.insert(obstacles, {
    col = SIZE - 1,
    height = height,
  })
end

function update_obstacles()
  obstacle_timer = obstacle_timer + 1

  if obstacle_timer >= speed then
    obstacle_timer = 0

    for i = #obstacles, 1, -1 do
      obstacles[i].col = obstacles[i].col - 1

      if obstacles[i].col < 0 then
        table.remove(obstacles, i)
        score = score + 1
      end
    end
  end

  spawn_timer = spawn_timer + 1

  local spawn_interval = math.max(10, speed * 2 + 5)

  if spawn_timer >= spawn_interval then
    spawn_timer = 0
    spawn_obstacle()
  end
end

function draw_obstacles()
  for _, obstacle in ipairs(obstacles) do
    local top_row = GROUND_ROW - obstacle.height

    for i = 0, obstacle.height - 1 do
      display.set_cell(top_row + i, obstacle.col, OBSTACLE_COLOR)
    end
  end
end

function check_collision()
  local dino_row = dinosaur_row()

  for _, obstacle in ipairs(obstacles) do
    if obstacle.col == DINO_COL then
      local obstacle_top = GROUND_ROW - obstacle.height

      if dino_row >= obstacle_top then
        game_over = true
        message = "GAME OVER! Score: " .. score
        return
      end
    end
  end
end

function update_game()
  if game_over or title_screen then
    return
  end

  frame = frame + 1

  update_jump()
  update_obstacles()
  check_collision()

  speed = math.max(MIN_SPEED, INITIAL_SPEED - math.floor(score / 5))

  message = "Score: " .. score .. " | W: Jump"
end

function draw_title_screen()
  display.clear()

  display.set_text("DINO RUNNER", "DustyRose")

  display.set_cell(3, 2, DINO_COLOR)

  for col = 0, SIZE - 1 do
    display.set_cell(GROUND_ROW, col, GROUND)
  end

  display.set_text("CLICK TO START", "DustyRose")
end

function render()
  if title_screen then
    draw_title_screen()
    return
  end

  display.clear()

  for col = 0, SIZE - 1 do
    display.set_cell(GROUND_ROW, col, GROUND)
  end

  draw_obstacles()
  draw_dinosaur()

  if game_over then
    display.set_text("GAME OVER! Score: " .. score .. " | Click", "DustyRose")
  else
    display.set_text(message, "DustyRose")
  end
end

function handle_input()
  local clicked = interact.take_text()

  if title_screen then
    if clicked then
      title_screen = false
      game_started = true
      reset_game()
    end

    return
  end

  if game_over then
    if clicked then
      reset_game()
    end

    interact.take_key("w")
    interact.take_key("s")
    return
  end

  local w_pressed = interact.take_key("w")
  local s_pressed = interact.take_key("s")

  if w_pressed or s_pressed then
    start_jump()
  end
end

handle_input()
update_game()
render()
