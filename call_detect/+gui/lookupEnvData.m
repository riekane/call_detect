function [temp_C, humidity_pct, found] = lookupEnvData(batId, dateStr)
%LOOKUPENVDATA  Look up temperature and humidity from master metadata CSV.
%
%   [temp_C, humidity_pct, found] = lookupEnvData(batId, dateStr)
%
%   batId   : string, e.g. "batFB80"
%   dateStr : string in YYYY-MM-DD format (as used in promptMeta dialog)

% =========================================================
% HARDCODED PATH — change this if the file moves
CSV_PATH = 'Z:\Rie\Data\Raw_Data\master_metadata.csv';
% =========================================================

temp_C       = NaN;
humidity_pct = NaN;
found        = false;

if ~exist(CSV_PATH, 'file')
    warning('lookupEnvData: metadata CSV not found:\n  %s', CSV_PATH);
    return;
end

try
    T = readtable(CSV_PATH, 'TextType','string');
catch ME
    warning('lookupEnvData: could not read CSV — %s', ME.message);
    return;
end

% CSV date is YYYYMMDD; dialog date is YYYY-MM-DD → strip dashes
dateNum = strrep(string(dateStr), '-', '');   % "2026-03-31" → "20260331"

% Match bat_id and date (take first match if duplicates exist)
mask = (string(T.bat_id) == string(batId)) & (string(T.date) == dateNum);

if ~any(mask)
    return;   % no match — caller will show "not found"
end

row = find(mask, 1, 'first');
t   = double(T.temperature_celsius(row));
h   = double(T.humidity_percent(row));

% Rows recorded as 0,0 mean data was not collected that day
if t == 0 && h == 0
    return;
end

temp_C       = t;
humidity_pct = h;
found        = true;
end
