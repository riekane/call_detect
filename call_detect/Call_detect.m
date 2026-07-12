function call_detect()
% callDetectTool  —  Bat call detection & annotation tool
% Written by Rie Kaneko on 7/1/2026
%
% INPUT FILE FORMAT
%   Combined trial MAT file: T{7-digit}_combined.mat
%     sig  [Nsamp × Nch]   — multi-channel microphone data
%     fs   scalar          — sample rate in Hz (default 250 000 if absent)
%   Located at: DEFAULT_DATA_FOLDER\{bat}\{YYYYMMDD}\Mic_data\Combined_trial_data\
%   Automatically loaded from trial number entered in Step 0.
%
% WORKFLOW
%
%   Step 0 — Metadata
%       Enter bat ID, date (YYYY-MM-DD), trial number, condition, and
%       catch-trial flag.  Click "Auto-fill T & Humidity" to pull
%       temperature and humidity from master_metadata.csv automatically.
%       Use "Edit…" next to the condition dropdown to add/remove conditions.
%
%   Step 1 — Channel selection
%       All channels are shown stacked.  Type the channel number you'd
%       like to START reviewing on and click OK.  This is just your
%       starting DISPLAY channel — it does NOT determine detection (see
%       Step 2 note below).  Auto-selected if only one non-empty channel
%       exists.
%
%   Step 2 — Threshold selection
%       The tool auto-builds a composite detection envelope by picking
%       whichever channel is loudest in each ~1s time bin and splicing
%       those together (detect.buildAutoChannelEnvelope.m) — so detection
%       automatically follows the bat around the room instead of relying
%       on one fixed mic for the whole trial. This envelope (in dB) is
%       shown here.
%       • Click on the plot to set the detection threshold.
%       • Or type a value (dB above noise floor) in the Threshold box.
%       • Set minimum IPI (ms) to prevent splitting one call into fragments.
%       Detected calls (red dots) update in real time.  Click Accept.
%
%   Step 3 — Review GUI  (three windows open together)
%       Main window  : overview envelope (top) + spectrogram + waveform.
%                      Pan/zoom the spectrogram; it recomputes dynamically.
%                      Use ◀ ▶ to switch the DISPLAY channel to inspect any
%                      mic without affecting detection or timestamps.
%                      Use "Spec contrast" slider to adjust spectrogram brightness.
%       Call list    : table of kept calls with timing and channel.
%                      Click a row to jump to that call in the spectrogram.
%                      ADD          — click the waveform to place a new call
%                                     (tagged with whichever channel is displayed).
%                      DELETE       — remove the selected call permanently.
%                      REMOVE RANGE — drag a box on the waveform to delete
%                                     every call in that time range at once.
%                      TOGGLE       — force-keep a call the threshold would
%                                     reject (or un-force it; shown in orange).
%       All channels : floating window showing all 24 channels stacked.
%                      Active (displayed) channel shown in red.
%       Hit OK → popup asks "Done" or "In Progress".
%
% OUTPUT  (saved to BASE_DETECT_FOLDER\{bat}\{done | in progress}\)
%   {trial}_detected.mat   — struct matching original call_detection_gui format:
%       Original fields : call (with locs, call_start_idx, call_end_idx,
%                         channel_marked, bandwidth [low high kHz] — left as
%                         NaN, same as the original tool never actually
%                         filled this from the GUI —, bandwidth_ch,
%                         duration_caxis, duration_ch, low_quality),
%                         aux_data (ext_idx/call_idx — kept for structural
%                         parity only; not used by this tool or the
%                         original's other scripts, see comment at its
%                         assignment below), chsel (starting DISPLAY
%                         channel only — see autoChannelLog for the real
%                         per-moment channel assignment), fs,
%                         num_ch_in_file, sig_rough, sig_rough_t,
%                         shift_gap, fname, pname, saveStatus
%       Added fields    : meta, callTable (timing + channel_marked only —
%                         see deriveCallTable_full.m for why spectral
%                         features are deferred to a later stage),
%                         detThresh_dB, noiseFloor_dB, n_candidates,
%                         n_kept, annotationDate, autoChannelLog (audit
%                         trail of which channel "won" each time segment —
%                         see detect.buildAutoChannelEnvelope.m)
%   {trial}_detected.csv   — call table (one row per call: metadata + timing + channel)

% =========================================================
% PATHS — edit these two lines if folders change
DEFAULT_DATA_FOLDER  = 'Z:\Rie\Data\Raw_Data';
BASE_DETECT_FOLDER   = '\\vast.rockfish.jhu.edu\pbs-mosslab\Rie\Data\Preprocessing\Mic\Mic_Data_Detected';
% =========================================================

% ---- Step 0: Metadata ----
defaultMeta = struct();
defaultMeta.bat           = "bat1";
defaultMeta.date          = string(datetime('today','Format','yyyy-MM-dd'));
defaultMeta.trial         = "01";
defaultMeta.condition     = "";
defaultMeta.catchTrial    = false;
defaultMeta.temperature_C = NaN;
defaultMeta.humidity_pct  = NaN;

defaultMeta = gui.loadLastMeta(defaultMeta);

[meta, ok] = gui.promptMeta(defaultMeta);
if ~ok, return; end

gui.saveLastMeta(meta);

fsDefault = 250000;
opts = detect.defaultOpts();

% Build session folder: .../Raw_Data/{bat}/{YYYYMMDD}/Mic_data/Combined_trial_data
dateCompact   = strrep(char(meta.date), '-', '');
sessionFolder = fullfile(DEFAULT_DATA_FOLDER, char(meta.bat), dateCompact, ...
    'Mic_data', 'Combined_trial_data');

% Auto-load T{trial_7digit}_combined.mat
trialNum = str2double(meta.trial);
autoFile = fullfile(sessionFolder, sprintf('T%07d_combined.mat', trialNum));

if exist(autoFile, 'file')
    aFiles = {sprintf('T%07d_combined.mat', trialNum)};
    aPath  = [sessionFolder filesep];
    fprintf('Auto-loaded: %s\n', autoFile);
else
    startDir = sessionFolder;
    if ~exist(startDir,'dir'), startDir = DEFAULT_DATA_FOLDER; end
    [aFiles, aPath] = uigetfile('*.mat', ...
        'Select combined trial MAT file(s)', startDir, 'MultiSelect','on');
end

if isequal(aFiles,0), return; end
if ischar(aFiles), aFiles = {aFiles}; end

for i = 1:numel(aFiles)
    fullMat = fullfile(aPath, aFiles{i});
    S = load(fullMat);

    if ~isfield(S,'sig')
        warning('Skipping %s: no sig field.', aFiles{i});
        continue;
    end

    sig = double(S.sig);
    if isvector(sig), sig = sig(:); end

    fs = fsDefault;
    if isfield(S,'fs') && ~isempty(S.fs)
        fs = double(S.fs);
    end

    % ---- Build the auto-channel-following detection envelope ONCE ----
    % (loudest channel per ~1s bin, spliced together — see
    % detect.buildAutoChannelEnvelope.m). Reused for both the Step 2
    % threshold preview and Step 3 detection so it's only computed once.
    fprintf('Building auto-channel detection envelope for %s ...\n', aFiles{i});
    [env_dB_auto, noiseFloor_dB_auto, chOfSample_auto, autoChannelLog] = ...
        detect.buildAutoChannelEnvelope(sig, fs, opts);

    % ---- Step 1: Channel selection (starting DISPLAY channel only) ----
    chSel = gui.selectChannel(sig, fs);

    % ---- Step 2: Threshold + IPI selection (on the composite envelope) ----
    [thrAboveNoise_dB, minIPI_ms, thrOk] = gui.selectThreshold(env_dB_auto, noiseFloor_dB_auto, fs, opts);
    if ~thrOk
        disp(['Skipping ' aFiles{i} ' (threshold cancelled).']);
        continue;
    end
    opts.initThrAboveNoise_dB = thrAboveNoise_dB;
    opts.minCallSep_ms        = minIPI_ms;

    % ---- Step 3: Review GUI ----
    [calls, detInfo] = detect.callDetectGUI(sig, fs, opts, meta, chSel, ...
        env_dB_auto, noiseFloor_dB_auto, chOfSample_auto);

    if ~detInfo.accepted
        disp(['Skipping save for ' aFiles{i} ' (cancelled).']);
        continue;
    end

    % ---- Determine save folder based on Done / In Progress ----
    if strcmp(detInfo.saveStatus, 'Done')
        subFolder = 'done';
    else
        subFolder = 'in progress';
    end
    saveDir = fullfile(BASE_DETECT_FOLDER, char(meta.bat), subFolder);
    if ~exist(saveDir,'dir')
        mkdir(saveDir);
    end

    [~, baseChar] = fileparts(aFiles{i});
    base = string(baseChar);
    saveMat = fullfile(saveDir, base + "_detected.mat");
    saveCSV = fullfile(saveDir, base + "_detected.csv");

    % ---- Compute call table (timing + channel + metadata only) ----
    nCalls = numel(calls);
    if nCalls > 0
        T = detect.deriveCallTable_full(sig, fs, calls, meta, opts);
    else
        T = detect.deriveCallTable_full(sig, fs, struct([]), meta, opts);
    end

    % ---- Build _detected.mat in original call_detection_gui format ----
    A = struct();
    A.fname          = aFiles{i};
    A.pname          = aPath;
    A.fs             = fs;
    A.chsel          = detInfo.chSel;    % STARTING DISPLAY channel only — there is
                                          % no single "detection channel" anymore;
                                          % see A.autoChannelLog / each call's
                                          % channel_marked for the real assignment.
    A.num_ch_in_file = detInfo.nCh;
    A.sig_rough      = detInfo.sig_rough;
    A.sig_rough_t    = detInfo.sig_rough_t;
    A.shift_gap      = detInfo.shift_gap;
    A.saveStatus     = detInfo.saveStatus;
    A.autoChannelLog = autoChannelLog;   % audit trail: which channel "won" each segment

    % ---- Build call struct ----
    % Fields match the original call_detection_gui.m output exactly.
    % bandwidth is left as NaN — the original GUI never actually filled
    % this field either; per-call spectral features are deferred to a
    % later analysis stage (see deriveCallTable_full.m).
    if nCalls > 0
        callStruct(nCalls) = struct();
        for k = 1:nCalls
            on_s  = calls(k).on_samp;
            off_s = calls(k).off_samp;

            chMark = 1;
            if isfield(calls(k),'channel_marked') && ~isempty(calls(k).channel_marked)
                chMark = calls(k).channel_marked;
            end
            chMark = max(1, min(size(sig,2), chMark));

            % Peak sample = argmax |signal| within call window on the marked channel
            [~, iPk] = max(abs(sig(on_s:off_s, chMark)));
            locPeak  = on_s + iPk - 1;

            callStruct(k).locs           = locPeak;
            callStruct(k).call_start_idx = on_s;
            callStruct(k).call_end_idx   = off_s;
            callStruct(k).channel_marked = chMark;
            callStruct(k).bandwidth      = nan(1,2);
            callStruct(k).bandwidth_ch   = chMark;
            callStruct(k).duration_caxis = nan(1,2);   % display-only; not applicable
            callStruct(k).duration_ch    = chMark;
            callStruct(k).low_quality    = 0;

            callStruct(k).duration_ms    = T.duration_ms(k);
        end

        % Sort by onset time
        [~, IX] = sort([callStruct.locs]);
        A.call = callStruct(IX);

        % ---- aux_data: structural parity with the original tool ----
        % The original call_detection_gui.m saved A.aux_data(k).ext_idx
        % (a fixed +-5ms sample window around the call peak) and
        % .call_idx (the call's start/end as LOCAL offsets within that
        % window) -- it used these to estimate call_start_idx/
        % call_end_idx via smoothing a single channel's signal
        % (est_call_start_end.m). This tool derives call_start_idx/
        % call_end_idx directly from the detection envelope instead (a
        % better method -- see deriveCallTable_full.m), so aux_data was
        % never actually needed as an intermediate and nothing in either
        % codebase reads it back (confirmed by grep). It's reconstructed
        % here purely for field-for-field parity with the original
        % output, in case anything downstream expects it to exist:
        % ext_idx uses the same +-5ms convention, and call_idx is
        % call_start_idx/call_end_idx re-expressed as offsets within that
        % window (not re-estimated). If a call's actual duration exceeds
        % 10ms, call_idx can legitimately fall outside [1, numel(ext_idx)]
        % -- that's expected and just means the window used here is
        % narrower than the real call, unlike the original's own timing
        % (which was always derived to fit within its own window).
        auxDataStruct(nCalls) = struct();
        Nsamp     = size(sig,1);
        th_dura_s = 5e-3;
        for k = 1:nCalls
            cs = callStruct(k);
            extIdx = cs.locs + (round(-th_dura_s*fs):round(th_dura_s*fs));
            extIdx(extIdx < 1 | extIdx > Nsamp) = [];
            auxDataStruct(k).ext_idx  = extIdx;
            auxDataStruct(k).call_idx = [cs.call_start_idx, cs.call_end_idx] - extIdx(1) + 1;
        end
        A.aux_data = auxDataStruct(IX);
    else
        A.call     = struct([]);
        A.aux_data = struct([]);
    end

    % ---- Top-level extra fields ----
    A.meta           = meta;          % bat, date, trial, condition, temp, humidity
    A.callTable      = T;             % MATLAB table — timing + channel_marked + metadata
    A.detThresh_dB   = detInfo.thrAboveNoise_dB;
    A.noiseFloor_dB  = detInfo.noiseFloor_dB;
    A.n_candidates   = detInfo.n_candidates;
    A.n_kept         = detInfo.n_kept;
    A.annotationDate = char(datetime('now','Format','yyyy-MM-dd HH:mm:ss'));

    save(saveMat, '-struct', 'A');
    fprintf('Saved MAT : %s\n', saveMat);

    % ---- Save CSV call table ----
    if nCalls > 0
        writetable(T, saveCSV);
        fprintf('Saved CSV : %s\n', saveCSV);
    end
end
end
