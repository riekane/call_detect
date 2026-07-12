# CallDetect_tool

A MATLAB tool for marking big brown bat echolocation calls in multi-channel microphone recordings. Built for a multi-channel array covering a 6 m × 7 m flight room, where the bat moves around during a trial and no single microphone stays closest to it throughout. Given a raw multi-channel recording, the tool automatically detects candidate calls, lets you review, threshold, and edit them in an interactive GUI, and saves a per-call table (timing and which channel picked it up) for downstream analysis. This tool is not meant to replace the need for manual review and annotation, and thus allows manual overwriting of the automated detections.

## Requirements

- MATLAB 2023
 - Signal Processing Toolbox: This is the one toolbox the active marking workflow actually depends on, for:
  - `designfilt` / `filtfilt` — the bandpass filter (`+detect/bandpass3.m`)
  - `hilbert` — envelope computation (`+detect/buildAutoChannelEnvelope.m`, `+gui/initState.m`, `+gui/onChangeChannel.m`)
  - `spectrogram` — the spectrogram panel (`+gui/drawSpec.m`)


## Setup

1. Add this folder (and its `+detect`, `+gui`, `+db` subfolders come along automatically as MATLAB packages — don't add *them* individually to the path, just this parent folder).
2. Open `Call_detect.m` and edit the two path constants near the top to match your system:
   - `DEFAULT_DATA_FOLDER` — where raw combined-trial recordings live
   - `BASE_DETECT_FOLDER` — where finished `_detected.mat`/`.csv` files get saved
3. Run `Call_detect()`.

### Input file format

A mat. file containing (name: structure|description):
'sig':  [Nsamp × Nch] double | Multi-channel microphone data for a trial|
'fs':  scalar | Sample rate in Hz (defaults to 250,000 if the file doesn't have it) |

Expected at: `{DEFAULT_DATA_FOLDER}\{bat}\{YYYYMMDD}\Mic_data\Combined_trial_data\T{7-digit-trial}_combined.mat`. If a file matching that pattern exists, it's loaded automatically from the trial number you type in Step 0; otherwise you'll get a file picker.

## Folder structure

```
CallDetect_tool/
├── Call_detect.m        entry point — run this
├── README.md            this file
├── +detect/              signal-processing + detection algorithms (no GUI code)
├── +gui/                 the interactive review GUI (windows, callbacks, drawing)
└── +db/                  SQLite export (not currently wired up — see below)
```

MATLAB "+" folders are packages: functions inside are called as `detect.functionName(...)` or `gui.functionName(...)` rather than being on the bare path. This is why you add the *parent* folder to your path, not the `+detect`/`+gui`/`+db` folders themselves.

## Workflow

Running `Call_detect()`
 walks you through four steps per file:
**Step 0 — Metadata.** Enter bat ID, date, trial number, condition, and catch-trial flag. "Auto-fill T & Humidity" pulls temperature/humidity from a master metadata CSV if available. Your last-used values and condition list are remembered between sessions.

**Step 1 — Starting display channel.** Pick which channel to look at first when the review GUI opens. This is purely a starting point for your own inspection — it has no effect on detection (see the mechanism section below for why).

**Step 2 — Threshold + minimum IPI.** The tool builds one continuous detection signal by automatically following the loudest channel around the room (see below), shows it as a dB-above-noise-floor trace, and lets you set an amplitude threshold and a minimum inter-pulse interval by clicking on the plot or typing values. Detected calls (red dots) update live as you adjust these.

**Step 3 — Review.** Three windows open together:
- **Main window** — an overview strip (dB envelope + call markers, matching whichever channel you're viewing), a spectrogram, and a waveform, all pan/zoom-synced.
- **Call list** — a table of kept calls. Click a row to jump to that call. Buttons: **Add** (click the waveform to mark a new call), **Delete** (remove the selected call), **Remove Range** (drag a box on the waveform to delete every call inside it), **Toggle** (force-keep a call the threshold would otherwise reject, or un-force it).
- **All Channels** — every channel stacked, with the currently-viewed one highlighted, so you can see at a glance which mic is you are on.

Clicking OK asks whether the trial is fully annotated ("Done") or not ("In Progress") and saves accordingly.

## How call detection works

The core problem this tool solves: with 24 mics spread across a 6×7 m room and a bat that moves, no single fixed "detection channel" stays representative for an entire trial — a mic that's loudest when the bat is in one corner may pick up almost nothing once it flies to the other side.

**1. Build one composite detection signal (`detect.buildAutoChannelEnvelope.m`).**
Before you see anything, the tool bandpass-filters and computes a Hilbert-envelope (in dB) for every channel, then slides through the recording in short time bins (default 0.5 s, configurable via `opts.chSelectBin_s`). In each bin, it picks whichever channel is loudest — provided that channel clears its own noise floor by a margin (`opts.chSelectMinPeakAboveNoise_dB`); if no channel clears the bar, the bin doubles in length and tries again, so genuinely quiet stretches don't force a bad pick. Consecutive bins that pick the same channel are merged, and every channel-change boundary is refined by searching a short window (`opts.chSelectSearchRadius_s`) around it for the quietest sample — so the splice never cuts through the middle of a call. The result is a single continuous envelope that automatically follows the bat around the room, plus an audit log (which channel "won" each segment) that gets saved with the output.

**2. Threshold + duration/separation filtering (`detect.detectCalls_dB.m`).**
Given that composite envelope, a candidate call is any stretch that rises above `noise floor + your threshold (dB)`. Short gaps get merged, candidates below a minimum duration are dropped, and candidates closer together than your minimum IPI are collapsed.

**3. Interactive review.** Every candidate is tagged with whichever channel was "winning" at its onset (`channel_marked`) — this is the per-call channel of record, not a single global setting. In the GUI you can switch which channel you're *looking at* freely without affecting any of the above; detection, thresholding, and keep/reject decisions always evaluate against the frozen composite envelope, never whatever channel happens to be on screen. This keeps call counts and keep/reject status stable regardless of which channel you're inspecting.

**What's deliberately not computed here:** per-call spectral features (peak frequency, bandwidth, FM slope, peak amplitude). A single mic's recording of a call isn't necessarily representative of the call the bat actually produced — that depends on mic distance/orientation — so this tool only handles timing and channel assignment. Frequency/amplitude analysis is meant to happen at a later stage, ideally combining information across channels. The feature-extraction functions in `+detect/` for that future stage already exist (see below) but aren't called by the current workflow.

## File-by-file reference

### Root

| File | Role |
|---|---|
| `Call_detect.m` | Entry point. Drives the four-step workflow, loads the input file, calls the detection/GUI pipeline, assembles and saves `{trial}_detected.mat` and `.csv`. |

### `+detect/` — signal processing & detection (no GUI dependencies)

| File | Role |
|---|---|
| `defaultOpts.m` | Central defaults for every tunable parameter (bandpass range, envelope smoothing, channel-selection bin/search/margin, min call duration/separation, spectrogram window settings, etc.). Start here to change tool-wide behavior. |
| `buildAutoChannelEnvelope.m` | The auto-channel-following composite envelope described above — the heart of the detection redesign. |
| `detectCalls_dB.m` | Threshold + gap-merge + min-duration + min-separation candidate detection on a dB envelope. |
| `callDetectGUI.m` | Thin wrapper that hands the composite envelope and options to the GUI package and returns the accepted calls. |
| `deriveCallTable_full.m` | Builds the final per-call table (timing, channel, duration, metadata) used for the CSV and `A.callTable`. |
| `bandpass3.m` | IIR bandpass filter (zero-phase via `filtfilt`) applied before envelope computation. |
| `plotDecimated.m` | Peak-preserving min/max decimation for plotting long waveforms without plotting every sample. |
| `clearROIs.m` | Utility to delete leftover ROI graphics/listeners between redraws. |
| `refineCallBounds.m` | Hysteresis-based on/off refinement for a single call given its envelope. Reserved for future use — not currently called. |
| `feature_ridgeFreqs.m` | Ridge-tracking start/end/min/max frequency estimation from a spectrogram. Reserved for the deferred per-call feature stage. |
| `ridgeStartEndFreqFromSpec.m`, `minMaxFreqFromSpec.m` | Spectrogram-ridge frequency helpers used by `feature_ridgeFreqs.m`. Reserved, not currently called. |
| `pwelchBand.m`, `ampAtFreqFromPSD.m` | Welch PSD helpers for amplitude-at-frequency estimation. Reserved, not currently called. |
| `fastSpec.m` | Fixed-window spectrogram helper for the feature functions above (as opposed to the GUI's own zoom-adaptive spectrogram in `gui/drawSpec.m`). Reserved, not currently called. |
| `contrastStretch.m` | Percentile-based color-axis contrast helper. Reserved, not currently called. |
| `normalizeSigTo3ch.m` | Pads/reshapes an input signal to a fixed 3-channel `[rear, left, right]` layout — a holdover from an earlier 3-mic-per-position hardware design. Not used by the current 24-channel, one-mic-per-position pipeline. |
| `ternary.m` | Generic one-line `cond ? a : b` helper. |

### `+gui/` — the interactive review application

*Setup / entry*

| File | Role |
|---|---|
| `buildUI.m` | Constructs all three windows (main figure, call-list figure, all-channels figure), every control, and all axes. |
| `wireCallbacks.m` | Attaches every button/slider/table/zoom/pan callback to its handler function. |
| `initState.m` | Runs detection on the composite envelope, builds the initial `app.state` (candidate pool, keep masks, per-call channel), and sets up the starting display channel's envelope. |
| `selectChannel.m` | Step 1 dialog — pick the starting display channel. |
| `selectThreshold.m` | Step 2 dialog — interactive threshold + minimum IPI selection against the composite envelope. |

*Metadata persistence*

| File | Role |
|---|---|
| `promptMeta.m` | Step 0 metadata dialog. |
| `loadLastMeta.m` / `saveLastMeta.m` | Remember the last-used metadata values between sessions. |
| `loadConditions.m` / `saveConditions.m` / `editConditionsDialog.m` | Persistent, user-editable list of "condition" dropdown values. |
| `metaConfigPath.m` | Where the above gets stored on disk. |
| `lookupEnvData.m` | Looks up temperature/humidity from a master metadata CSV for the "Auto-fill" button. |

*Drawing*

| File | Role |
|---|---|
| `redrawAll.m` | Full redraw of the main window: overview panel, waveform panel, call-list table, and triggers the spectrogram + all-channels redraws. Called after any edit (add/delete/threshold change/etc). |
| `drawSpec.m` | Computes and draws the spectrogram for whatever time window is currently in view, using an FFT window that scales with the zoom level (so a fast FM sweep is never smeared across an oversized window). Uses persistent graphics handles for efficient redraws and never resets axis limits, to avoid corrupting MATLAB's zoom history. |
| `drawWave.m` | Companion to `drawSpec.m` — draws the waveform panel from raw samples for the current view window (full resolution when zoomed in, decimated only if the visible range itself is wide). |
| `redrawSelected.m` | Redraws just the spectrogram + on/off boundary lines for the currently selected call. |
| `redrawAllCh.m` | Draws the stacked all-channels window with the active channel highlighted. |
| `updateViewport.m` | Cheaply moves the "current view" indicator patches (on both the all-channels window and the main overview panel) during pan/zoom, without a full redraw. |
| `onZoomPan.m` | Fires when you pan or zoom the spectrogram/waveform; recomputes both panels for the new view and repaints immediately. |
| `onResetView.m` | "Reset View" button — zooms back out to the full recording. |
| `refreshTable.m` | Rebuilds the call-list table contents (only reassigning the table's data when it actually changed, to avoid resetting your scroll position on every redraw). |
| `refreshSelectedText.m` | Updates the "Selected: ..." status text with the current call's timing. |

*Editing*

| File | Role |
|---|---|
| `onAddButton.m` | Click-to-add-a-call mode on the waveform panel. |
| `onDeleteCall.m` | Permanently removes the selected call from the candidate pool. |
| `onRemoveRangeButton.m` | Rubber-band drag-to-delete every call within a time range. |
| `onToggleManual.m` | Force-keep (or un-force) a call the threshold would otherwise reject/accept. |
| `moveBound.m` | Drag-to-edit a call's start/end boundary. |
| `onThrChanged.m` | Threshold slider callback — recomputes the keep mask against the frozen composite envelope. |
| `applyFilter.m` | Combines the auto-keep and manual-keep masks into the working (displayed) call list. |
| `computeAutoKeepMask.m` | For each candidate, checks whether its envelope peak clears the current threshold. |
| `onChangeChannel.m` | Switches the *display* channel (◀ ▶ or typed number) — recomputes that channel's own envelope for the overview panel, without touching detection. |
| `onTypedChannel.m` | Validates and applies a typed channel number. |
| `onCallMarkerClick.m` | Click a call's marker on any panel to select it. |
| `onExcludedMarkerClick.m` | Click a rejected (red) marker to force-keep it in one step. |
| `onTableSelection.m` | Call-list row click handler. |
| `onCaxisChanged.m` | Spectrogram contrast slider callback. |
| `scrubBounds.m` | Clamps/sanitizes a pair of on/off sample indices to valid range. |
| `refineBoundsMainBurst.m` | Trims a call's bounds to its main burst, dropping echo tail. Reserved for future use — not currently called from the live edit path. |

*Session control*

| File | Role |
|---|---|
| `onOK.m` | OK button — asks Done/In Progress, marks the session accepted. |
| `onCancel.m` | Cancel button / window close — discards without saving. |
| `buildOutputs.m` | Packages the final call list and detection info into the structs `Call_detect.m` saves. |
| `safeClose.m` | Closes all three GUI windows together. |

### `+db/` — SQLite export (not currently wired up)

| File | Role |
|---|---|
| `initDb.m` | Creates the SQLite schema if it doesn't exist. |
| `exportTrial.m` | Writes one trial + its calls into the database. |


## Output

Saved to `{BASE_DETECT_FOLDER}\{bat}\{done|in progress}\{trial}_detected.mat` and `..._detected.csv`.

The `.mat` file is a flat struct (saved with `-struct`, so each field becomes its own top-level variable) containing:

| Field | Description |
|---|---|
| `fname`, `pname` | Source filename/path |
| `fs` | Sample rate |
| `chsel` | Starting *display* channel only — see `autoChannelLog` and each call's `channel_marked` for the actual per-moment channel assignment |
| `num_ch_in_file` | Number of channels in the recording |
| `sig_rough`, `sig_rough_t`, `shift_gap` | Decimated signal for the all-channels overview plot |
| `saveStatus` | `'Done'` or `'In Progress'` |
| `autoChannelLog` | Audit trail: which channel "won" each time segment during composite-envelope construction |
| `call` | Struct array, one entry per kept call: `locs` (peak sample), `call_start_idx`, `call_end_idx`, `channel_marked`, `duration_ms`, plus `bandwidth`/`bandwidth_ch`/`duration_caxis`/`duration_ch`/`low_quality` (kept for structural compatibility; spectral fields are left as `NaN` — deferred, as above) |
| `aux_data` | `ext_idx`/`call_idx` per call — kept for structural parity with the original tool's output format (timestamp 2015); not read by anything in this tool |
| `meta` | Bat, date, trial, condition, catch-trial flag, temperature, humidity |
| `callTable` | The same per-call info as a MATLAB `table` (also written to the CSV) |
| `detThresh_dB`, `noiseFloor_dB`, `n_candidates`, `n_kept`, `annotationDate` | Session summary info |

## Known limitations

- **Per-call spectral features are not computed here** (see "How call detection works" above) — by design, deferred to a later analysis stage that can reason across channels.
- **The call-list window can't preserve scroll position across an add/delete.** Selecting a different existing call keeps your scroll position, but adding or removing a call resets the list to the top — a limitation of MATLAB's classic (non-App-Designer) `uitable`, not something fixable without a much larger rework.

## History

This tool evolved from an earlier single-file GUI (`call_detection_gui.m`: Last Modified by GUIDE v2.5 11-Nov-2015 10:49:05 by Wu-Jung Lee | leewujung@gmail.com) that used one fixed, manually-selected "detection channel" per trial. It was restructured into MATLAB packages (`+detect`/`+gui`/`+db`) and, most recently, redesigned around the auto-channel-following composite envelope to handle a bat moving across a wide multi-mic array — the core problem a single fixed channel can't handle well.
