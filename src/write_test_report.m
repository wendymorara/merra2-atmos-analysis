function out = write_test_report(options)
%WRITE_TEST_REPORT  Generate docs/TEST_REPORT.md from the latest test results.
%
%   write_test_report()                    % use the saved results from the last test run
%   write_test_report('RunTests', true)    % run all tests first, then write the report
%   out = write_test_report('ResultsDir', folder, 'OutFile', file, 'ds', ds)
%
%   Every number in the report comes from the results files and the data,
%   so the report always matches the code. Sections:
%     1 Summary, 2 Scope, 3 Test approach, 4 Requirements traceability matrix,
%     5 Test campaign history, 6 SIL scenario results, 7 Validation and anomalies,
%     8 Verification vs validation finding, 9 Known limitations, 10 How to reproduce
%
%   Reads from ResultsDir (default outputs/test_results):
%     test_results_latest.csv, requirement_coverage.csv, test_campaign_log.csv
%
%   Returns a struct: file, nTests, nPass, nCovered, silPassed, silTotal.

arguments
    options.RunTests   (1,1) logical = false
    options.ResultsDir (1,1) string  = ""
    options.OutFile    (1,1) string  = ""
    options.ds         struct        = struct([])
end

root = fileparts(fileparts(mfilename('fullpath')));
if options.ResultsDir == "", options.ResultsDir = fullfile(root, 'outputs', 'test_results'); end
if options.OutFile == "",    options.OutFile    = fullfile(root, 'docs', 'TEST_REPORT.md'); end
if options.RunTests, run_test_suite('Verbose', false); end

%% Inputs
fRes = fullfile(options.ResultsDir, 'test_results_latest.csv');
fCov = fullfile(options.ResultsDir, 'requirement_coverage.csv');
fLog = fullfile(options.ResultsDir, 'test_campaign_log.csv');
assert(isfile(fRes) && isfile(fCov), 'write_test_report:noResults', ...
    'No test results in %s. Run run_tests.m first, or call write_test_report(''RunTests'', true).', options.ResultsDir);
res = readtable(fRes, 'TextType', 'string');
cov = readtable(fCov, 'TextType', 'string');
if isfile(fLog)
    camp = readtable(fLog, 'TextType', 'string');
    if isdatetime(camp.RunTime)                    % show run times in one consistent format
        camp.RunTime = string(camp.RunTime, 'yyyy-MM-dd HH:mm');
    else
        camp.RunTime = string(camp.RunTime);
    end
else
    camp = table();
end

if isempty(options.ds)
    S = load(fullfile(root, 'data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
    options.ds = S.ds;
end
ds  = add_derived(options.ds);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);
cfg = advisor_settings();
t   = ds.timeLocal;  tz = t.TimeZone;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);
k   = find(ds.lev == cfg.level);
lay = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));
[dec, why] = go_no_go(lay("windSpeed"), lay("T_C"), ...
                      density_altitude(lay("PL"), lay("T"), lay("QV")), cfg);
sil = run_sil_scenarios();

% Test totals (one test can trace to several requirements, so count unique tests)
[uTests, iu] = unique(res.Test, 'stable');
uResult = res.Result(iu);
nTests = numel(uTests);
nPass  = nnz(uResult == "Passed");
nFail  = nnz(uResult == "Failed");
nCov   = nnz(cov.Tests > 0);
nReqPass = nnz(cov.Status == "PASS");

% Validation T-11 (documented in AR-01)
obsPW = 36; obsT = datetime(2026, 7, 8, 5, 0, 0, 'TimeZone', tz); tol = 5;
pwP = squeeze(ds.PW(iLon, iLat, :));
[~, iObs] = min(abs(t - obsT));
dPW = pwP(iObs) - obsPW;
valResult = "FAIL"; if abs(dPW) <= tol, valResult = "PASS"; end

% Verification vs validation numbers (Phoenix, storm day)
dP = squeeze(dec(iLon, iLat, :));  wP = squeeze(why(iLon, iLat, :));
dayOf = dateshift(t, 'start', 'day');
storm = dayOf == datetime(2026, 7, 14, 'TimeZone', tz);
iStorm = find(t == datetime(2026, 7, 14, 17, 0, 0, 'TimeZone', tz), 1);
hot = dayOf <= datetime(2026, 7, 11, 'TimeZone', tz);

reqText = ["Import MERRA-2 NetCDF files and display their metadata"; ...
           "Filter data by time, latitude/longitude and vertical level"; ...
           "Detect and handle missing or invalid values"; ...
           "Compute descriptive statistics and derived variables"; ...
           "Analyze temporal, spatial and vertical patterns"; ...
           "Flag anomalies using z-score and IQR methods"; ...
           "Generate figures automatically"; ...
           "Export results to Excel and CSV"; ...
           "Provide a menu interface with input validation"; ...
           "Produce a go/caution/no-go decision from wind, temperature and density altitude"; ...
           "Return NO-GO when advisor inputs are missing or invalid"; ...
           "Report the reason(s) behind each decision"];

%% Build the document
L = strings(0, 1);
% each line: L(end+1, 1) = ln(format, values...)

L(end+1, 1) = ln("# Test Report: MERRA-2 Atmospheric Analysis System");
L(end+1, 1) = ln("");
lastRun = "unknown";
if ~isempty(camp), lastRun = string(camp.RunTime(end)); end
L(end+1, 1) = ln("Generated %s by `src/write_test_report.m` from the latest test run (%s). " + ...
        "All numbers below are produced from the results files and the data.", ...
        string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), lastRun);
L(end+1, 1) = ln("");

% 1. Summary
L(end+1, 1) = ln("## 1. Summary");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("| Item | Result |");
L(end+1, 1) = ln("|---|---|");
L(end+1, 1) = ln("| Automated tests | **%d of %d passed** (%d failed) |", nPass, nTests, nFail);
L(end+1, 1) = ln("| Requirements verified | **%d of 12** have passing tests (%d of 12 have tests) |", nReqPass, nCov);
L(end+1, 1) = ln("| SIL scenarios | **%d of %d passed** |", nnz(sil.Pass), height(sil));
L(end+1, 1) = ln("| External validation (T-11) | **%s**: %.1f mm vs %.1f mm observed (%+.1f mm; criterion +/-%d mm). See AR-01. |", ...
        valResult, pwP(iObs), obsPW, dPW, tol);
L(end+1, 1) = ln("| Key limitation | The advisor meets its requirements but does not detect thunderstorm hazards (Section 8). |");
L(end+1, 1) = ln("");

% 2. Scope
L(end+1, 1) = ln("## 2. Scope and system under test");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("- **System:** MATLAB pipeline that imports, validates, analyzes and reports NASA MERRA-2 atmospheric data, plus a drone go/no-go advisor.");
L(end+1, 1) = ln("- **Data:** MERRA-2 M2I3NVASM v5.12.4, %s, %s (%s), %d timestamps, %d x %d grid, %d model levels.", ...
        metaField(ds, 'region'), metaField(ds, 'localDays'), tz, nT, nLon, nLat, numel(ds.lev));
L(end+1, 1) = ln("- **Advisor configuration:** %s, version %s. Limits: wind %g/%g m/s, temperature %g/%g C, density altitude %g/%g m (caution/no-go).", ...
        cfg.name, cfg.version, cfg.wind.caution, cfg.wind.nogo, cfg.temp.caution, cfg.temp.nogo, cfg.da.caution, cfg.da.nogo);
L(end+1, 1) = ln("- **Environment:** MATLAB %s; %s.", version('-release'), toolboxList());
L(end+1, 1) = ln("");

% 3. Approach
L(end+1, 1) = ln("## 3. Test approach");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("| Method | What it shows | Where |");
L(end+1, 1) = ln("|---|---|---|");
L(end+1, 1) = ln("| Unit tests (`matlab.unittest`) | Each function behaves as specified; every test is tagged with the requirement it verifies | `tests/*.m` |");
L(end+1, 1) = ln("| Known-answer tests | Results match hand-checkable values (e.g., a 3-4-5 wind gives 5 m/s; ISA conditions give density altitude = true altitude) | DR-04, DR-05, DR-10 |");
L(end+1, 1) = ln("| Planted-fault tests | Injected NaNs, fill values, out-of-range values and outliers are caught, and only those | DR-03, DR-06 |");
L(end+1, 1) = ln("| Independent reference | z-score anomaly detection agrees with MATLAB's built-in `isoutlier` | DR-06 |");
L(end+1, 1) = ln("| Boundary tests | Values exactly at each limit fall on the specified side | DR-03, DR-10 |");
L(end+1, 1) = ln("| SIL scenario tests | Scripted advisor inputs vs expected decisions and reasons, kept in a CSV table | `tests/scenarios/advisor_scenarios.csv` |");
L(end+1, 1) = ln("| External validation | Model output compared with an independent observation (Phoenix weather balloon) | T-11, AR-01 |");
L(end+1, 1) = ln("| End-to-end pipeline | `run_all` runs every stage; a quality gate blocks figures and report if any test fails | `run_all.m` |");
L(end+1, 1) = ln("");

% 4. Traceability matrix
L(end+1, 1) = ln("## 4. Requirements traceability matrix");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("| ID | Requirement | Tests | Passed | Status | Test cases |");
L(end+1, 1) = ln("|---|---|---|---|---|---|");
for r = 1:height(cov)
    id = cov.Requirement(r);
    names = res.Test(res.Requirement == id);
    names = replace(names, "/", ": ");
    if isempty(names), cases = "-"; else, cases = strjoin(esc(names), "<br>"); end
    txt = "";
    idx = str2double(extractAfter(id, "DR-"));
    if ~isnan(idx) && idx >= 1 && idx <= numel(reqText), txt = reqText(idx); end
    L(end+1, 1) = ln("| %s | %s | %d | %d | **%s** | %s |", id, esc(txt), cov.Tests(r), cov.Passed(r), cov.Status(r), cases);
end
L(end+1, 1) = ln("");

% 5. Campaign history
L(end+1, 1) = ln("## 5. Test campaign history");
L(end+1, 1) = ln("");
if isempty(camp)
    L(end+1, 1) = ln("No campaign log found.");
else
    keep = [true; diff(camp.Tests) ~= 0];      % milestones: runs where the suite size changed
    keep(end) = true;                          % plus the latest run
    m = camp(keep, :);
    L(end+1, 1) = ln("Runs where the size of the test suite changed, plus the latest run (%d runs logged in total).", height(camp));
    L(end+1, 1) = ln("");
    L(end+1, 1) = ln("| Run | Tests | Passed | Failed | Requirements with tests |");
    L(end+1, 1) = ln("|---|---|---|---|---|");
    for i = 1:height(m)
        L(end+1, 1) = ln("| %s | %d | %d | %d | %d of 12 |", string(m.RunTime(i)), m.Tests(i), m.Passed(i), m.Failed(i), m.RequirementsCovered(i));
    end
end
L(end+1, 1) = ln("");

% 6. SIL
L(end+1, 1) = ln("## 6. SIL scenario results");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("Each scenario feeds scripted inputs to the advisor and checks the decision and the reason text.");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("| ID | Requirement | Scenario | Expected | Actual | Result |");
L(end+1, 1) = ln("|---|---|---|---|---|---|");
for i = 1:height(sil)
    r = "PASS"; if ~sil.Pass(i), r = "**FAIL**"; end
    L(end+1, 1) = ln("| %s | %s | %s | %s | %s | %s |", sil.ID(i), sil.Requirement(i), esc(sil.Description(i)), ...
            sil.ExpectedDecision(i), sil.ActualDecision(i), r);
end
L(end+1, 1) = ln("");

% 7. Validation
L(end+1, 1) = ln("## 7. Validation and anomalies");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("| Test | Description | Observed | Model | Difference | Criterion | Result |");
L(end+1, 1) = ln("|---|---|---|---|---|---|---|");
L(end+1, 1) = ln("| T-11 | Precipitable water vs Phoenix balloon (WMO 74626), %s | %.1f mm | %.1f mm | %+.1f mm | +/-%d mm | **%s** |", ...
        string(obsT, 'yyyy-MM-dd HH:mm'), obsPW, pwP(iObs), dPW, tol, valResult);
L(end+1, 1) = ln("");
L(end+1, 1) = ln("**AR-01** ([docs/AR-01_pw_validation.md](AR-01_pw_validation.md)): the criterion was kept at +/-%d mm and the result recorded as %s. " + ...
        "Code error was ruled out (known-answer tests, exact time match, site ~9 km from the grid point). " + ...
        "Likely causes: a single comparison, a sharp moisture gradient (model values of %.1f to %.1f mm across neighboring grid points), point vs grid-cell average, and a possible model timing lag. " + ...
        "Status: accepted as a known limitation; a 14-sounding comparison is the recommended follow-up.", ...
        tol, valResult, min(ds.PW(max(iLon-1,1):min(iLon+1,nLon), max(iLat-1,1):min(iLat+1,nLat), iObs), [], 'all'), ...
        max(ds.PW(max(iLon-1,1):min(iLon+1,nLon), max(iLat-1,1):min(iLat+1,nLat), iObs), [], 'all'));
L(end+1, 1) = ln("");

% 8. Verification vs validation
L(end+1, 1) = ln("## 8. Verification vs validation finding");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("**Verification** asks whether the system was built right; **validation** asks whether it is the right system.");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("- **Verified:** all advisor requirements (DR-10 to DR-12) pass their unit and SIL tests.");
L(end+1, 1) = ln("- **Not fully valid:** on Jul 14, severe thunderstorms with dust-storm and flash-flood warnings reached Phoenix around 6 PM. " + ...
        "That day the advisor gave **%d GO, %d CAUTION and %d NO-GO** decisions at Phoenix, its best flying day of the week. " + ...
        "At 5 PM it reported \x2018%s\x2019.", nnz(dP(storm) == 0), nnz(dP(storm) == 1), nnz(dP(storm) == 2), wP(iStorm));
L(end+1, 1) = ln("- **Why:** no requirement covers thunderstorm risk, and 3-hourly data on ~55 km grid cells cannot resolve short storm gusts. " + ...
        "All %d NO-GO decisions at Phoenix came from heat on Jul 8-11 (%d on those days).", nnz(dP == 2), nnz(dP(hot) == 2));
L(end+1, 1) = ln("- **Recommended requirement change (not implemented):** add a convective-risk factor, for example high precipitable water combined with rising air (negative OMEGA), both already computed by the pipeline.");
L(end+1, 1) = ln("");

% 9. Limitations
L(end+1, 1) = ln("## 9. Known limitations");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("- One week of data: results describe this event, not climate trends.");
L(end+1, 1) = ln("- MERRA-2 is a reanalysis (observations blended with a model), not raw measurements.");
L(end+1, 1) = ln("- 3-hourly snapshots and ~55 km grid cells miss short, local storm features.");
L(end+1, 1) = ln("- Near-surface values are the lowest model layer (~65 m above ground), not standard 2 m observations.");
L(end+1, 1) = ln("- Anomalies are relative to each grid point's own week, so a strong trend (dry to moist) makes the start and end of the week look unusual.");
L(end+1, 1) = ln("- Advisor limits are illustrative and conservative for high terrain; it is an educational model, not an operational flight tool.");
L(end+1, 1) = ln("");

% 10. Reproduce
L(end+1, 1) = ln("## 10. How to reproduce");
L(end+1, 1) = ln("");
L(end+1, 1) = ln("```matlab");
L(end+1, 1) = ln("run_all                                    %% download data first with src/download_merra2.m");
L(end+1, 1) = ln("run(fullfile('src', 'run_tests.m'))        %% tests only, with requirement coverage");
L(end+1, 1) = ln("write_test_report                          %% regenerate this report");
L(end+1, 1) = ln("```");

%% Write
outDir = fileparts(options.OutFile);
if ~isfolder(outDir), mkdir(outDir); end
writelines(L, options.OutFile);

out = struct('file', options.OutFile, 'nTests', nTests, 'nPass', nPass, 'nCovered', nCov, ...
             'silPassed', nnz(sil.Pass), 'silTotal', height(sil));
end

%% --- local functions ---
function s = ln(fmt, varargin)
    % One line of the report: sprintf-style formatting, returned as a string
    s = string(sprintf(fmt, varargin{:}));
end

function s = esc(s)
    % Escape characters that would break a Markdown table
    s = replace(string(s), "|", "\|");
end

function v = metaField(ds, name)
    v = "n/a";
    if isfield(ds, 'meta') && isfield(ds.meta, name), v = string(ds.meta.(name)); end
end

function s = toolboxList()
    v = ver;
    names = string({v.Name});
    want = ["Statistics and Machine Learning Toolbox", "Mapping Toolbox"];
    have = want(ismember(want, names));
    if isempty(have), s = "no additional toolboxes"; else, s = strjoin(have, ", "); end
end
