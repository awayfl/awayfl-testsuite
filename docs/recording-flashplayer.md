# Recording with Flash Player (recordFP)

recordFP records the baseline in the Adobe Flash Player **debug** projector (the release projector
does not write `trace()` output to `flashlog.txt`).

## Setup

The debugger and log locations are resolved in this order:

1. environment variables `FP_DEBUGGER_PATH` and `FP_LOGS_PATH`
2. `pathToFPDebugger` / `pathToFPLogs` in the gitignored `viewer.config.local.json` (created automatically when you save paths in the authoring UI's **Local Settings** dialog), falling back to `viewer.config.json` (committed as `""` so platform defaults apply)
3. platform defaults:

| platform | debugger | flashlog.txt |
| --- | --- | --- |
| Windows | `test_helpers/flashplayer_32_sa_debug.exe` | `%APPDATA%\Macromedia\Flash Player\Logs\flashlog.txt` |
| macOS | `/Applications/Flash Player Debugger.app/Contents/MacOS/Flash Player Debugger` | `~/Library/Preferences/Macromedia/Flash Player/Logs/flashlog.txt` |
| Linux | `test_helpers/flashplayer_debugger` | `~/.macromedia/Flash_Player/Logs/flashlog.txt` |

If the debugger is installed somewhere else, set the `FP_DEBUGGER_PATH` environment variable, save
it in the authoring UI's **Local Settings** dialog (which writes `viewer.config.local.json`), or
set `pathToFPDebugger` in `viewer.config.local.json`, for example
`"pathToFPDebugger": "/Users/me/Applications/Flash Player Debugger.app/Contents/MacOS/Flash Player Debugger"`
on macOS.

Relative paths are resolved against the project root. Enable trace logging with an `mm.cfg`
containing `TraceOutputFileEnable=1` (`ErrorReportingEnable=1` is useful too):

- Windows: `%USERPROFILE%\mm.cfg`
- macOS: `~/Library/Preferences/Macromedia/Flash Player/mm.cfg` or `~/mm.cfg`
- Linux: `~/mm.cfg`

## Steps

1. Put the SWF at `src/tests/<name>.swf` and set its `settings.json`.
2. `yarn viewer`, then press record (Flash Player) in the authoring UI, or call
   `GET /FlashRecorder?swf=<name>&port=8080`.
3. The debug projector opens the SWF. Close it when the SWF has finished.
4. The server reads `flashlog.txt` and writes `tests/<name>/FP_0/recordetData.json` (re-recording overwrites the existing `FP_*` folder).

With `onlyTraces: true` the SWF is loaded directly and all traces go into one frame.
With `onlyTraces: false` the server loads the shell `src/flashrecorder/flashrecorder.swf`.

If the debugger is not found, `/FlashRecorder` returns HTTP 500 with the path it tried and how to set
another location. The server keeps running.

## Known limitations

- `src/flashrecorder/Main.as` never reads the `settings` parameter, and `captureScreen()` is
  fully commented out, so Flash Player recordings contain no snapshots.
- On Linux the standalone "Adobe Flash Player 32,0,0,465" (`flashplayer`) is the release build and
  never writes `flashlog.txt`. Use the debug projector (`flashplayerdebugger`).
- For snapshot tests the recorder loads the shell by local file path, which the Linux projector
  rejects ("Invalid SWF file name").
