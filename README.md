# 🕹️ FPGA Mini Games VGA (Snake and 5 more)

![FPGA](https://img.shields.io/badge/Platform-Altera_Cyclone_II-blue.svg)
![Language](https://img.shields.io/badge/Language-Verilog_HDL-orange.svg)
![Board](https://img.shields.io/badge/Board-Terasic_DE2-green.svg)
![Display](https://img.shields.io/badge/Display-VGA_640x480-green.svg)
![Status](https://img.shields.io/badge/Status-Completed-success.svg)

A hardware-based collection of **7 mini games** (Snake, Brick Breaker, Meteor Shooter, Pipe Glider, Memory Cards, Maze Escape and the two-player Snake Duel) designed in **Verilog HDL** and implemented on the **Terasic DE2 FPGA board** using the **Altera Cyclone II EP2C35F672C6** device.  
The games are displayed through **VGA 640x480 @ 60Hz** and controlled using the on-board push buttons and switches or a **PS/2 keyboard**, with background music and sound effects through the on-board **WM8731** audio codec.

---
## 🔍 Project Overview

This project started as a complete **hardware-based Snake Game** on the **Terasic DE2 FPGA board** and grew into a menu of **7 games** that share the same VGA pipeline, controls, HUD, sound and high-score logic. The entire system is designed as **synthesizable RTL hardware**, including game control, input processing, snake movement, collision detection, food generation, score management, and VGA rendering.

The project demonstrates the application of fundamental **digital design and FPGA concepts**, including synthesizable RTL design, finite state machines, clock control, collision detection, pseudo-random generation, and real-time VGA graphics rendering.

### Project status

| Part | Status |
| --- | --- |
| Snake (original course project) | Done, tested on the DE2 board |
| Game-select menu and 5 new games | Done, checked in simulation (self-checking testbench) and in Quartus (fits, meets timing); not yet tried on the board |
| Sound effects, PS/2 keyboard, PLL clock | Done, checked in simulation and Quartus |
| Background music (8 tunes), high scores of every game in the menu | Done, checked in simulation and Quartus |
| Snake Duel (two players on one screen) | Done, checked in simulation and Quartus; not yet tried on the board |

### Screenshots

Frames captured from the simulation of the whole design (the pixels the VGA output would show):

| | | |
| :---: | :---: | :---: |
| ![Menu](docs/screens/menu.png) Game-select menu | ![Snake](docs/screens/snake.png) Snake | ![Brick Breaker](docs/screens/bricks.png) Brick Breaker |
| ![Meteor Shooter](docs/screens/meteor.png) Meteor Shooter | ![Pipe Glider](docs/screens/glider.png) Pipe Glider | ![Memory Cards](docs/screens/cards.png) Memory Cards |
| ![Maze Escape](docs/screens/maze.png) Maze Escape | ![Snake Duel](docs/screens/duel.png) Snake Duel | |

---

## ⚙️ Main Module Functions

The design is divided into multiple independent and synthesizable Verilog modules. Each module performs a specific function within the overall FPGA system.

| Module | Main Function |
|---|---|
| `snake` | Top-level module: game-select menu, speed, one high score per game, and the switch that connects the selected game to the screen, sound, HEX and LEDs. |
| `pll_25m` | Cyclone II PLL: makes the **25 MHz pixel clock** for the whole design from the 50 MHz board clock, plus a 180-degree copy for `VGA_CLK`. The design stays in reset until the PLL locks. |
| `vga_sync` | Generates VGA timing (**HSYNC, VSYNC, BLANK, pixel_x, pixel_y**) and a **frame pulse** at the start of every vertical blank (~60 Hz). Sync and blank are delayed 3 clocks to match the renderer pipeline. |
| `input_controller` | Synchronizes and debounces the KEY buttons and switches. A button reacts at once and then ignores contact bounce for 20 ms. Every press gives one turn request. |
| `ps2_keyboard` | Receives PS/2 scan codes (arrows, W A S D, Enter, Space, P, Esc) and turns them into the same commands as the buttons. It also tells whether a turn came from W A S D, so Snake Duel can give those keys to player 2. |
| `game_fsm` | Controls the overall game flow through **S_IDLE, S_INIT, S_PLAY, S_PAUSE, and S_GAME_OVER** states. |
| `grid_ram` | 40 x 28 game map in on-chip M4K memory. Each cell stores its type (empty, snake, wall) and, for the snake, the directions to its neighbours, so the snake length is not limited. |
| `game_engine` | All game rules: 2-command turn queue, movement, growth, collisions, food and big food, speed, levels, walls, score and high score. It works during the vertical blank, so every frame is drawn from one consistent state. |
| `game_bricks` | Game 2, **Brick Breaker**: paddle, ball physics with angle by hit position, 10 x 6 bricks, silver bricks that need 2 hits, 3 lives, levels. |
| `game_meteor` | Game 3, **Meteor Shooter**: ship, up to 4 shots and 8 falling meteors (small: 1 hit, big: 2 hits), explosions, 3 lives with a short blink after each hit, levels. |
| `game_glider` | Game 4, **Pipe Glider**: a paper glider under gravity, flapping with Up, scrolling pipes with random gaps, scrolling hills and ground, levels with narrower gaps. |
| `game_cards` | Game 5, **Memory Cards**: 16 cards shuffled in hardware, cursor, flip animation, pair checking, streak bonus, time bar, new deal each level. |
| `game_maze` | Game 6, **Maze Escape**: a new random perfect maze every level, generated in hardware (Aldous-Broder random walk) into two M4K blocks, gems, exit, time bar, and limited sight from level 3. |
| `game_duel` | Game 7, **Snake Duel**: two snakes on one 40 x 28 map (its own M4K memory, same linked-cell idea as Snake), both moving on the same step; crashes, draws, rounds and the match score. |
| `score_ctr` | BCD score counter shared by the new games: adds 1 to 15 points, one point per clock, up to 9999. |
| `renderer` | 3-stage pixel pipeline shared by all games: HUD, game-select menu, pause, level-up and game-over screens, and the Snake playfield (smooth-sliding snake with a head sprite, apple and big food, brick walls). The other games give it their own playfield colour, which it puts under the HUD and overlays. |
| `font_rom`, `text_chars` | 8x8 font and the text of every screen line, both as ROMs in M4K memory; the score, high score, level and speed digits are filled in as the text is read. |
| `wm8731_config` | Configures the WM8731 audio codec over I2C after reset. |
| `audio_sfx` | Square-wave sound effects (point, bonus, level up, game over), mixed with the background music and sent to the codec over I2S. |
| `bgm`, `bgm_rom` | Background music player: 2 voices (square-wave melody with a simple fade, triangle-wave bass), one tune for the menu and one for each game, 64 steps each, from a ROM in M4K. |
| `hex7seg` | 7-segment decoder for the HEX displays. |

### Project structure

```text
snake.v               top level: menu, game switch, high scores, HEX / LED outputs
Core & Control/       game_fsm
Game Logic/           game_engine + grid_ram (Snake), game_bricks, game_meteor,
                      game_glider, game_cards, game_maze, game_duel, score_ctr
Display & Input/      vga_sync, renderer, font_rom, text_chars, input_controller,
                      ps2_keyboard, hex7seg
Audio/                wm8731_config, audio_sfx
IP/                   pll_25m (Quartus PLL)
sim/                  tb_snake (system testbench), pll_25m_sim (fast PLL model)
tools/                frame2png.py (frame dump to PNG), gen_text_rom.py (screen text ROM),
                      gen_music_rom.py (music ROM; --wav writes previews of the tunes)
docs/screens/         screenshots from the simulation
Do_an.qpf, Do_an.qsf  Quartus project and pin assignments; snake_1.sdc timing constraints
```

---
## ✨ Key Hardware Features

* **Smooth movement:** The snake slides pixel by pixel between cells instead of jumping a whole cell. The head is a sprite with eyes and a flicking tongue, and the tail shrinks away smoothly.
* **Fast response:** Buttons react at once and up to 2 turns are queued, so quick turns are never lost.
* **Food and big food:** A normal apple gives 1 point and 1 segment. After every 5 apples a 2x2 gold coin appears for about 5 seconds: it is worth 10 points, losing 1 point every half second (shown by a bar in the HUD), and adds 1 segment, so the snake stays short enough for long games.
* **Seven games in one menu:** Up/Down picks the game, Left/Right the speed. Every one-player game has its own high score, and all use the same HUD, pause, level-up, game-over screens and sound effects.
  * **Snake** - the original game below.
  * **Brick Breaker** - hold Left/Right to move the paddle, Up launches the ball. The ball's angle depends on where it hits the paddle. Clear all 60 bricks (+10) for the next level, where more rows are silver and the ball is faster.
  * **Meteor Shooter** - hold Left/Right to move the ship, Up fires (hold for rapid fire). Small meteors are worth 1, big ones (from level 2) take 2 hits and are worth 3. Every 12 meteors the level rises and they fall faster and more often.
  * **Pipe Glider** - Up flaps the glider. Fly through the gaps between the pipes (+1 each); touching a pipe or the ground ends the game. Every 10 pipes the gaps get narrower; from level 5 the pipes move faster.
  * **Memory Cards** - arrows move the cursor, `SW[0]` (any flip) or Enter/Space turns a card. A pair gives +2, plus 1 for every pair found in a row. Find all 8 pairs before the time bar runs out (+10 and a new deal with less time).
  * **Maze Escape** - walk from the top-left corner to the green exit with the arrows (hold to keep walking). Gems give +2; the exit gives +5 plus a time bonus and a new maze. From level 3 you only see around you.
  * **Snake Duel** - two players on one screen: player 1 (green) uses the buttons or the arrow keys, player 2 (blue) uses W A S D. Both snakes move at the same time. A snake that hits the edge or any snake body loses the round; if both crash in the same step the round is a draw. Apples only make a snake longer. The first to win 3 rounds wins the match; the HUD shows the rounds won and the round number, HEX3-2 and HEX1-0 the rounds won by player 1 and player 2. There is no high score.
* **Speed 1 to 9:** Chosen in the menu with Left/Right (default 4) and kept for the whole game; every game uses it as its difficulty (Snake: 5 to 20 cells per second).
* **Levels 1 to 9:** Every game has 9 levels, shown in the HUD and on LEDR. In Snake the level goes up every 5 apples and, from level 3, brick walls are added at each level; the speed does not change.
* **Background music:** 8 original tunes (menu + one per game), 2 voices. It stops while paused and on the game-over screen, gets quieter while a sound effect plays, and can be turned off with `SW[15]`.
* **Screens:** Game-select menu with an animated snake and the high score of every game, HUD with score, level, speed and high score (plus the big-food bar in Snake), pause, level-up and game-over screens.
* **High score:** One per game, kept until power-off, shown in the menu, on the HUD and on HEX4-HEX7.
* **PS/2 keyboard and sound effects** through the DE2 PS/2 port and audio output.
* **No Soft Processor Required:** The whole game logic is implemented directly in hardware using Verilog HDL.

---

## 🛠️ Hardware Requirements

* **FPGA Board:** Terasic DE2
* **FPGA Device:** Altera Cyclone II EP2C35F672C6
* **Display:** VGA monitor supporting 640x480 @ 60Hz
* **Input:** On-board push buttons and switches, or a PS/2 keyboard
* **Audio (optional):** Headphones or speakers on the DE2 LINE OUT jack
* **Software:** Quartus II 13.0sp1 or compatible version

---

## 🎮 Controls

| Button / switch | Keyboard | Function |
| --- | --- | --- |
| `KEY[0]` | → or D | Right (menu: speed +1). In Snake Duel the buttons and arrows steer player 1 and W A S D steer player 2 |
| `KEY[1]` | ← or A | Left (menu: speed −1) |
| `KEY[2]` | ↑ or W | Up: also launch, fire, flap (menu: previous game) |
| `KEY[3]` | ↓ or S | Down (menu: next game) |
| `SW[0]` (toggle) | Enter or Space | Start / play again; during play every flip of `SW[0]` is the action button (turns a card in Memory Cards) |
| `SW[1]` (toggle) | P | Pause / resume |
| `SW[2]` (toggle) | Esc | Back to the menu |
| `SW[15]` | | Background music off |
| `SW[16]` | | Mute all sound |
| `SW[17]` | | Global reset |

Outputs: HEX0-HEX3 show the score, HEX4-HEX7 the high score, LEDR shows the level (2 LEDs per level), LEDG flashes when you score, and LEDG8 lights when the audio codec is configured.

> Note: The push buttons on the DE2 board are active-low, so the input signals are inverted inside the design.

---

## 🧩 Game FSM

The game flow is controlled by a finite state machine:

| State         | Description                       |
| ------------- | --------------------------------- |
| `S_IDLE`      | Game-select menu, waiting for the player to start |
| `S_INIT`      | The selected game sets up a new round (snake and food, bricks, shuffled cards, a new maze, ...) and reports when it is ready |
| `S_PLAY`      | Main gameplay state |
| `S_PAUSE`     | Pause the game |
| `S_GAME_OVER` | The game reported the end of the round (collision, no lives left or time out) |

The same FSM drives every game: only the selected game sees `S_INIT` and `S_PLAY`, and its `init_done` and `over` signals move the FSM on.

---

## 📺 VGA Specification

| Parameter        |      Value |
| ---------------- | ---------: |
| Resolution       |  640 x 480 |
| Refresh Rate     |      60 Hz |
| Pixel Clock      |     25 MHz |
| Horizontal Total |        800 |
| Vertical Total   |        525 |
| HSYNC            | Active-low |
| VSYNC            | Active-low |

The top 32 pixel rows are the HUD; the playfield is the 640 x 448 area below it. In Snake the playfield is a **40 x 28 grid** of **16 x 16 pixel** cells; the maze uses 16 x 16 tiles too (39 x 27), and the other games work in pixels.

---

## 🚀 How to Run

1. Clone this repository to your local machine.
2. Open `Do_an.qpf` using **Quartus II**.
3. Make sure the top-level entity is `snake`.
4. Check the pin assignments in `Do_an.qsf`.
5. Make sure all Verilog file paths in `Do_an.qsf` match the current folder structure.
6. Compile the project using **Processing > Start Compilation**.
7. Program the generated `.sof` file to the DE2 board using **USB-Blaster**.
8. Connect a VGA monitor and use the buttons/switches to play the game.

### Simulation (QuestaSim)

`sim/tb_snake.v` is a self-checking testbench for the whole design. It checks the codec I2C setup, the menu (game and speed selection, wrap-around), and every game. Snake: start, movement, the 2-turn queue, the 180-degree turn block, moving into the cell the tail leaves, eating food and big food (growth of 1), levels and walls, the smooth-movement offset, pause, game over by hitting the edge or the snake's own body (including moving into the tail cell while the snake is growing), playing again with the high score kept, and the PS/2 keyboard. Brick Breaker: paddle, launch, paddle bounce, breaking bricks, silver bricks, level clear, lives. Meteor Shooter: ship, firing, small and big meteors, level up, hits, the blink after a hit, game over. Pipe Glider: waiting for the first flap, flapping and gravity, scrolling, scoring, level up, hitting the ground and a pipe, playing again. Memory Cards: the shuffled deal, cursor, flipping with `SW[0]`, matching and wrong pairs, the streak bonus, level clear, time out. Maze Escape: that the generated maze is perfect (every cell open, 246 passages, closed border), that the 5 gems are on 5 different cells, walls, gems, the exit and a new maze, time out. Snake Duel: the start positions, both snakes moving on the same step, the buttons and arrows steering only player 1 and W A S D only player 2, growing after an apple, losing a round at the edge or on a snake body, a draw when both crash together, new rounds, the match ending at 3 rounds won, and no high score. Every one-player game must keep its own high score. Music: the menu tune plays and reaches the I2S output, each game (Snake Duel too) starts its own tune from the beginning, `SW[15]` silences it, it holds its place while paused and is silent on the game-over screen. To keep the run short it lowers the debounce time and makes the snake move once per frame; some checks set a game's state directly (for example where a ball or meteor is) instead of playing for minutes. It prints `PASS`/`FAIL` for every check and `ALL TESTS PASSED` at the end. It also saves 12 VGA frames (`frame_*.txt`, one `RRGGBB` pixel per line); `python tools/frame2png.py sim/frame_x.txt` turns one into a PNG.

Run it with **QuestaSim** (ModelSim accepts the same commands) from the `sim` folder. The whole run takes about 15 minutes:

```sh
cd sim
vlib work
vlog ../snake.v "../Core & Control"/*.v "../Display & Input"/*.v "../Game Logic"/*.v ../Audio/*.v pll_25m_sim.v tb_snake.v
vsim -c tb_snake -do "run -all; quit -f"
```

Add `-voptargs=+acc` only when you want to look at waveforms: it turns off most of the simulator's optimisation and the run takes about 4 times longer.

To hear the tunes without the board, `python tools/gen_music_rom.py --wav` writes `sim/music_*.wav`, made the same way as the hardware does it.

`sim/pll_25m_sim.v` is a simple model of the PLL (CLOCK_50 / 2, locked after 16 clocks) that keeps the run fast. To simulate the real PLL in `IP/pll_25m.v` instead, compile the Altera library from the Quartus install and use that file in place of `pll_25m_sim.v` (the run then takes several times longer):

```sh
vlog D:/altera/13.0sp1/quartus/eda/sim_lib/altera_mf.v
vlog ../snake.v "../Core & Control"/*.v "../Display & Input"/*.v "../Game Logic"/*.v ../Audio/*.v ../IP/pll_25m.v tb_snake.v
```

---

## 📊 Resource Utilization

After synthesis of all 7 games on the Cyclone II EP2C35F672C6 FPGA:

| Resource                  |            Usage |
| ------------------------- | ---------------: |
| Logic Elements            |  10,331 / 33,216 |
| Combinational Functions   |  10,258 / 33,216 |
| Dedicated Logic Registers |   2,453 / 33,216 |
| I/O Pins                  |        149 / 475 |
| Memory Bits (M4K)         | 71,680 / 483,840 |
| Embedded Multipliers 9-bit|           5 / 70 |
| PLL                       |            1 / 4 |

Timing (slow model): setup slack 17.4 ns on the 25 MHz clock (Fmax 44.3 MHz), no hold, recovery or removal violations. The VGA colour, sync and blank registers (33 bits) sit in the I/O cells (fast output registers), so all VGA pins change together.

---

## ✅ Results

* The original Snake game runs on the DE2 FPGA board.
* The current 6-game version passes the self-checking system testbench (103 checks) and meets timing in Quartus II; it has not been tried on the board yet.
* The design is fully implemented using Verilog HDL without using a soft processor.

---

## ⚠️ Limitations

* The high score is lost when the board is powered off.
* Sound effects and music are simple square and triangle waves.
* The 6 new games and the menu have only been checked in simulation and Quartus, not on the board.
* Brick Breaker and Meteor Shooter check collisions once per frame (60 Hz), so they use simple box tests: the ball's centre for bricks, boxes for meteors and shots.

---

## 🗺️ Development Plan

The order puts first what can be finished and checked without the board, then what needs the board, then new content.

| Phase | Work | Status |
| --- | --- | --- |
| 1 | Background music (2 voices), high score of every game in the menu | Done |
| 2 | Snake Duel: two players on one screen (P2 on W A S D), its own tune | Done |
| 3 | Run the 7-game version on the DE2 board: picture, buttons, switches, PS/2 (two players on one keyboard), sound levels | Next (needs the board) |
| 4 | Keep the high scores after power-off in the on-board flash memory | After phase 3 (a flash write cannot be checked without the board) |
| 5 | More content: more Snake levels and wall maps, Snake Duel against the FPGA | Later |

---

## 👤 Author

* **Lê Hưng Phát** - 23521139 ([HungPhat-CE](https://github.com/HungPhat-CE))

Developed as a final project for the **Digital System Design with HDL** course.

---

## 📚 References

1. Terasic Technologies, *DE2 Development and Education Board User Manual*, 2006.
2. Terasic Technologies, *Altera DE2 Board Pin Table*.
3. S. Brown and Z. Vranesic, *Fundamentals of Digital Logic with Verilog Design*, 3rd Edition, McGraw-Hill, 2013.
4. IEEE Computer Society, *IEEE Standard for Verilog Hardware Description Language*, IEEE Std 1364-2005, 2006.

---

## License

This project is created for educational purposes.