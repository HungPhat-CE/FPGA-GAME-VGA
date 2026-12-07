# 🕹️ FPGA Snake Game VGA

![FPGA](https://img.shields.io/badge/Platform-Altera_Cyclone_II-blue.svg)
![Language](https://img.shields.io/badge/Language-Verilog_HDL-orange.svg)
![Board](https://img.shields.io/badge/Board-Terasic_DE2-green.svg)
![Display](https://img.shields.io/badge/Display-VGA_640x480-green.svg)
![Status](https://img.shields.io/badge/Status-Completed-success.svg)

A hardware-based **Snake Game** designed in **Verilog HDL** and implemented on the **Terasic DE2 FPGA board** using the **Altera Cyclone II EP2C35F672C6** device.  
The game is displayed through **VGA 640x480 @ 60Hz** and controlled using the on-board push buttons and switches.

---
## 🔍 Project Overview

This project implements a complete **hardware-based Snake Game** on the **Terasic DE2 FPGA board** using **Verilog HDL**. The entire system is designed as **synthesizable RTL hardware**, including game control, input processing, snake movement, collision detection, food generation, score management, and VGA rendering.

The project demonstrates the application of fundamental **digital design and FPGA concepts**, including synthesizable RTL design, finite state machines, clock control, collision detection, pseudo-random generation, and real-time VGA graphics rendering.

---

## 📁 Demo & Full Documentation

* **🎥 Video Demo & 📄 Full Report:** [Access Google Drive Here](https://drive.google.com/drive/folders/1synUVY7UYeOes2UbBpon51IwVo9r3Kw-?usp=drive_link)

---

## ⚙️ Main Module Functions

The design is divided into multiple independent and synthesizable Verilog modules. Each module performs a specific function within the overall FPGA system.

| Module | Main Function |
|---|---|
| `snake` | Top-level module that integrates all submodules and connects the DE2 board inputs and outputs. |
| `clk_divider` | Generates the **25 MHz VGA pixel clock** from the 50 MHz system clock. |
| `vga_sync` | Generates VGA timing signals including **HSYNC, VSYNC, video_on, pixel_x, and pixel_y**, plus a **frame pulse** at the end of every VGA frame (~60 Hz) that paces the game. |
| `input_controller` | Synchronizes, debounces, and detects button presses to generate valid snake direction commands. |
| `game_fsm` | Controls the overall game flow through **S_IDLE, S_INIT, S_PLAY, S_PAUSE, and S_GAME_OVER** states. |
| `game_tick` | Generates the movement update timing for the snake and controls game speed according to predefined score levels. |
| `snake_controller` | Stores snake body coordinates, updates snake movement, handles direction changes, controls snake growth, and detects wall and self-collisions. |
| `food_generator` | Generates pseudo-random food positions using a **16-bit LFSR** and searches for a valid position inside the game area. |
| `score_counter` | Increments and stores the game score when food is consumed and converts the score for the 7-segment HEX displays. |
| `renderer` | Converts the current game state and object coordinates into RGB pixel data for rendering the snake, food, and the START, PAUSE and GAME OVER screens. |

---
## ✨ Key Hardware Features

* **VGA Display Output:** Generates VGA timing signals and renders the Snake Game at 640x480 resolution.
* **Modular Verilog Design:** The system is divided into independent modules for clock control, VGA sync, input handling, game logic, food generation, score counting, and rendering.
* **Finite State Machine Control:** The game flow is controlled by an FSM with states such as IDLE, INIT, PLAY, PAUSE, and GAME OVER.
* **On-board Button Control:** The snake direction is controlled using the DE2 push buttons.
* **Switch-based Game Control:** Start, Pause, Reset, and global reset are handled through on-board switches.
* **LFSR-based Food Generator:** Food positions are generated using a pseudo-random LFSR algorithm.
* **Collision Detection:** The system detects wall-collision and self-collision.
* **7-Segment Score Display:** The score is displayed using the DE2 HEX displays.
* **No Soft Processor Required:** The whole game logic is implemented directly in hardware using Verilog HDL.

---

## 🛠️ Hardware Requirements

* **FPGA Board:** Terasic DE2
* **FPGA Device:** Altera Cyclone II EP2C35F672C6
* **Display:** VGA monitor supporting 640x480 @ 60Hz
* **Input:** On-board push buttons and switches
* **Software:** Quartus II 13.0sp1 or compatible version

---

## 🎮 Controls

| Signal   | Function     |
| -------- | ------------ |
| `KEY[0]` | Move Right   |
| `KEY[1]` | Move Left    |
| `KEY[2]` | Move Up      |
| `KEY[3]` | Move Down    |
| `SW[0]`  | Start        |
| `SW[1]`  | Pause        |
| `SW[2]`  | Reset Game   |
| `SW[17]` | Global Reset |

> Note: The push buttons on the DE2 board are active-low, so the input signals are inverted inside the design.

---

## 🧩 Game FSM

The game flow is controlled by a finite state machine:

| State         | Description                       |
| ------------- | --------------------------------- |
| `S_IDLE`      | Waiting for the player to start   |
| `S_INIT`      | Initialize snake, score, and food |
| `S_PLAY`      | Main gameplay state               |
| `S_PAUSE`     | Pause the game                    |
| `S_GAME_OVER` | Game ends after collision         |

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

The game screen is divided into a **40 x 30 grid**, where each grid cell has a size of **16 x 16 pixels**.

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

### Simulation

`simulation/modelsim/tb_snake.v` is a self-checking testbench for the whole design. It checks the VGA line timing, start, movement in every direction, the 180-degree turn block, eating food and the score on HEX0, pause and resume, wall collision, starting a new game and the game reset. To keep the run short it lowers the debounce time and makes the snake move once per frame. It prints `PASS`/`FAIL` for every check and `ALL TESTS PASSED` at the end.

```sh
vlib work
vlog snake.v "Core & Control"/*.v "Display & Input"/*.v "Game Logic"/*.v simulation/modelsim/tb_snake.v
vsim -c tb_snake -do "run -all; quit -f"
```

---

## 📊 Resource Utilization

After synthesis on the Cyclone II EP2C35F672C6 FPGA:

| Resource                  |          Usage |
| ------------------------- | -------------: |
| Logic Elements            | 3,211 / 33,216 |
| Combinational Functions   | 3,185 / 33,216 |
| Dedicated Logic Registers | 1,045 / 33,216 |
| I/O Pins                  |       86 / 475 |
| Embedded Memory           |              0 |
| PLL                       |              0 |

The design uses only a small portion of the available FPGA resources, leaving room for future improvements such as sound effects, obstacles, high-score storage, or enhanced graphics.

---

## ✅ Results

* The Snake Game runs successfully on the DE2 FPGA board.
* The VGA output displays the game at 640x480 resolution.
* The player can control the snake using on-board push buttons.
* The system supports START, PLAY, PAUSE, and GAME OVER states.
* The score is displayed on the 7-segment LEDs.
* The design is fully implemented using Verilog HDL without using a soft processor.

---

## ⚠️ Limitations

* The graphics are still simple and grid-based.
* The maximum snake length is limited by `MAX_LEN`.
* The game speed changes only at fixed score levels.
* There is no sound effect.
* There is no high-score saving feature.
* The game does not support PS/2 keyboard or joystick control yet.

---

## 🔮 Future Improvements

* Add sound effects.
* Add high-score storage.
* Add obstacles and multiple difficulty levels.
* Improve the VGA graphics.
* Add a menu screen.
* Support PS/2 keyboard or joystick input.

---

## 👥 Authors

* **Lê Hưng Phát** - 23521139
* **Ngô Tiến Đạt** - 23520254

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