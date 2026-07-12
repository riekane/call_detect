function cfgPath = metaConfigPath()
%METACONFIGPATH Returns a stable file path for storing last-used meta.
try
    base = prefdir; % user-specific, persistent
catch
    base = pwd;
end
cfgPath = fullfile(base, 'KR_callDetectTool_lastMeta.mat');
end