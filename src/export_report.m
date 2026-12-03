function report = export_report(options)
%EXPORT_REPORT  Build the Excel analysis report and matching CSV files (DR-08).
%
%   report = export_report()
%   report = export_report('ds', ds, 'OutDir', folder, 'WriteCSV', true)
%
%   Writes  <OutDir>/NASA_MERRA2_Analysis_Report.xlsx  with one sheet per topic,
%   and the same tables as CSV files in <OutDir>/report/ (for the dashboard).
%   Every number is recomputed from the dataset, so the report always matches the code.
%
%   Sheets:
%     Dataset_Info, Data_Quality, Descriptive_Stats, Phoenix_Timeseries,
%     Phoenix_Daily, Vertical_Profiles, PW_Maps, Anomaly_Summary,
%     Advisor_By_Day, Advisor_Limiting, SIL_Scenarios, Validation,
%     Requirements, Key_Findings
%
%   Returns a table: Sheet, Rows, Columns, CSV.
%   Only aggregated results are exported (the full 4-D data stays in the .mat
%   file), so no sheet comes near Excel's 1,048,576-row limit.

arguments
    options.ds       struct = struct([])
    options.OutDir   (1,1) string = ""
    options.FileName (1,1) string = "NASA_MERRA2_Analysis_Report.xlsx"
    options.WriteCSV (1,1) logical = true
end

root = fileparts(fileparts(mfilename('fullpath')));
if options.OutDir == "", options.OutDir = fullfile(root, 'outputs', 'exports'); end
if ~isfolder(options.OutDir), mkdir(options.OutDir); end
if isempty(options.ds)
    S = load(fullfile(root, 'data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
    options.ds = S.ds;
end

%% Shared quantities
raw = options.ds;
ds  = add_derived(raw);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);
ds.units.PW = "mm";
cfg = advisor_settings();
t   = ds.timeLocal;  tz = t.TimeZone;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);
k   = find(ds.lev == cfg.level);
lay = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));
wind = lay("windSpeed");  temp = lay("T_C");
da   = density_altitude(lay("PL"), lay("T"), lay("QV"));
[dec, why, codes] = go_no_go(wind, temp, da, cfg);
dayOf = dateshift(t, 'start', 'day');  days0 = unique(dayOf);  nd = numel(days0);
Day   = string(days0, 'eee MMM dd');
early = [datetime(2026,7,8,'TimeZone',tz),  datetime(2026,7,10,'TimeZone',tz) - seconds(1)];
late  = [datetime(2026,7,13,'TimeZone',tz), datetime(2026,7,15,'TimeZone',tz) - seconds(1)];
P = @(x) squeeze(x(iLon, iLat, :));                         % Phoenix series from lon x lat x time

sheets = {};   % {name, table} pairs

%% 1. Dataset_Info
Item = ["Source"; "Region"; "Local days"; "Time zone"; "Timestamps"; "Grid (lon x lat)"; ...
        "Model levels"; "Values per 4-D variable"; "Variables"; "Phoenix grid point"; ...
        "Advisor vehicle"; "Report created"];
Value = [metaField(ds, 'source'); metaField(ds, 'region'); metaField(ds, 'localDays'); string(tz); ...
         string(nT); sprintf("%d x %d", nLon, nLat); string(numel(ds.lev)); string(numel(raw.T)); ...
         "T, U, V, QV, RH, OMEGA, H, PL, PS, PHIS"; sprintf("%.3fN, %.3fW", latP, abs(lonP)); ...
         cfg.name; string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm'))];
sheets(end+1, :) = {"Dataset_Info", table(Item, Value)};

%% 2. Data_Quality
sheets(end+1, :) = {"Data_Quality", validate_merra2(raw)};

%% 3. Descriptive_Stats (lowest layer; PW is the whole column)
vars = ["T_C", "windSpeed", "windDirFrom", "QV_gkg", "RH_pct", "PW"];
sR = describe_stats(ds, vars, 'Levels', 72);
sP = describe_stats(ds, vars, 'Levels', 72, 'LatRange', latP * [1 1], 'LonRange', lonP * [1 1]);
sR = addvars(sR, repmat("Region", height(sR), 1), 'Before', 1, 'NewVariableNames', 'Scope');
sP = addvars(sP, repmat("Phoenix", height(sP), 1), 'Before', 1, 'NewVariableNames', 'Scope');
sheets(end+1, :) = {"Descriptive_Stats", [sR; sP]};

%% 4. Phoenix_Timeseries
pw = P(ds.PW);
phx = table(string(t, 'yyyy-MM-dd HH:mm'), pw, P(lay("QV_gkg")), P(temp), P(lay("RH_pct")), ...
            P(wind), P(lay("windDirFrom")), P(da), cfg.labels(P(dec) + 1)', P(why), ...
            'VariableNames', {'TimeLocal', 'PW_mm', 'QV_gkg', 'T_C', 'RH_pct', 'WindSpeed_ms', ...
                              'WindDirFrom_deg', 'DensityAlt_m', 'Decision', 'Reason'});
sheets(end+1, :) = {"Phoenix_Timeseries", phx};

%% 5. Phoenix_Daily
dP = P(dec);  tP = P(temp);  qP = P(lay("QV_gkg"));  rP = P(lay("RH_pct"));  wP = P(wind);
f = @(x, fn) arrayfun(@(d) fn(x(dayOf == d)), days0);
phxDaily = table(Day, f(tP, @max), f(tP, @mean), f(qP, @mean), f(pw, @mean), f(pw, @max), ...
                 f(rP, @mean), f(wP, @max), f(dP == 0, @nnz), f(dP == 1, @nnz), f(dP == 2, @nnz), ...
    'VariableNames', {'Day', 'Tmax_C', 'Tmean_C', 'QVmean_gkg', 'PWmean_mm', 'PWmax_mm', ...
                      'RHmean_pct', 'WindMax_ms', 'GO', 'CAUTION', 'NOGO'});
sheets(end+1, :) = {"Phoenix_Daily", phxDaily};

%% 6. Vertical_Profiles (Phoenix, nearest model level to each target height)
pv = ["QV_gkg", "RH_pct", "T_C", "windSpeed", "windDirFrom"];
pE = vertical_profile(ds, iLon, iLat, pv, 'TimeRange', early);
pL = vertical_profile(ds, iLon, iLat, pv, 'TimeRange', late);
Height_km = [0.5 1 3 5 7]';
prof = table(Height_km);
for v = pv
    e = zeros(5, 1); l = zeros(5, 1);
    for h = 1:5
        [~, a] = min(abs(pE.HeightAGL_m / 1000 - Height_km(h)));
        [~, b] = min(abs(pL.HeightAGL_m / 1000 - Height_km(h)));
        e(h) = pE.(v)(a);  l(h) = pL.(v)(b);
    end
    prof.(v + "_before") = e;
    prof.(v + "_after")  = l;
end
sheets(end+1, :) = {"Vertical_Profiles", prof};

%% 7. PW_Maps
pwE = time_mean_map(ds, "PW", 'TimeRange', early);
pwL = time_mean_map(ds, "PW", 'TimeRange', late);
[LONg, LATg] = ndgrid(ds.lon, ds.lat);
pwMaps = table(LONg(:), LATg(:), pwE(:), pwL(:), pwL(:) - pwE(:), ...
               'VariableNames', {'Lon', 'Lat', 'PW_before_mm', 'PW_after_mm', 'PW_change_mm'});
sheets(end+1, :) = {"PW_Maps", pwMaps};

%% 8. Anomaly_Summary
low = @(v) double(reshape(ds.(v)(:, :, 72, :), nLon, nLat, nT));
aF  = {"PW", double(ds.PW); "QV_gkg", low("QV_gkg"); "T_C", low("T_C"); "windSpeed", low("windSpeed")};
storm = dayOf >= datetime(2026,7,13,'TimeZone',tz);
Variable = strings(0,1); Method = strings(0,1); Flagged = zeros(0,1); PctFlagged = zeros(0,1);
PctHigh = zeros(0,1); FlagsJul13_14 = zeros(0,1);
for a = 1:size(aF, 1)
    r = remove_diurnal_cycle(aF{a, 2}, t, 3);
    for m = ["zscore", "iqr"]
        [fl, sc] = detect_anomalies(r, m, 'Dim', 3);
        Variable(end+1,1) = aF{a, 1}; Method(end+1,1) = m;                    %#ok<AGROW>
        Flagged(end+1,1) = nnz(fl); PctFlagged(end+1,1) = 100 * nnz(fl) / numel(fl);   %#ok<AGROW>
        PctHigh(end+1,1) = 100 * nnz(fl & sc > 0) / max(nnz(fl), 1);          %#ok<AGROW>
        FlagsJul13_14(end+1,1) = nnz(fl(:, :, storm));                        %#ok<AGROW>
    end
end
anomaly = table(Variable, Method, Flagged, PctFlagged, PctHigh, FlagsJul13_14);
sheets(end+1, :) = {"Anomaly_Summary", anomaly};

%% 9. Advisor_By_Day (region)
pct = @(x) 100 * mean(x(:));
GO_pct = zeros(nd,1); CAUTION_pct = GO_pct; NOGO_pct = GO_pct;
for d = 1:nd
    x = dec(:, :, dayOf == days0(d));
    GO_pct(d) = pct(x == 0); CAUTION_pct(d) = pct(x == 1); NOGO_pct(d) = pct(x == 2);
end
sheets(end+1, :) = {"Advisor_By_Day", table(Day, GO_pct, CAUTION_pct, NOGO_pct)};

%% 10. Advisor_Limiting
notGo  = dec > 0;
Factor = ["Wind"; "Temperature"; "Density altitude"];
LimitingShare_pct = 100 * [nnz(notGo & codes.wind == dec); nnz(notGo & codes.temp == dec); ...
                           nnz(notGo & codes.da == dec)] / max(nnz(notGo), 1);
Caution_limit = [cfg.wind.caution; cfg.temp.caution; cfg.da.caution];
NoGo_limit    = [cfg.wind.nogo;    cfg.temp.nogo;    cfg.da.nogo];
Units = ["m/s"; "C"; "m"];
sheets(end+1, :) = {"Advisor_Limiting", table(Factor, Units, Caution_limit, NoGo_limit, LimitingShare_pct)};

%% 11. SIL_Scenarios
sil = run_sil_scenarios();
sheets(end+1, :) = {"SIL_Scenarios", sil};

%% 12. Validation (T-11, documented in docs/AR-01)
obsPW = 36;  obsT = datetime(2026, 7, 8, 5, 0, 0, 'TimeZone', tz);  tol = 5;
[~, iObs] = min(abs(t - obsT));
diffMM = pw(iObs) - obsPW;
result = "FAIL"; if abs(diffMM) <= tol, result = "PASS"; end
valid = table("T-11", "Precipitable water vs Phoenix balloon (WMO 74626)", string(obsT, 'yyyy-MM-dd HH:mm z'), ...
              obsPW, pw(iObs), diffMM, tol, result, "AR-01", ...
    'VariableNames', {'TestID', 'Description', 'Time', 'Observed_mm', 'Model_mm', 'Difference_mm', ...
                      'Tolerance_mm', 'Result', 'AnomalyReport'});
sheets(end+1, :) = {"Validation", valid};

%% 13. Requirements (from the latest run_tests.m)
covFile = fullfile(root, 'outputs', 'test_results', 'requirement_coverage.csv');
if isfile(covFile)
    reqs = readtable(covFile, 'TextType', 'string');
else
    reqs = table("not available", "Run run_tests.m to create requirement_coverage.csv", ...
                 'VariableNames', {'Requirement', 'Status'});
end
sheets(end+1, :) = {"Requirements", reqs};

%% 14. Key_Findings (numbers filled from the tables above)
iD5 = Height_km == 5;  iD7 = Height_km == 7;
noGoDays = Day(phxDaily.NOGO > 0);
zT = anomaly(anomaly.Variable == "T_C" & anomaly.Method == "zscore", :);
Topic = ["Moisture arrival"; "Regional moisture"; "Deep moistening"; "Wind shift"; ...
         "Heat"; "Advisor limitation"; "Validation"; "Storm cooling"];
Finding = [ ...
    sprintf("Phoenix column moisture (precipitable water) rose from a daily mean of %.1f mm on %s to %.1f mm on %s, climbing from Jul 11, two days before the first rain (Jul 13).", ...
            phxDaily.PWmean_mm(1), Day(1), phxDaily.PWmean_mm(end), Day(end)); ...
    sprintf("Regional mean precipitable water rose from %.1f to %.1f mm; the share of the region above 1 inch went from %.0f%% to %.0f%%.", ...
            mean(pwE, 'all'), mean(pwL, 'all'), 100 * mean(pwE(:) >= 25.4), 100 * mean(pwL(:) >= 25.4)); ...
    sprintf("At 7 km above Phoenix, specific humidity rose from %.1f to %.1f g/kg and relative humidity from %.0f%% to %.0f%%: the moist layer deepened.", ...
            prof.QV_gkg_before(iD7), prof.QV_gkg_after(iD7), prof.RH_pct_before(iD7), prof.RH_pct_after(iD7)); ...
    sprintf("At 5 km above Phoenix, the wind turned from %.0f deg to %.0f deg (direction it blows from) and strengthened from %.1f to %.1f m/s: southeasterly monsoon flow.", ...
            prof.windDirFrom_before(iD5), prof.windDirFrom_after(iD5), prof.windSpeed_before(iD5), prof.windSpeed_after(iD5)); ...
    sprintf("Phoenix afternoon highs (lowest model layer) fell from %.1f C on %s to %.1f C on %s; advisor NO-GO (heat) occurred only on: %s.", ...
            phxDaily.Tmax_C(1), Day(1), min(phxDaily.Tmax_C), Day(find(phxDaily.Tmax_C == min(phxDaily.Tmax_C), 1)), ...
            strjoin(noGoDays, ", ")); ...
    sprintf("On %s (severe storms ~6 PM) the advisor gave %d GO and %d NO-GO decisions at Phoenix: it meets its requirements but cannot detect thunderstorm hazards.", ...
            Day(end), phxDaily.GO(end), phxDaily.NOGO(end)); ...
    sprintf("Precipitable water vs the Phoenix balloon (Jul 8, 5 AM): %.1f vs %.1f mm (%+.1f mm), %s against a +/-%d mm criterion; see AR-01.", ...
            pw(iObs), obsPW, diffMM, result, tol); ...
    sprintf("Temperature anomalies (z-score) totaled %d, %.0f%% of them on Jul 13-14 and %.0f%% unusually cold: storm-cooled air.", ...
            zT.Flagged, 100 * zT.FlagsJul13_14 / max(zT.Flagged, 1), 100 - zT.PctHigh)];
No = (1:numel(Topic))';
sheets(end+1, :) = {"Key_Findings", table(No, Topic, Finding)};

%% Write workbook and CSVs
xlsx = fullfile(options.OutDir, options.FileName);
if isfile(xlsx)
    ws = warning('off', 'all');                 % delete() only warns if the file is locked
    try, delete(xlsx); catch, end
    warning(ws);
    if isfile(xlsx)
        error('export_report:locked', 'Cannot replace %s. Close it in Excel and try again.', xlsx);
    end
end
csvDir = fullfile(options.OutDir, 'report');
if options.WriteCSV && ~isfolder(csvDir), mkdir(csvDir); end

ns = size(sheets, 1);
Sheet = strings(ns, 1); Rows = zeros(ns, 1); Columns = zeros(ns, 1); CSV = strings(ns, 1);
for s = 1:ns
    name = sheets{s, 1};  T = sheets{s, 2};
    writetable(T, xlsx, 'Sheet', name);
    Sheet(s) = name;  Rows(s) = height(T);  Columns(s) = width(T);
    if options.WriteCSV
        CSV(s) = fullfile(csvDir, name + ".csv");
        writetable(T, CSV(s));
    end
end
report = table(Sheet, Rows, Columns, CSV);
end

%% --- local function ---
function v = metaField(ds, name)
    v = "n/a";
    if isfield(ds, 'meta') && isfield(ds.meta, name), v = string(ds.meta.(name)); end
end
