function summary = run_all(options)
%RUN_ALL  Run the whole pipeline with one command, from the project folder.
%
%   run_all                         % import -> validate -> tests -> figures -> report
%   run_all('RunTests', false)      % skip the test stage
%   s = run_all('Figures', false, 'Report', false)   % returns a summary struct
%   run_all('Quiet', true)          % print nothing (used by the tests)
%
%   Stages:
%     1. Check data     the 8 daily files for Jul 8-15 UTC are in data/raw
%                       (if not: run src/download_merra2.m first)
%     2. Import         load_merra2 -> data/processed/merra2_SW_2026-07-08_to_14.mat
%     3. Validate       validate_merra2 (missing / out-of-range values)
%     4. Tests          run_test_suite (all automated tests + requirement coverage)
%     5. Figures        make_figures (8 portfolio figures)
%     6. Report         export_report (Excel workbook + CSVs)
%     7. Test report    write_test_report -> docs/TEST_REPORT.md
%
%   Quality gate: if any test fails, figures and report are NOT regenerated,
%   so published outputs always come from code that passed its tests.
%
%   Options: RunTests, Figures, Report, TestReport (logical); ProcessedFile and OutDir
%   (redirect outputs, used by the tests).

arguments
    options.RunTests      (1,1) logical = true
    options.Figures       (1,1) logical = true
    options.Report        (1,1) logical = true
    options.TestReport    (1,1) logical = true
    options.ProcessedFile (1,1) string  = ""
    options.OutDir        (1,1) string  = ""
    options.Quiet         (1,1) logical = false
end
say = @(varargin) printIfLoud(options.Quiet, varargin{:});

root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if options.ProcessedFile == ""
    options.ProcessedFile = fullfile(root, 'data', 'processed', 'merra2_SW_2026-07-08_to_14.mat');
end
if options.OutDir == ""
    figDir = fullfile(root, 'outputs', 'figures');
    expDir = fullfile(root, 'outputs', 'exports');
    docFile = fullfile(root, 'docs', 'TEST_REPORT.md');
else
    figDir = fullfile(options.OutDir, 'figures');
    expDir = fullfile(options.OutDir, 'exports');
    docFile = fullfile(options.OutDir, 'docs', 'TEST_REPORT.md');
end

Stage = ["1 Check data"; "2 Import"; "3 Validate"; "4 Tests"; "5 Figures"; "6 Report"; "7 Test report"];
Status = repmat("not run", 7, 1);  Seconds = zeros(7, 1);  Detail = strings(7, 1);
say('=== MERRA-2 ANALYSIS PIPELINE ===\n');
tAll = tic;

%% 1. Check data
t0 = tic;
rawDir = fullfile(root, 'data', 'raw');
utcDays = datetime(2026, 7, 8) : datetime(2026, 7, 15);
need = fullfile(rawDir, "MERRA2_400.inst3_3d_asm_Nv." + string(utcDays, 'yyyyMMdd') + "_SW.nc4");
missing = need(~isfile(need));
Seconds(1) = toc(t0);
if ~isempty(missing)
    Status(1) = "FAILED";
    Detail(1) = sprintf("%d of %d files missing: run src/download_merra2.m", numel(missing), numel(need));
    finish();
    error('run_all:missingData', '%s', Detail(1));
end
Status(1) = "ok"; Detail(1) = sprintf("%d daily files present", numel(need));
report(1);

%% 2. Import
t0 = tic;
ds = load_merra2();
pf = options.ProcessedFile;
if ~isfolder(fileparts(pf)), mkdir(fileparts(pf)); end
save(pf, 'ds', '-v7');
Seconds(2) = toc(t0); Status(2) = "ok";
Detail(2) = sprintf("%d timestamps, %s; saved %s", numel(ds.timeLocal), ds.meta.localDays, pf);
report(2);

%% 3. Validate
t0 = tic;
rep = validate_merra2(ds);
Seconds(3) = toc(t0); Status(3) = "ok";
Detail(3) = sprintf("%d values checked, %d flagged", sum(rep.NumValues), sum(rep.NumFlagged));
report(3);

%% 4. Tests (quality gate)
gateClosed = false;
if options.RunTests
    t0 = tic;
    say('    running tests (about a minute) ...\n');
    out = run_test_suite('Verbose', false);
    Seconds(4) = toc(t0);
    Detail(4) = sprintf("%d/%d passed, %d of 12 requirements have tests", out.nPass, out.nTests, out.nCovered);
    if out.nFail > 0 || out.nIncomplete > 0
        Status(4) = "FAILED"; gateClosed = true;
    else
        Status(4) = "ok";
    end
    report(4);
else
    Status(4) = "skipped"; Detail(4) = "RunTests = false"; report(4);
end

%% 5. Figures
if gateClosed
    Status(5) = "skipped"; Detail(5) = "quality gate: tests failed";
elseif ~options.Figures
    Status(5) = "skipped"; Detail(5) = "Figures = false";
else
    t0 = tic;
    files = make_figures('ds', ds, 'OutDir', figDir);
    Seconds(5) = toc(t0);
    Detail(5) = sprintf("%d of %d figures -> %s", nnz(files.Created), height(files), figDir);
    if all(files.Created), Status(5) = "ok"; else, Status(5) = "FAILED"; end
end
report(5);

%% 6. Report
if gateClosed
    Status(6) = "skipped"; Detail(6) = "quality gate: tests failed";
elseif ~options.Report
    Status(6) = "skipped"; Detail(6) = "Report = false";
else
    t0 = tic;
    try
        sheets = export_report('ds', ds, 'OutDir', expDir);
        Status(6) = "ok";
        Detail(6) = sprintf("%d sheets -> %s", height(sheets), fullfile(expDir, "NASA_MERRA2_Analysis_Report.xlsx"));
    catch me
        Status(6) = "FAILED"; Detail(6) = string(me.message);
    end
    Seconds(6) = toc(t0);
end
report(6);

%% 7. Test report
if gateClosed
    Status(7) = "skipped"; Detail(7) = "quality gate: tests failed";
elseif ~options.TestReport
    Status(7) = "skipped"; Detail(7) = "TestReport = false";
else
    t0 = tic;
    try
        tr = write_test_report('ds', ds, 'OutFile', docFile);
        Status(7) = "ok";
        Detail(7) = sprintf("%d/%d tests, %d/%d SIL -> %s", tr.nPass, tr.nTests, tr.silPassed, tr.silTotal, docFile);
    catch me
        Status(7) = "FAILED"; Detail(7) = string(me.message);
    end
    Seconds(7) = toc(t0);
end
report(7);

s = finish();
if nargout > 0, summary = s; end          % no "ans = struct" printout when called as plain run_all

    function report(i)
        say('  %-13s %-8s %6.1f s  %s\n', Stage(i), Status(i), Seconds(i), Detail(i));
    end

    function res = finish()
        res.stages = table(Stage, Status, Seconds, Detail);
        res.ok = all(ismember(Status, ["ok", "skipped"]));
        res.totalSeconds = toc(tAll);
        if res.ok, verdict = "PIPELINE COMPLETE"; else, verdict = "PIPELINE STOPPED - see FAILED stage"; end
        say('=== %s (%.1f s) ===\n', verdict, res.totalSeconds);
    end
end

function printIfLoud(quiet, fmt, varargin)
    if ~quiet, fprintf(fmt, varargin{:}); end
end
