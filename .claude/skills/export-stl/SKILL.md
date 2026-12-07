---
name: export-stl
description: Export OpenSCAD (.scad) files to STL format with geometry validation. Flags non-manifold, self-intersection and other warnings that OpenSCAD reports during export.
allowed-tools:
  - Bash("${CLAUDE_SKILL_DIR}/scripts/export-stl.sh" *)
  - Read
---

# Export STL Skill

Convert OpenSCAD files to STL format for 3D printing with automatic geometry validation.

## When to Use

Use this skill after:
1. The design has been iterated and looks correct in PNG previews
2. You're ready to export for 3D printing

## Usage

Run it from the project folder that holds the `.scad` file; the STL is written there.

```bash
"${CLAUDE_SKILL_DIR}/scripts/export-stl.sh" <input.scad> [options]
```

### Options

- `--output <path>` - Custom output path (default: `<input>.stl`)
- `--binary` - Export binary STL (smaller file, default)
- `--ascii` - Export ASCII STL (human-readable)
- `-D <var=value>` - Override a variable in the .scad file, passed straight to OpenSCAD (repeatable). Use it to export a model's alternate modes with the same validation, e.g. `-D 'mode="fit_test"' --output model_fit_test.stl`

## Geometry Validation

During export, the script scans OpenSCAD's output for warnings about common printability issues:

- **Non-manifold geometry** - Mesh has holes or edges shared by more than 2 faces
- **Self-intersecting geometry** - Parts of the model overlap incorrectly
- **Degenerate faces** - Zero-area triangles that can cause slicer issues
- **Any other OpenSCAD warning** - Shown so it can be reviewed

The script does not inspect the mesh itself, so a PASSED status means OpenSCAD reported no warnings, not that the mesh is guaranteed to be watertight. Check the model in your slicer before printing.

If issues are detected, the export still completes but warnings are shown with guidance on how to fix them. If OpenSCAD fails, the script exits with an error even if an older STL file exists.

## Example

After `phone_stand_003.scad` looks good in preview:

```bash
"${CLAUDE_SKILL_DIR}/scripts/export-stl.sh" phone_stand_003.scad
```

Output:
```
--- Geometry Validation ---
STATUS: PASSED - OpenSCAD reported no geometry warnings
- Check the model in your slicer before printing
```

## Workflow Integration

```
/openscad → /preview-scad → /export-stl
                              ↓
                     Geometry validation
                              ↓
                     Ready for slicer
```

## Fixing Common Issues

If validation reports problems:

- **Non-manifold**: Ensure all shapes are closed solids, avoid 2D shapes in 3D context
- **Self-intersect**: Use `union()` to properly combine overlapping shapes
- **Degenerate**: Check for very thin features, increase `$fn` for curves

## Notes

- Binary STL is recommended (smaller files, faster to process)
- The export performs a full render, so complex models may take time
- Triangle count is reported for estimating slice complexity
