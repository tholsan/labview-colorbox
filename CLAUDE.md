# CLAUDE.md

Color Picker Popup: a color picker for LabVIEW that replaces the built-in ColorBox control. Windows only.

## LabVIEW MCP

LabVIEW work goes through the LabVIEW MCP plugin and its `labview-*` agents. The working rules are
imported in `.claude\CLAUDE.md`.

## Files and line endings

- `.vi`, `.ctl`, `.lvclass`, `.png` are binary. Do not edit or diff them as text. `.lvproj`,
  `.lvlib` and `.ini` are text.
- The repository stores text with LF and the working tree uses CRLF (`.gitattributes`). Git Bash
  `sed -i` strips the CRs from CRLF files on this machine; use the Edit tool or `perl -pi -e`.

## Working agreements

- Do not commit unless asked. The user reviews and commits.
- Open work is in `docs\todo.md`.
