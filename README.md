# PIX5O
_pronounced "pix-five-O"_

<div align="center">
    <img src="demo.png">
</div>

## What is PIX5O

PIX5O is a 7x7 pixel fantasy console with text support. Inspired by [Color Linez](https://en.wikipedia.org/wiki/Color_Lines), a 9x9 puzzle game where you slide colored balls to form lines of 5+ matching colors before the board fills up. However, it is capable of running many more types of games in its 7x7 grid.

## Game Scripting

Games on PIX5O are scripted in Lua, similar to [PICO-8](https://www.lexaloffle.com/pico-8.php). The exact api can be found in [game_api.lua](meta/game_api.lua). The script-game can control all 49 grid pixels, the text, and the text's background. The script-game can also read `W`, `A`, `S`, `D` Keys, and can detect clicks on text and pixels.

## Playing the Game

By default, PIX5O will load a demo script-game, but you can load a different script-game depending on whether you are playing it native or non-native (web).

### Native

When running the game natively, you will need to first download the script-game to play onto your computer first. There many pre-made script games that you can choose from in this repo's `games` directory. Once downloaded, press the `E` key to open your operating system's native file selector to select the games' script file (.lua file extension). This method is recommended if you want to play the game offline or are developing your own game.

### Web version

On the web, loading games are much simpler. However, custom script-games cannot be loaded on the web version. The game pulls scripts directly from the github repo, you can choose your game by typing the game's name directly into the URL. For example, to play the game `snake.lua` the URl will be `https://saturnyx.dev/pix5O/snake`. Please note that it will take awhile for the game to first load.

### Game URLS:

Snake: https://saturnyx.dev/pix5O/snake

128 (1024-inspired): https://saturnyx.dev/pix5O/128

Winline (or Color Linez): https://saturnyx.dev/pix5O/winline

Dino (Chrome offline dino game inspired): https://saturnyx.dev/pix5O/dino

Bricks (Breakout-inspired): https://saturnyx.dev/pix5O/bricks

Cross (Frogger-inspired): https://saturnyx.dev/pix5O/cross

Echo (Simon-inspired): https://saturnyx.dev/pix5O/echo

Flip (Lights Out-inspired): https://saturnyx.dev/pix5O/flip

Rally (Pong-style): https://saturnyx.dev/pix5O/rally

Stack (Tower-stacking game): https://saturnyx.dev/pix5O/stack

Flap (Flappy-style): https://saturnyx.dev/pix5O/flap

Tic (Tic-Tac-Toe): https://saturnyx.dev/pix5O/stack

Blox (Falling-blocks puzzle): https://saturnyx.dev/pix5O/blox

Match (Memory Pair game): https://saturnyx.dev/pix5O/match

Cycle (Light-cycle duel): https://saturnyx.dev/pix5O/cycle

Push (Sokoban): https://saturnyx.dev/pix5O/push

Four (Connect Four): https://saturnyx.dev/pix5O/four

## License

This project is licensed under AGPL-v3. More information can be found in the license file.
