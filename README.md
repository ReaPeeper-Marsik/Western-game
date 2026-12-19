# Western Game

A pseudo-3D raycaster-style game set in an open desert: cacti, rocks and tumbleweeds, wind, horizon haze and a living world.

Built with [LÖVE 11.5](https://love2d.org/) (Lua).

## Features

- Pseudo-3D desert with a per-pixel sand shader and horizon haze
- Objects grounded on the sand with soft shadows
- Tumbleweeds that roll with the wind and hop along the way
- Dust drifting with the wind and a scrolling sky
- Momentum-based movement with collisions against obstacles
- Optional camera bob while walking
- Radar in the top-left corner
- Procedurally generated music if no custom track is found
- Regenerate the world with `N`

## Controls

| Key | Action |
|---|---|
| `W` `A` `S` `D` | Move |
| Mouse / `←` `→` | Look around |
| `R` / `F` or `↑` / `↓` | Tilt camera |
| `C` | Reset tilt |
| `N` | New world |
| `B` | Toggle camera bob |
| `M` | Pause / resume music |
| `F11` | Toggle fullscreen / windowed |
| `Esc` | Quit |

## Running the Game

1. Install LÖVE 11.5: https://love2d.org/
2. Clone the repository:
   ```bash
   git clone https://github.com/<your-username>/<repo-name>.git
   ```
3. Run the game in one of these ways:
   - drag the project folder onto `love.exe` (Windows);
   - or from a terminal, inside the project folder:
     ```bash
     love .
     ```

## Project Structure

```
.
├── conf.lua          # LÖVE window and module settings
├── main.lua          # all game logic and rendering
├── font/             # fonts (PT Serif)
│   ├── PTSerif-Regular.ttf
│   ├── PTSerif-Bold.ttf
│   └── OFL.txt
├── images/           # (optional) sprites and sky
└── music/            # (optional) background music
```

The `images/` and `music/` folders are optional: if the files are missing, the game uses fallback sprites drawn in code and procedurally generated music.

### Expected Files

- `images/skybox.png` or `images/sky.png` — sky (seamless panorama)
- `images/k1.png`, `images/k2.png` — cacti
- `images/stone.png` — rocks
- `images/pp.png` — tumbleweed
- `music/western.ogg` (or `.mp3`, `.wav`) — background music; any other audio file in `music/` also works

The font is looked up in `font/`, then `fonts/`, then the project root. If it isn't found, LÖVE's default font is used.

## License

Game code: `<specify license>`.

The PT Serif font is distributed under the SIL Open Font License 1.1; the license text is in `font/OFL.txt`.
