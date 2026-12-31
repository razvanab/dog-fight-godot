# STORM: First Lightning

**STORM: First Lightning** is a 3D arcade flight-combat prototype built with **Godot Engine 4.8**. It is a fan-made mechanics study inspired by the gameplay ideas of [storm.game](https://storm.game/), focused on flying a jet, engaging enemy drones, avoiding incoming missiles, and building pilot progression through repeated combat sessions.

This project is an experimental game prototype rather than a finished commercial release. Its environment and aircraft are assembled largely from procedural and placeholder 3D geometry, with the intention that models and visual assets can be replaced or expanded.

## What is in the game?

- **Jet flight:** Take off from a runway, accelerate, steer with the mouse, manage speed, and fly around an island training area.
- **Combat:** Fight waves of enemy drones using the aircraft's cannon and missiles.
- **Missile threats and evasion:** React to enemy missile locks and use an evasive snap roll to try to break incoming missile tracking.
- **Practice range:** Fly over an ocean environment with islands, clouds, a runway, a hangar, and a control tower. Enemy waves provide ongoing combat encounters.
- **Pilot progression:** Earn experience and credits, gain levels, and track kills, deaths, kill/death ratio, best streak, and waves cleared.
- **Hangar and upgrades:** Spend earned credits on aircraft upgrades and configure available kill-streak rewards.
- **Settings:** Adjust gameplay settings, including mouse sensitivity.
- **Flight HUD:** Monitor speed, altitude, ammunition, missiles, boost, warnings, radar, and combat feedback.
- **Camera views:** Switch between available camera perspectives, including a cockpit-oriented view.
- **Audio feedback:** Sound effects cover actions and events such as weapons, impacts, warnings, explosions, and interface interactions.

## Controls

The current gameplay bindings are:

| Input | Action |
| --- | --- |
| Mouse | Steer the aircraft |
| **Shift** | Throttle / accelerate for takeoff |
| **X** | Brake |
| **Left mouse button** | Fire cannon |
| **Right mouse button** | Fire missile |
| **Space** | Evasive snap roll |
| **C** | Change camera view |
| **1 / 2** | Activate the corresponding available streak reward |
| **Esc** | Pause / open the pause menu |

The snap roll is a timed evasive maneuver. For the best chance of avoiding a missile, use it when an incoming missile is close enough for the dodge window to matter. The maneuver has a cooldown.

Mouse steering sensitivity can be adjusted in the Settings menu.

## Getting started

### Requirements

- [Godot Engine 4.8](https://godotengine.org/) or a compatible Godot 4.8 build.
- A desktop system capable of running Godot's **Forward+** renderer.

### Run the project

1. Clone or download this repository.
2. Open Godot Engine's Project Manager.
3. Choose **Import** and select the repository's `project.godot` file.
4. Open the project and run it with **F6/F5** or the editor's Play button (the configured main scene is the main menu).

The project starts at the main menu. Choose **FLY** to enter the practice range. The **HANGAR** and **SETTINGS** menus are also available from the main menu and during a paused session.

## Project structure

```text
.
├── assets/
│   └── sfx/              # Sound effects
├── autoload/
│   ├── game_state.gd     # Shared game state, input bindings and progression
│   └── sfx.gd            # Sound-effect helper
├── scenes/               # Godot scenes for the game and gameplay objects
├── scripts/
│   ├── jet.gd            # Player aircraft and flight/combat behaviour
│   ├── practice.gd       # Practice world, waves and session flow
│   ├── drone.gd          # Enemy drone behaviour
│   ├── missile.gd        # Missile behaviour
│   ├── bullet.gd         # Projectile behaviour
│   ├── hud.gd            # Gameplay HUD and menus/overlays
│   ├── camera_rig.gd     # Camera modes and movement
│   ├── radar.gd          # Radar display
│   ├── settings_menu.gd  # Settings interface
│   ├── upgrade_menu.gd   # Hangar and upgrade interface
│   └── model_builder.gd  # Procedural placeholder geometry helpers
└── tests/                # Gameplay and UI test scenes/scripts
```

## Technology

- **Engine:** Godot Engine 4.8
- **Language:** GDScript
- **Rendering:** Forward+
- **Gameplay:** Godot 3D nodes, physics bodies, collision shapes, input actions, and scene-based composition
- **Audio:** WAV sound effects loaded through the project's audio helper

## AI-assisted development

**This project was made with the assistance of AI.** AI tools were used to help generate and develop parts of the code, gameplay systems, interface, and project documentation. The project is therefore an AI-assisted game-development experiment, with human direction and iteration guiding its features and changes.

AI assistance does not mean every feature is guaranteed to be bug-free or fully tested. The project is a work in progress; review and test the code and gameplay before relying on it or building on top of it.

## Project status

This is a prototype / mechanics study. Visuals use placeholder and procedurally generated geometry in several places, and gameplay balance and behaviour may change as development continues. Contributions, bug reports, and suggestions are welcome.

## Inspiration and attribution

The project describes itself in-game as a fan-made mechanics study of **storm.game**. It is not presented as an official game or an official product of the original game's creators.

## License

This repository is released under the [MIT License](LICENSE).
