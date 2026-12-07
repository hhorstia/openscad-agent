# OpenSCAD Agent

A Claude Code-powered 3D modeling agent environment for creating 3D printable designs using OpenSCAD.

## Overview

This project provides an AI-assisted workflow for designing 3D models through natural language. Describe what you want to create, and the agent will iteratively generate OpenSCAD code, render previews, and refine the design based on your feedback.

## Features

- **Natural language 3D modeling**: Describe objects in plain English and get OpenSCAD code
- **Iterative refinement**: Each design iteration is versioned (e.g., `model_001.scad`, `model_002.scad`)
- **Visual feedback loop**: Automatic PNG rendering lets the agent see and self-correct its work
- **Geometry validation**: STL export flags non-manifold geometry and other warnings that OpenSCAD reports

## Requirements

- [Claude Code](https://claude.ai/claude-code) CLI
- [OpenSCAD](https://openscad.org/) installed locally

## Usage

Start Claude Code in this directory and use the `/openscad` skill:

```
/openscad make a phone stand
```

The agent will:
1. Create `phone_stand_001.scad` with an initial design
2. Render `phone_stand_001.png` to preview the result
3. Evaluate the design and iterate if needed
4. Continue refining until the design meets your requirements
5. Export to STL with geometry validation when ready

## Skills

| Skill | Description |
|-------|-------------|
| `/openscad` | Create versioned OpenSCAD files with automatic rendering and iteration |
| `/preview-scad` | Render any `.scad` file to PNG for visual inspection |
| `/export-stl` | Convert finalized `.scad` files to STL with geometry validation |

### Workflow

```
/openscad → /preview-scad → /export-stl
    ↑______________|              ↓
    (iterate until correct)   Geometry validation
                                  ↓
                            Ready for slicer
```

## File Structure

```
.
├── .claude/
│   └── skills/
│       ├── openscad/          # Main modeling skill
│       ├── preview-scad/      # PNG rendering skill
│       └── export-stl/        # STL export with validation
├── models/                    # One folder per design project (gitignored)
│   └── <project>/             # .scad versions, previews and exports
├── tests/                     # Tests for the skill scripts
└── CLAUDE.md                  # Agent instructions
```

Design files go in `models/<project>/`, for example `models/phone_stand/`. The whole `models/` folder is gitignored,
so designs never end up in the tooling's history. If you want to keep a project's history, make its folder a git
repository of its own.

## Testing

The skill scripts have tests that run against a stub `openscad`, so OpenSCAD does not need to be installed:

```bash
tests/run-tests.sh
```

The scripts use the `OPENSCAD` environment variable, when set, as the path to the OpenSCAD binary.

## Example Session

```
> /openscad make a mini piano

Creating mini_piano_001.scad...
[renders preview]
The initial design has basic keys but looks toy-like.

> make it more realistic

Creating mini_piano_002.scad...
[renders and compares with 001]
Added rounded edges, proper proportions, and pedals.

> the keys are too hidden

Creating mini_piano_003.scad...
[renders and compares]
Recessed the upper cabinet so the keyboard is more visible.

> export it

Exporting mini_piano_003.stl...
STATUS: PASSED - OpenSCAD reported no geometry warnings
RESULT: Export successful
```

## Roadmap

Planned improvements are listed in [ROADMAP.md](ROADMAP.md).

## License

MIT. See [LICENSE](LICENSE).
