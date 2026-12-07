**English** | [Tiếng Việt](README.vi.md)

# DWG Preview Handler for Outlook (classic)

View `.dwg` and `.dxf` attachments directly in the Outlook reading pane, the same way PDF attachments are previewed. It is a Windows Preview Handler, not an Outlook add-in, so it also works in File Explorer's preview pane.

## Requirements
- Windows 10/11 and **Outlook classic** (developed and tested with Outlook 2019, 64-bit)
- .NET Framework 4.7.2 or later, Microsoft Edge WebView2 Runtime
- Administrator rights to install
- To build from source: Node.js 22 or later and an Internet connection

It does **not** work in new Outlook, Outlook on the web, Outlook for Mac or mobile, because they do not support Windows Preview Handlers.

## Install
**From a release (no build needed):**
1. Download `DwgPreview-vX.Y.Z.zip` from [Releases](../../releases). Do not use "Source code (zip)", it has no built files.
2. Right-click the zip > Properties > tick **Unblock** (if shown) > OK, then extract it.
3. Close Outlook, run `install.cmd` and choose **Yes** at the administrator prompt.
4. Open Outlook and click a `.dwg` attachment.

**From source:** run `build.cmd` first, then `install.cmd`.

Uninstall: close Outlook and run `uninstall.cmd`.

## Safety
- Registers only for `.dwg` and `.dxf`. It does not change the PDF previewer or any Outlook add-in.
- If another product already previews DWG/DXF, `install.cmd` asks before replacing it, and `uninstall.cmd` restores it.
- Runs in its own `prevhost.exe` process (own AppID), so a hang or crash does not affect other previewers. It never kills shared processes.
- `check.cmd` lists the current previewers and Outlook add-ins (read-only). `install.cmd` prints what it changed.
- If a file is in use, the installer stops without changing anything. Close Outlook and Explorer preview panes, or restart Windows, then run it again.
- Create a restore point before installing on an important machine.

## Troubleshooting
| Symptom | What to do |
|---|---|
| "no previewer installed" | Run `install.cmd` again as administrator, then restart. In Outlook: File > Options > Trust Center > Trust Center Settings > Attachment Handling > Attachment and Document Previewers, "DWG Preview Handler" must be ticked |
| Still not working | Run `diagnose.cmd` and `log.cmd`, then read `diag.txt` and `report.txt` (they may contain your Windows user name) |

More detail: [GUIDE.txt](GUIDE.txt) (English), [HUONG-DAN.txt](HUONG-DAN.txt) (Vietnamese).

## Limitations
- Drawings are rendered by an open-source library, not AutoCAD. Some objects, fonts, hatches or blocks may look different or be missing, and very large files may not open. Always use AutoCAD for accurate checking.
- The viewer may download fonts from the Internet (cdn.jsdelivr.net), so text can differ offline.
- The release files are not code-signed, so Windows may show a warning.

## License
GPL-3.0, because it uses LibreDWG. See [LICENSE](LICENSE).
