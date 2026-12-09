# Gaming Gauntlet

An EC311 project combining FPGA controls with three Python games:
Doom, Geometry Dash, and Tetris.

## Team Members

- Noah Nir
- James Peterson 
- Ryan Choi
- Aditiya Pasricha
- Patrick Lalonde

## Project Demo Video

## TODO: Insert the project demo video link here.
Title:
Description:

## Project Overview

Gaming Gauntlet demonstrates different features of the Nexys A7 FPGA
board through retro games. The FPGA processes buttons, microphone
audio, and accelerometer measurements, then sends game controls to
a computer over UART. Python runs the games and sends scoreboard
and completion information back to the FPGA.

| Game | Main Input | Function | Seven-Segment Display |
| --- | --- | --- | --- |
| Doom | Push buttons | Move, turn, and shoot | Player health |
| Geometry Dash | Microphone | Loud sounds trigger jumps | Attempt number |
| Tetris | Accelerometer | Tilt to move, rotate, and drop pieces | Score |

The microphone uses noise detection rather than speech recognition.
The accelerometer measures gravity to determine board tilt.

## How to Run

### Requirements

- Nexys A7-100T or compatible Nexys 4 DDR board
- USB micro data cable
- Windows computer with Python 3.11 or newer
- Vivado Hardware Manager for programming the FPGA
- Complete FPGA and Python folders, including game assets

The supplied bitstream targets FPGA part `xc7a100tcsg324-1`.

### Program the FPGA

1. Connect the board to the computer and turn it on.
2. Open Vivado Hardware Manager.
3. Select **Open Target → Auto Connect**.
4. Select **Program Device**.
5. Load `FPGA/Nexys_Arcade_Scoreboard.bit`.

To rebuild the bitstream from source, run this command from the
repository root in a Vivado command prompt:

    vivado -mode batch -source FPGA/build.tcl

### Set Up and Launch Python

1. Open the `Python` folder.
2. Run `SETUP.bat` to create a virtual environment and install dependencies.
3. Find the board's COM port in Windows Device Manager.
4. Update `COM_PORT` in `Python/settings.py` to match the board.
5. Keep `BAUD_RATE` set to `9600`.
6. Close any serial monitor or other application using that port.
7. Run `START_FPGA.bat`.

The Python dependencies are `pygame-ce` and `pyserial`.

### Select a Game

| Switch | Function |
| --- | --- |
| SW0 | Select Doom |
| SW1 | Select Geometry Dash and enable microphone jumps |
| SW2 | Select Tetris and enable tilt controls |
| SW15 | Increase microphone sensitivity |

Turn off SW0, SW1, and SW2 to return to the menu.
If several game switches are enabled, the lowest-numbered switch wins.

### Controls

**Doom**
- Up/down buttons: move forward/backward.
- Left/right buttons: turn.
- Center button: shoot.

**Geometry Dash**
- Make a loud sound near the microphone to jump.
- Up or center also triggers a jump.
- Use headphones so game audio does not trigger the microphone.

**Tetris**
- Hold the board still when enabling SW2 to calibrate its neutral position.
- Lower the left or right edge to move the piece.
- Lift the far edge to rotate.
- Dip the far edge to hard drop.
- Toggle SW2 off and on to recalibrate.
- Buttons also support movement, rotation, soft drop, and hard drop.

**General**
- Escape: quit.
- F6: clear completion progress.

### Run Without the FPGA

Run `Python/START_KEYBOARD.bat` after setup.

- F1: Doom
- F2: Geometry Dash
- F3: Tetris
- F4: return to the menu

| Game | Keyboard Controls |
| --- | --- |
| Doom | WASD to move, mouse to aim, left click to shoot |
| Geometry Dash | Space, Up, W, or left click to jump |
| Tetris | Left/right to move, Up or X to rotate, Z to rotate backward, Down to soft drop, Space to hard drop |

## Code Structure

The repository contains two main folders:

- `FPGA/`: Verilog modules, constraints, testbenches, and bitstream.
- `Python/`: game application, serial communication, and game assets.

### FPGA Files

| File | Purpose |
| --- | --- |
| `arcade_switches.v` | Top-level module connecting inputs, game selection, UART, LEDs, and scoreboard. |
| `input_filter.v` | Synchronizes and debounces physical buttons and game switches. |
| `pdm_microphone.v` | Generates the microphone clock and converts PDM data into audio samples using a CIC filter. |
| `noise_jump_detector.v` | Detects loud sounds relative to background noise and generates jump events. |
| `adxl362_spi.v` | Configures and reads the accelerometer through SPI. |
| `tilt_controls.v` | Calibrates, smooths, and converts tilt measurements into game controls. |
| `tetris_motion_input.v` | Connects the accelerometer driver and tilt controls for Tetris. |
| `uart_transmitter.v` | Sends control bytes to Python. |
| `uart_receiver.v` | Receives bytes from Python. |
| `scoreboard_receiver.v` | Decodes scoreboard packets for the selected game. |
| `seven_segment_score.v` | Drives and multiplexes the eight-digit display. |
| `Nexys_4_DDR_Arcade.xdc` | Defines board pin assignments and clock constraints. |
| `build.tcl` | Builds the bitstream using Vivado. |
| `tb_*.sv` | Testbenches for hardware simulation. |
| `tools/monitor_uart.py` | Diagnostic utility for inspecting serial controls. |

### Python Files

| File or Folder | Purpose |
| --- | --- |
| `main.py` | Starts the application. |
| `arcade.py` | Main loop that reads input, switches games, updates gameplay, and draws frames. |
| `controller.py` | Handles serial input and sends scoreboard and completion messages. |
| `controls.py` | Defines control bits and game-selection priority. |
| `settings.py` | Stores COM port, baud rate, frame rate, and game settings. |
| `game_select.py` | Creates the selected game. |
| `scoreboard.py` | Formats health, attempts, and score into packets. |
| `progress.py` | Tracks completion and sends LED commands. |
| `menu.py` | Draws the game-selection menu. |
| `graphics/` | Shared visual styles and drawing helpers. |
| `games/doom/` | Doom gameplay, rendering, enemies, controls, and assets. |
| `games/geometry_dash/` | Geometry Dash gameplay, physics, levels, drawing, and sound. |
| `games/tetris/` | Tetris board, pieces, scoring, controls, and drawing. |
| `requirements.txt` | Lists Python dependencies. |
| `SETUP.bat` | Installs dependencies in a virtual environment. |
| `START_FPGA.bat` | Starts the application with FPGA controls. |
| `START_KEYBOARD.bat` | Starts the application with keyboard controls. |

## Communication and Feedback

The FPGA and Python communicate at **9600 baud using 8N1**:
eight data bits, no parity, and one stop bit.

The FPGA sends one control byte every 5 milliseconds. Bits 0–2
represent game switches, and bits 3–7 represent Up, Down, Left,
Right, and Center.

Python sends the selected game's display value back to the FPGA:
Doom health, Geometry Dash attempts, or Tetris score.

Completion LEDs remain lit until cleared:

- LED0: Doom completed.
- LED1: Geometry Dash completed.
- LED2: Tetris completed.
- LED4: microphone jump indicator.

## Troubleshooting

- **COM port not found:** Check the USB connection and update
  `COM_PORT` in `settings.py`.
- **Access denied:** Close serial monitors or other running copies
  of the game using the same port.
- **Blank scoreboard:** Use the matching scoreboard bitstream and
  Python application.
- **Unexpected microphone jumps:** Use headphones, reduce background
  noise, or turn off SW15.
- **Incorrect tilt response:** Toggle SW2 off and on while holding
  the board still to recalibrate.

Sensor filtering, serial transmission, and the game frame rate all
contribute to input latency. The microphone detector uses a cooldown
to prevent one sound from producing repeated jump events.
