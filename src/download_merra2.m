%% download_merra2.m  (v2 - per-variable requests)
% Phase 2, Step 1 - Automated download of MERRA-2 M2I3NVASM regional subsets.
%
% Downloads UTC days 2026-07-08 to 2026-07-15 (covers Phoenix local days
% July 8-14) for 30-40N, 115-105W, all 72 levels, via NASA's OPeNDAP service.
%
% Why per-variable: a single request for all variables returned HTTP 500/502
% (server-side failure, diagnosed with diagnose_download.m). Small requests
% for one variable each succeed, so this script requests each variable
% separately and merges them locally into one NetCDF-4 file per day.
%
% Skips days already downloaded, retries failed requests, validates every
% merged file, and appends a record to docs/data_log.md.
%
% Requires: an Earthdata token saved (by itself) in
%           C:\Users\<you>\earthdata_token.txt   (never in the project folder)
%
% Dataset: NASA MERRA-2 M2I3NVASM v5.12.4 (GES DISC)

clear; clc;

%% 0. Project root (this script lives in <project>/src)
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
rawDir  = fullfile('data','raw');
partDir = fullfile(rawDir, '_parts');
if ~isfolder(partDir), mkdir(partDir); end

%% 1. Settings
dates = datetime(2026,7,8) : datetime(2026,7,15);     % UTC days

baseURL = "https://opendap.earthdata.nasa.gov/collections/C1276812900-GES_DISC/granules/" + ...
          "M2I3NVASM.5.12.4%3AMERRA2_400.inst3_3d_asm_Nv.";

% Index ranges (0-based, OPeNDAP): time 0:7, lev 0:71, lat 240:260 (30-40N), lon 104:120 (115-105W)
r3 = "[0:7][240:260][104:120]";              % time x lat x lon
r4 = "[0:7][0:71][240:260][104:120]";        % time x lev x lat x lon

% Request plan: coordinates first, then one request per variable
%          part name  constraint                                          variables in it
pieces = { "coords",  "/lon[104:120];/time[0:7];/lat[240:260];/lev[0:71]", ["lon","time","lat","lev"]
           "PS",      "/PS"    + r3,                                       "PS"
           "PHIS",    "/PHIS"  + r3,                                       "PHIS"
           "T",       "/T"     + r4,                                       "T"
           "U",       "/U"     + r4,                                       "U"
           "V",       "/V"     + r4,                                       "V"
           "QV",      "/QV"    + r4,                                       "QV"
           "RH",      "/RH"    + r4,                                       "RH"
           "OMEGA",   "/OMEGA" + r4,                                       "OMEGA"
           "H",       "/H"     + r4,                                       "H"
           "PL",      "/PL"    + r4,                                       "PL" };
encode = @(s) replace(s, ["[", "]", ";"], ["%5B", "%5D", "%3B"]);

%% 2. Earthdata token (read from outside the project, never printed)
tokenFile = fullfile(getenv('USERPROFILE'), 'earthdata_token.txt');
if ~isfile(tokenFile) && isfile([tokenFile '.txt'])
    tokenFile = [tokenFile '.txt'];   % Windows "hide extensions" double-.txt case
end
assert(isfile(tokenFile), ['Token file not found: %s\n' ...
    'Generate a token at urs.earthdata.nasa.gov and save it (by itself) in that file.'], tokenFile);
token = strtrim(erase(fileread(tokenFile), char(65279)));   % strip any BOM
assert(strlength(token) > 20, 'Token file looks empty or incomplete: %s', tokenFile);

opts = weboptions('HeaderFields', {'Authorization', ['Bearer ' char(token)]}, ...
                  'Timeout', 180);

%% 3. Download loop
n = numel(dates);
File = strings(n,1); SizeMB = nan(n,1); Status = strings(n,1);

for k = 1:n
    ymd     = string(dates(k), 'yyyyMMdd');
    File(k) = "MERRA2_400.inst3_3d_asm_Nv." + ymd + "_SW.nc4";
    outFile = fullfile(rawDir, File(k));
    tmpOut  = outFile + ".part";

    % Skip if already downloaded and valid
    if isfile(outFile) && validateFile(outFile)
        d = dir(outFile); SizeMB(k) = d.bytes/1e6; Status(k) = "already present";
        fprintf('[%d/%d] %s  already present (%.2f MB)\n', k, n, File(k), SizeMB(k));
        continue
    end

    fprintf('[%d/%d] %s\n', k, n, File(k));
    if isfile(tmpOut), delete(tmpOut); end

    % 3a. Fetch each part
    dayOK = true; msg = "";
    partFiles = strings(size(pieces,1), 1);
    for p = 1:size(pieces,1)
        [pname, ce, ~] = pieces{p, :};
        partFiles(p) = fullfile(partDir, ymd + "_" + pname + ".nc4");
        url = baseURL + ymd + ".nc4.dap.nc4?dap4.ce=" + encode(ce);
        [ok, pmsg] = fetchPart(partFiles(p), url, opts);
        if ok
            fprintf('    %-7s ok\n', pname);
        else
            fprintf('    %-7s FAILED: %s\n', pname, pmsg);
            dayOK = false; msg = pname + ": " + pmsg;
            break
        end
        pause(1);                                        % be polite to the server
    end

    % 3b. Merge parts into one file and validate
    if dayOK
        try
            mergeParts(tmpOut, partFiles, pieces);
            [dayOK, msg] = validateFile(tmpOut);
        catch me
            dayOK = false; msg = "Merge failed: " + string(me.message);
        end
    end

    % 3c. Keep or clean up
    if dayOK
        movefile(tmpOut, outFile, 'f');
        d = dir(outFile); SizeMB(k) = d.bytes/1e6; Status(k) = "downloaded";
        fprintf('    merged and validated (%.2f MB)\n', SizeMB(k));
    else
        if isfile(tmpOut), delete(tmpOut); end
        Status(k) = "FAILED: " + msg;
        fprintf('    FAILED: %s\n', msg);
    end
    for p = 1:numel(partFiles)
        if strlength(partFiles(p)) > 0 && isfile(partFiles(p)), delete(partFiles(p)); end
    end
end

%% 4. Summary
results = table(dates', File, SizeMB, Status, 'VariableNames', {'DateUTC','File','SizeMB','Status'});
fprintf('\n=== SUMMARY ===\n'); disp(results);
nOK = nnz(~startsWith(Status, "FAILED"));
fprintf('%d of %d files ready in %s (total %.1f MB)\n', nOK, n, rawDir, sum(SizeMB,'omitnan'));

%% 5. Append to the data log (no token is written)
logFile = fullfile('docs','data_log.md');
if ~isfolder('docs'), mkdir('docs'); end
fid = fopen(logFile, 'a');
fprintf(fid, '\n## Download 2 - automated (download_merra2.m v2), run %s\n', string(datetime('now'), 'yyyy-MM-dd HH:mm'));
fprintf(fid, '- Collection: M2I3NVASM v5.12.4 (MERRA-2, GES DISC), OPeNDAP NetCDF-4\n');
fprintf(fid, '- UTC days: %s to %s (covers Phoenix local days Jul 8-14)\n', ...
        string(dates(1),'yyyy-MM-dd'), string(dates(end),'yyyy-MM-dd'));
fprintf(fid, '- Region: 30-40N, 115-105W; all 72 levels; 8 timestamps/day\n');
fprintf(fid, '- Method: one OPeNDAP request per variable, merged locally (full multi-variable requests returned HTTP 500/502)\n');
for k = 1:n
    fprintf(fid, '- %s | %s | %.2f MB | %s\n', string(dates(k),'yyyy-MM-dd'), File(k), SizeMB(k), Status(k));
end
fclose(fid);
fprintf('Logged to %s\n', logFile);

%% --- local functions ---
function [ok, msg] = fetchPart(f, url, opts)
    % Download one part, retrying with increasing waits. Valid = opens as NetCDF.
    waits = [0 10 30];
    ok = false; msg = "";
    for a = 1:numel(waits)
        pause(waits(a));
        try
            websave(char(f), char(url), opts);
            ncinfo(char(f));                             % throws if not NetCDF
            ok = true; return
        catch me
            m = string(me.message);
            msg = extractBefore(m + " in response", " in response");   % drop the long URL
        end
    end
end

function mergeParts(dst, partFiles, pieces)
    % Copy every variable from the part files into one NetCDF-4 file.
    for p = 1:size(pieces,1)
        for v = pieces{p,3}
            copyVar(char(partFiles(p)), char(dst), char(v));
        end
    end
    gi = ncinfo(char(partFiles(1)));                     % global attributes
    for a = 1:numel(gi.Attributes)
        try, ncwriteatt(char(dst), '/', gi.Attributes(a).Name, gi.Attributes(a).Value); catch, end
    end
    ncwriteatt(char(dst), '/', 'merge_note', ...
        'Merged from per-variable OPeNDAP requests by download_merra2.m');
end

function copyVar(src, dst, name)
    % Recreate one variable (dimensions, type, attributes, data) in dst.
    vi = ncinfo(src, name);
    dims = {};
    for d = 1:numel(vi.Dimensions)
        dims = [dims, {vi.Dimensions(d).Name, vi.Dimensions(d).Length}]; %#ok<AGROW>
    end
    args = {'Dimensions', dims, 'Datatype', vi.Datatype, 'Format', 'netcdf4'};
    if numel(vi.Dimensions) > 1, args = [args, {'DeflateLevel', 4}]; end
    if isfield(vi, 'FillValue') && ~isempty(vi.FillValue) && isnumeric(vi.FillValue)
        args = [args, {'FillValue', vi.FillValue}];
    end
    nccreate(dst, name, args{:});
    skip = {'_FillValue','_ChunkSizes','_Netcdf4Dimid','_Netcdf4Coordinates', ...
            'DIMENSION_LIST','CLASS','NAME','REFERENCE_LIST'};
    for a = 1:numel(vi.Attributes)
        an = vi.Attributes(a).Name;
        if any(strcmp(an, skip)), continue; end
        try, ncwriteatt(dst, name, an, vi.Attributes(a).Value); catch, end
    end
    ncwrite(dst, name, ncread(src, name));
end

function [ok, msg] = validateFile(f)
    % Valid = >1 MB, opens as NetCDF, has all variables, 8 timestamps, T is 17x21x72x8.
    ok = false; msg = "";
    d = dir(f);
    if isempty(d) || d.bytes < 1e6
        msg = sprintf('File too small (%.1f KB)', d.bytes/1e3); return
    end
    try
        ni    = ncinfo(f);
        names = string({ni.Variables.Name});
        need  = ["lon","lat","lev","time","PS","PHIS","T","U","V","QV","RH","OMEGA","H","PL"];
        missingVars = setdiff(need, names);
        if ~isempty(missingVars)
            msg = "Missing variables: " + strjoin(missingVars, ", "); return
        end
        nt = numel(ncread(f, 'time'));
        if nt ~= 8
            msg = sprintf('Expected 8 timestamps, found %d', nt); return
        end
        sz = size(ncread(f, 'T'));
        if ~isequal(sz, [17 21 72 8])
            msg = sprintf('T has size [%s], expected [17 21 72 8]', num2str(sz)); return
        end
    catch me
        msg = "Not a readable NetCDF file: " + string(me.message); return
    end
    ok = true;
end
