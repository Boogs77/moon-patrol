# Moon Patrol cabinet: power and artwork controller

Turns a MAME arcade cabinet (PC + CRT TV) on and off from Home Assistant or a voice
assistant, and shows the artwork of the running game. No custom PCB: a NodeMCU (ESP8266) and an
off-the-shelf 2-relay board.

> **Status: not tested.** This is a clean redesign of a controller that runs in a real cabinet.
> The firmware has not been compiled, the PC program has only had a dry run without a serial
> port, and the wiring has not been built. No tests are planned: it is published as a reference.

## Contents

| Path | What it is |
|---|---|
| [docs/wiring.svg](docs/wiring.svg) | electrical diagram |
| [docs/assembly.svg](docs/assembly.svg) | assembly layout |
| [esphome/moon-patrol.yaml](esphome/moon-patrol.yaml) | ESPHome firmware |
| [esphome/arcade-art.js](esphome/arcade-art.js) | artwork on the board's web page |
| [pc/cabinet-link.ps1](pc/cabinet-link.ps1) | program on the cabinet PC (serial link) |

![Wiring](docs/wiring.svg)

## Parts

- NodeMCU v2 (ESP8266)
- 2-channel relay board, 5 V coils, opto-isolated, active low, with a VCC / JD-VCC jumper
- 5 V supply, 1 A or more, powered even when the cabinet is off
- USB-TTL serial adapter with 3.3 V logic
- Insulated enclosure, fuse holder and fuse, mains terminals, strain reliefs
- Wires, and a 2-wire Y lead for the motherboard power button header

## Connections

| From | To | Purpose |
|---|---|---|
| 5 V supply +5 V | NodeMCU VIN, relay JD-VCC | power |
| 5 V supply GND | NodeMCU GND | |
| NodeMCU 3V3 | relay VCC | opto-coupler side |
| NodeMCU GND | relay GND | |
| NodeMCU D5 | relay IN1 | PC power button |
| NodeMCU D2 | relay IN2 | TV mains |
| Adapter TXD | NodeMCU D7 | serial data from the PC |
| Adapter GND | NodeMCU GND | |
| K1 COM, NO | motherboard PWR_SW | parallel to the case button |
| K2 COM, NO | TV live wire, after the fuse | switches the TV |

![Assembly](docs/assembly.svg)

## Safety

**K2 switches 230 V mains, which can kill.** Have it wired or checked by a qualified person.

- Switch the live wire only, after a fuse. Neutral and earth go straight through.
- Closed insulated enclosure, strain relief on every mains cable, mains kept apart from low
  voltage.
- A CRT draws a high current at switch-on (degaussing coil), often more than small relay boards
  tolerate. Check the TV's rating; a contactor driven by K2 is the safer choice.
- K1 goes to the PC motherboard and sits next to K2 on the same board. Check the clearance between
  their tracks and terminals, or use two separate relay modules.

## How it works

1. The PC program sends `#ON` every 5 seconds. While these arrive, the board considers the PC on;
   after 15 seconds of silence, off. No ping and no LED sensing.
2. The TV follows that state: it switches on when the PC is alive and off when it stops.
3. Turning **Moon Patrol** on or off presses the PC power button (1 second pulse) only if the
   state needs to change. Further presses are ignored for 60 seconds.
4. When a MAME game starts, the program sends `<short_name>;<title>`; when it ends,
   `nothing_ingame;rom_selection`. It repeats the line every 30 seconds, so a restarted board
   catches up.
5. The board publishes the short name as **Pic Moon Patrol** and the title as **Rom Moon Patrol**.

Known limits: if the program on the PC is not running, "on" while the PC is already on presses the
button and shuts it down. The same can happen if the PC takes more than 60 seconds to send its
first `#ON` and "on" is pressed again. After a board restart the TV stays off until the next
`#ON`.

## Setup

### Board

1. Copy `moon-patrol.yaml` and `arcade-art.js` into the ESPHome folder of Home Assistant.
2. Add the entries of `secrets.yaml.example` to your `secrets.yaml`, with your own values.
3. Flash the first time over USB, **before** connecting the 5 V supply. Later updates go over
   Wi-Fi.
4. Add the device in Home Assistant (ESPHome integration).
5. Test with the relay board powered and nothing connected to the contacts.

### PC

1. Windows: power button = *Shut down*; never sleep or hibernate. If a front-end blocks the
   shutdown, set `AutoEndTasks=1` under `HKCU\Control Panel\Desktop` (running programs are then
   closed by force, so unsaved settings can be lost).
2. Copy `cabinet-link.ps1` to `C:\serial\` and find the COM port of the adapter.
3. Optional, for game titles: `mame64.exe -listfull > C:\serial\games.txt`.
4. Try it without hardware while a game runs:
   `powershell -ExecutionPolicy Bypass -File C:\serial\cabinet-link.ps1 -DryRun`
5. Start it at boot (administrator prompt):

```
schtasks /create /tn CabinetLink /sc onstart /ru SYSTEM /tr "powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\serial\cabinet-link.ps1 -Port COM3 -GameList C:\serial\games.txt"
```

The default task settings stop it after 72 hours of continuous running; change that in Task
Scheduler if the cabinet stays on longer.

`cabinet-link.ps1` replaces an older setup made of a MAME pre/post batch file calling SerialSend
plus a separate heartbeat script. Remove those, or two programs will compete for the port.

## Artwork

The web page of the board shows marquee, screenshot and cabinet of the running game, taken from
[Arcade Database](https://adb.arcadeitalia.net) by **motoschifo**, used here with permission.
Conditions: credit source and author, tell the author you use it, one connection at a time. If
you copy this project, ask for your own permission.

Picture addresses, usable also in Home Assistant templates or generic cameras:

```
https://adb.arcadeitalia.net/media/mame/machines/<short_name>/marquee
https://adb.arcadeitalia.net/media/mame/machines/<short_name>/ingame
https://adb.arcadeitalia.net/media/mame/machines/<short_name>/cabinet
```

Preview without a game: `http://<board-address>/?demo=mpatrol`.

## Differences from the controller installed in the cabinet

| | Installed | This design |
|---|---|---|
| PC relay pin | D4 (restarts of the board may press the button) | D5 |
| Serial input | RX | D7, through a separate adapter |
| PC software | batch files + SerialSend + heartbeat script | one script |

The separate adapter with DTR and RTS unconnected is also meant to stop the board restarting when
the PC boots; the cause of those restarts has not been proven.

## License

Code, diagrams and text: [MIT](LICENSE). The artwork from Arcade Database is **not** covered: it
belongs to its owners and needs your own permission.
