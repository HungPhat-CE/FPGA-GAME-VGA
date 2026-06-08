# 🕹️ FPGA Snake Game VGA

![FPGA](https://img.shields.io/badge/Platform-Altera_Cyclone_II-blue.svg)
![Language](https://img.shields.io/badge/Language-Verilog_HDL-orange.svg)
![Board](https://img.shields.io/badge/Board-Terasic_DE2-green.svg)
![Display](https://img.shields.io/badge/Display-VGA_640x480-green.svg)
![Status](https://img.shields.io/badge/Status-Completed-success.svg)

A hardware-based **Snake Game** designed in **Verilog HDL** and implemented on the **Terasic DE2 FPGA board** using the **Altera Cyclone II EP2C35F672C6** device.  
The game is displayed through **VGA 640x480 @ 60Hz** and controlled using the on-board push buttons and switches.

---

## 📁 Demo & Full Documentation

* **🎥 Video Demo & 📄 Full Report:** [Access Google Drive Here](https://drive.google.com/drive/folders/1synUVY7UYeOes2UbBpon51IwVo9r3Kw-?usp=drive_link)

---

## ✨ Key Hardware Features

* **VGA Display Output:** Generates VGA timing signals and renders the Snake Game at 640x480 resolution.
* **Modular Verilog Design:** The system is divided into independent modules for clock control, VGA sync, input handling, game logic, food generation, score counting, and rendering.
* **Finite State Machine Control:** The game flow is controlled by an FSM with states such as IDLE, INIT, PLAY, PAUSE, and GAME OVER.
* **On-board Button Control:** The snake direction is controlled using the DE2 push buttons.
* **Switch-based Game Control:** Start, Pause, Reset, and global reset are handled through on-board switches.
* **LFSR-based Food Generator:** Food positions are generated using a pseudo-random LFSR algorithm.
* **Collision Detection:** The system detects wall collision and self-collision.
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

## 📂 Project Structure

```text
FPGA-Snake-Game-VGA/
│
├── clk_divider.v          # Generate 25 MHz pixel clock and frame pulse
├── vga_sync.v             # Generate VGA timing signals and pixel coordinates
├── input_controller.v     # Handle buttons, switches, debounce, and direction control
├── game_fsm.v             # Control game states using FSM
├── game_tick.v            # Generate movement tick based on score
├── snake_controller.v     # Handle snake movement, growth, and collision detection
├── food_generator.v       # Generate pseudo-random food position using LFSR
├── score_counter.v        # Count score and drive 7-segment displays
├── renderer.v             # Render snake, food, background, and game states to VGA
├── snake.v                # Top-level module
│
├── Do_an.qpf              # Quartus II project file
├── Do_an.qsf              # Quartus II settings and pin assignment file
├── .gitignore             # Ignore generated Quartus/ModelSim files
└── README.md              # Project documentation
```

---

## 🎮 Controls

| Signal   | Function     |
| -------- | ------------ |
| `KEY[0]` | Move Right   |
| `KEY[1]` | Move Left    |
| `KEY[2]` | Move Down    |
| `KEY[3]` | Move Up      |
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

---

## 🚀 How to Run

1. Clone this repository to your local machine.
2. Open `Do_an.qpf` using **Quartus II**.
3. Make sure the top-level entity is `snake`.
4. Check the pin assignments in `Do_an.qsf`.
5. Compile the project using **Processing > Start Compilation**.
6. Program the generated `.sof` file to the DE2 board using **USB-Blaster**.
7. Connect a VGA monitor and use the buttons/switches to play the game.

---

## 📊 Resource Utilization

After synthesis on the Cyclone II EP2C35F672C6 FPGA:

| Resource                  |          Usage |
| ------------------------- | -------------: |
| Logic Elements            | 3,126 / 33,216 |
| Combinational Functions   | 3,086 / 33,216 |
| Dedicated Logic Registers | 1,055 / 33,216 |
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