function [log, transcript] = merra2_menu(options)
%MERRA2_MENU  Interactive command-window menu for the analysis system (DR-09).
%
%   merra2_menu()                                   % interactive
%   [log, transcript] = merra2_menu('Inputs', ["1", "0"])   % scripted (automation / tests)
%   merra2_menu('ds', ds, 'OutDir', folder)         % use a loaded dataset; write outputs elsewhere
%   merra2_menu('Inputs', [...], 'Quiet', true)      % print nothing; output only in transcript (tests)
%
%   Every entry is validated: an invalid menu choice, variable, latitude,
%   longitude or time prints a helpful message and asks again instead of
%   crashing. In scripted mode the answers are taken from 'Inputs' in order.
%
%   Outputs:
%     log         the actions performed, e.g. ["dataset_info"; "exit"]
%     transcript  everything the menu printed (for checking in tests)

arguments
    options.ds     struct = struct([])
    options.Inputs string = string.empty
    options.OutDir (1,1) string = ""
    options.Quiet  (1,1) logical = false
end

root = fileparts(fileparts(mfilename('fullpath')));
log = strings(0, 1);
transcript = "";
scripted = ~isempty(options.Inputs);
pos = 0;

%% Load once
if isempty(options.ds)
    f = fullfile(root, 'data', 'processed', 'merra2_SW_2026-07-08_to_14.mat');
    if isfile(f), S = load(f); options.ds = S.ds; else, options.ds = load_merra2(); end
end
raw = options.ds;
ds  = add_derived(raw);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);
ds.units.PW = "mm";
cfg = advisor_settings();
t   = ds.timeLocal;  tz = t.TimeZone;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
k   = find(ds.lev == cfg.level);
lay = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));
wind = lay("windSpeed"); temp = lay("T_C");
da   = density_altitude(lay("PL"), lay("T"), lay("QV"));
[dec, why] = go_no_go(wind, temp, da, cfg);
[iLonP, iLatP, lonP, latP] = nearest_point(ds, 33.45, -112.07);

if options.OutDir == ""
    figDir = fullfile(root, 'outputs', 'figures');
    expDir = fullfile(root, 'outputs', 'exports');
else
    figDir = fullfile(options.OutDir, 'figures');
    expDir = fullfile(options.OutDir, 'exports');
end

%% Main loop
say("\n=== NASA MERRA-2 ATMOSPHERIC ANALYSIS SYSTEM ===\n");
say("Data: %s, %s (%s)\n", metaField('region'), metaField('localDays'), tz);
running = true;
while running
    say("\n--------------------------------------------------\n");
    say(" 1  Dataset information\n");
    say(" 2  Data quality check\n");
    say(" 3  Descriptive statistics\n");
    say(" 4  Phoenix day-by-day summary\n");
    say(" 5  Go/no-go advisor: decision for a place and time\n");
    say(" 6  Run advisor scenario (SIL) tests\n");
    say(" 7  Regenerate all figures\n");
    say(" 8  Build Excel report\n");
    say(" 9  Run all automated tests\n");
    say(" 0  Exit\n");
    say("--------------------------------------------------\n");
    choice = askChoice("Select an option (0-9): ", 0:9);
    switch choice
        case 1, optDatasetInfo();  log(end+1, 1) = "dataset_info";   %#ok<AGROW>
        case 2, optQuality();      log(end+1, 1) = "data_quality";   %#ok<AGROW>
        case 3, optStats();        log(end+1, 1) = "statistics";     %#ok<AGROW>
        case 4, optPhoenixDaily(); log(end+1, 1) = "phoenix_daily";  %#ok<AGROW>
        case 5, optAdvisor();      log(end+1, 1) = "advisor_query";  %#ok<AGROW>
        case 6, optSIL();          log(end+1, 1) = "sil_scenarios";  %#ok<AGROW>
        case 7, optFigures();      log(end+1, 1) = "figures";        %#ok<AGROW>
        case 8, optReport();       log(end+1, 1) = "report";         %#ok<AGROW>
        case 9, optTests();        log(end+1, 1) = "tests";          %#ok<AGROW>
        case 0
            say("Exiting. Goodbye.\n");
            log(end+1, 1) = "exit";                                   %#ok<AGROW>
            running = false;
    end
end

%% ================= Menu options =================
    function optDatasetInfo()
        say("\nDATASET\n");
        say("  Source          : %s\n", metaField('source'));
        say("  Region          : %s\n", metaField('region'));
        say("  Local days      : %s (%s)\n", metaField('localDays'), tz);
        say("  Timestamps      : %d (every 3 hours)\n", nT);
        say("  Grid            : %d lon x %d lat x %d levels\n", nLon, nLat, numel(ds.lev));
        say("  Values/variable : %d\n", numel(raw.T));
        say("  Phoenix point   : %.3fN, %.3fW\n", latP, abs(lonP));
    end

    function optQuality()
        say("\nDATA QUALITY (valid ranges in validate_merra2.m)\n");
        rep = validate_merra2(raw);
        sayTable(rep(:, {'Variable', 'ValidMin', 'ValidMax', 'NumValues', 'NumMissing', 'NumFlagged'}));
        say("Total flagged values: %d\n", sum(rep.NumFlagged));
    end

    function optStats()
        vars  = ["T_C", "QV_gkg", "RH_pct", "windSpeed", "windDirFrom", "PW"];
        names = ["Temperature (C)", "Specific humidity (g/kg)", "Relative humidity (%)", ...
                 "Wind speed (m/s)", "Wind direction (deg from)", "Precipitable water (mm)"];
        say("\nVariables:\n");
        for i = 1:numel(vars), say("  %d  %s\n", i, names(i)); end
        v = askChoice(sprintf("Select a variable (1-%d): ", numel(vars)), 1:numel(vars));
        say("  1  Whole region\n  2  Phoenix grid point\n");
        s = askChoice("Select scope (1-2): ", 1:2);
        if s == 1
            T = describe_stats(ds, vars(v), 'Levels', 72);
        else
            T = describe_stats(ds, vars(v), 'Levels', 72, 'LatRange', latP * [1 1], 'LonRange', lonP * [1 1]);
        end
        scopes = ["whole region", "Phoenix"];
        say("\n%s, %s (lowest model layer; PW = whole column)\n", names(v), scopes(s));
        sayTable(T(:, {'Variable', 'N', 'Mean', 'Median', 'Std', 'Min', 'Max', 'P5', 'P95'}));
    end

    function optPhoenixDaily()
        dayOf = dateshift(t, 'start', 'day'); days0 = unique(dayOf);
        P = @(x) squeeze(x(iLonP, iLatP, :));
        tP = P(temp); qP = P(lay("QV_gkg")); pP = P(ds.PW); wP = P(wind); dP = P(dec);
        f = @(x, fn) arrayfun(@(d) fn(x(dayOf == d)), days0);
        T = table(string(days0, 'eee MMM dd'), f(tP, @max), f(qP, @mean), f(pP, @mean), f(wP, @max), ...
                  f(dP == 0, @nnz), f(dP == 1, @nnz), f(dP == 2, @nnz), 'VariableNames', ...
                  {'Day', 'Tmax_C', 'QVmean_gkg', 'PWmean_mm', 'WindMax_ms', 'GO', 'CAUTION', 'NOGO'});
        say("\nPHOENIX DAY BY DAY (lowest model layer, 8 snapshots/day)\n");
        sayTable(T);
    end

    function optAdvisor()
        say("\nGO/NO-GO ADVISOR (%s; educational model, not for real flight decisions)\n", cfg.name);
        la = askNumber(sprintf("Latitude (%.1f to %.1f, e.g. 33.45): ", min(ds.lat), max(ds.lat)), ...
                       min(ds.lat), max(ds.lat), "latitude");
        lo = askNumber(sprintf("Longitude (%.1f to %.1f, e.g. -112.07): ", min(ds.lon), max(ds.lon)), ...
                       min(ds.lon), max(ds.lon), "longitude");
        tt = askTime(sprintf("Local time, yyyy-MM-dd HH:mm (%s to %s): ", ...
                     string(t(1), 'yyyy-MM-dd HH:mm'), string(t(end), 'yyyy-MM-dd HH:mm')));
        [iLo, iLa, lonG, latG] = nearest_point(ds, la, lo);
        [~, it] = min(abs(t - tt));
        say("\n  Grid point used : %.3fN, %.3fW (nearest to %.3f, %.3f)\n", latG, abs(lonG), la, lo);
        say("  Time used       : %s MST (nearest 3-hourly snapshot)\n", string(t(it), 'yyyy-MM-dd HH:mm'));
        say("  Wind            : %.1f m/s\n", wind(iLo, iLa, it));
        say("  Temperature     : %.1f C\n", temp(iLo, iLa, it));
        say("  Density altitude: %.0f m\n", da(iLo, iLa, it));
        say("  DECISION        : %s\n", cfg.labels(dec(iLo, iLa, it) + 1));
        say("  Reason          : %s\n", why(iLo, iLa, it));
    end

    function optSIL()
        R = run_sil_scenarios();
        say("\nADVISOR SCENARIO (SIL) TESTS\n");
        sayTable(R(:, {'ID', 'Requirement', 'ExpectedDecision', 'ActualDecision', 'Pass'}));
        say("%d of %d scenarios passed\n", nnz(R.Pass), height(R));
    end

    function optFigures()
        say("\nRegenerating figures in %s ...\n", figDir);
        files = make_figures('ds', raw, 'OutDir', figDir);
        say("%d of %d figures created\n", nnz(files.Created), height(files));
        if any(~files.Created)
            say("Failed: %s (close any open copies and try again)\n", strjoin(files.Name(~files.Created), ", "));
        end
    end

    function optReport()
        say("\nBuilding Excel report in %s ...\n", expDir);
        try
            rep = export_report('ds', raw, 'OutDir', expDir);
            say("Workbook written with %d sheets: %s\n", height(rep), ...
                fullfile(expDir, "NASA_MERRA2_Analysis_Report.xlsx"));
        catch me
            say("Report not written: %s\n", me.message);
        end
    end

    function optTests()
        say("\nRunning all automated tests (this takes a minute) ...\n");
        out = run_test_suite('Verbose', false);
        say("%d tests: %d passed, %d failed | %d of 12 requirements have tests\n", ...
            out.nTests, out.nPass, out.nFail, out.nCovered);
    end

%% ================= Input helpers (validation) =================
    function s = ask(prompt)
        if scripted
            pos = pos + 1;
            if pos > numel(options.Inputs)
                error('merra2_menu:noInput', 'Ran out of scripted inputs after %d answers.', numel(options.Inputs));
            end
            s = strtrim(options.Inputs(pos));
            say("%s%s\n", prompt, s);
        else
            s = strtrim(string(input(char(prompt), 's')));
            transcript = transcript + prompt + s + newline;
        end
    end

    function n = askChoice(prompt, valid)
        while true
            s = ask(prompt);
            n = str2double(s);
            if ~isnan(n) && n == round(n) && ismember(n, valid), return; end
            say("  Invalid choice ""%s"". Please enter one of: %s\n", s, strjoin(string(valid), ", "));
        end
    end

    function x = askNumber(prompt, lo, hi, what)
        while true
            s = ask(prompt);
            x = str2double(s);
            if ~isnan(x) && isfinite(x) && x >= lo && x <= hi, return; end
            say("  Invalid %s ""%s"": enter a number between %.3f and %.3f.\n", what, s, lo, hi);
        end
    end

    function tt = askTime(prompt)
        while true
            s = ask(prompt);
            try
                tt = datetime(s, 'InputFormat', 'yyyy-MM-dd HH:mm', 'TimeZone', tz);
                if tt >= t(1) - minutes(90) && tt <= t(end) + minutes(90), return; end
                say("  Time %s is outside the data (%s to %s).\n", s, ...
                    string(t(1), 'yyyy-MM-dd HH:mm'), string(t(end), 'yyyy-MM-dd HH:mm'));
            catch
                say("  Invalid time ""%s"": use the format yyyy-MM-dd HH:mm, e.g. 2026-07-14 17:00.\n", s);
            end
        end
    end

%% ================= Output helpers =================
    function say(fmt, varargin)
        s = string(sprintf(fmt, varargin{:}));
        if ~options.Quiet, fprintf('%s', s); end
        transcript = transcript + s;
    end

    function sayTable(T)
        say("%s\n", formattedDisplayText(T));
    end

    function v = metaField(name)
        v = "n/a";
        if isfield(ds, 'meta') && isfield(ds.meta, name), v = string(ds.meta.(name)); end
    end
end
