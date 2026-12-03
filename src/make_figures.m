function files = make_figures(options)
%MAKE_FIGURES  Regenerate every portfolio figure in one run (DR-07).
%
%   files = make_figures()                                  % all figures -> outputs/figures
%   files = make_figures('Figures', ["pw_maps", "phx_decisions"])
%   files = make_figures('ds', ds, 'OutDir', folder, 'Visible', false, 'Resolution', 100)
%
%   Options:
%     ds          dataset from load_merra2 (default: load data/processed/*.mat)
%     OutDir      output folder (default: outputs/figures)
%     Figures     "all" or any of the names below
%     Resolution  PNG resolution in dpi (default 200)
%     Visible     show figure windows while drawing (default false)
%
%   Figures (name -> file):
%     phx_timeseries    phx_timeseries.png            Phoenix moisture, temperature, wind
%     phx_diurnal_T     phx_diurnal_T.png             Daily heating cycle
%     pw_maps           pw_maps_early_late.png        Regional moisture before/after + winds
%     phx_profiles      phx_profiles_early_late.png   Phoenix vertical profiles
%     anomalies         anomalies_per_day.png         Anomalies per day (z-score, IQR)
%     density_altitude  density_altitude.png          Density altitude map + Phoenix timeline
%     decision_map      advisor_decision_map.png      Share of time GO / NO-GO
%     phx_decisions     advisor_phoenix_timeline.png  Phoenix go/no-go timeline
%
%   Returns a table: Name, File, Created, SizeKB, Message.

arguments
    options.ds         struct = struct([])
    options.OutDir     (1,1) string = ""
    options.Figures    string = "all"
    options.Resolution (1,1) double {mustBePositive} = 200
    options.Visible    (1,1) logical = false
end

registry = [ ...
    "phx_timeseries",   "phx_timeseries.png"; ...
    "phx_diurnal_T",    "phx_diurnal_T.png"; ...
    "pw_maps",          "pw_maps_early_late.png"; ...
    "phx_profiles",     "phx_profiles_early_late.png"; ...
    "anomalies",        "anomalies_per_day.png"; ...
    "density_altitude", "density_altitude.png"; ...
    "decision_map",     "advisor_decision_map.png"; ...
    "phx_decisions",    "advisor_phoenix_timeline.png"];

if isequal(options.Figures, "all")
    names = registry(:, 1);
else
    names = options.Figures(:);
    unknown = setdiff(names, registry(:, 1));
    assert(isempty(unknown), 'make_figures: unknown figure name(s): %s', strjoin(unknown, ", "));
end

root = fileparts(fileparts(mfilename('fullpath')));
if options.OutDir == "", options.OutDir = fullfile(root, 'outputs', 'figures'); end
if ~isfolder(options.OutDir), mkdir(options.OutDir); end

if isempty(options.ds)
    S = load(fullfile(root, 'data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
    options.ds = S.ds;
end
C = buildContext(options.ds);

n = numel(names);
File = strings(n, 1); Created = false(n, 1); SizeKB = nan(n, 1); Message = strings(n, 1);
vis = "off"; if options.Visible, vis = "on"; end

for i = 1:n
    file = fullfile(options.OutDir, registry(registry(:, 1) == names(i), 2));
    File(i) = file;
    fig = figure('Visible', vis, 'Color', 'w');
    try
        switch names(i)
            case "phx_timeseries",   drawPhxTimeseries(fig, C);
            case "phx_diurnal_T",    drawPhxDiurnal(fig, C);
            case "pw_maps",          drawPwMaps(fig, C);
            case "phx_profiles",     drawPhxProfiles(fig, C);
            case "anomalies",        drawAnomalies(fig, C);
            case "density_altitude", drawDensityAltitude(fig, C);
            case "decision_map",     drawDecisionMap(fig, C);
            case "phx_decisions",    drawPhxDecisions(fig, C);
        end
        drawnow;
        exportgraphics(fig, file, 'Resolution', options.Resolution);
        d = dir(file);
        Created(i) = true; SizeKB(i) = d.bytes / 1024; Message(i) = "ok";
    catch me
        Message(i) = string(me.message);
    end
    close(fig);
end

files = table(names, File, Created, SizeKB, Message, ...
              'VariableNames', {'Name', 'File', 'Created', 'SizeKB', 'Message'});
if any(~Created)
    warning('make_figures:failed', '%d figure(s) failed: %s', nnz(~Created), strjoin(names(~Created), ", "));
end
end

%% =====================================================================
%% Shared context: everything the figures need, computed once
%% =====================================================================
function C = buildContext(ds)
    C.cfg  = advisor_settings();
    ds     = add_derived(ds);
    ds.PW  = precipitable_water(ds.QV, ds.PL, ds.PS);
    C.ds   = ds;
    C.t    = ds.timeLocal;
    C.tz   = C.t.TimeZone;
    C.degC = [char(176) 'C'];
    C.deg  = char(176);
    [C.iLon, C.iLat, C.lonP, C.latP] = nearest_point(ds, 33.45, -112.07);

    % Reference observations and events (sources in docs/data_log.md, docs/AR-01)
    C.obsPW   = 36;
    C.obsT    = datetime(2026, 7, 8, 5, 0, 0, 'TimeZone', C.tz);
    C.evT     = [datetime(2026, 7, 13, 1, 13, 0, 'TimeZone', C.tz), datetime(2026, 7, 14, 18, 0, 0, 'TimeZone', C.tz)];
    C.evL     = ["First rain", "Severe storms"];
    C.evColor = [0 0.45 0.74; 0.55 0.25 0.65];

    % Comparison periods
    C.early = [datetime(2026, 7, 8,  'TimeZone', C.tz), datetime(2026, 7, 10, 'TimeZone', C.tz) - seconds(1)];
    C.late  = [datetime(2026, 7, 13, 'TimeZone', C.tz), datetime(2026, 7, 15, 'TimeZone', C.tz) - seconds(1)];
    C.lblE  = "Jul 8-9 (before)";
    C.lblL  = "Jul 13-14 (rain and storms)";
    C.colE  = [0.85 0.33 0.10];
    C.colL  = [0 0.45 0.74];

    % Advisor at the flight layer
    nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(C.t);
    k    = find(ds.lev == C.cfg.level);
    lay  = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));
    C.wind = lay("windSpeed");
    C.temp = lay("T_C");
    C.da   = density_altitude(lay("PL"), lay("T"), lay("QV"));
    [C.dec, C.why] = go_no_go(C.wind, C.temp, C.da, C.cfg);
    C.decColors = [0.20 0.63 0.17; 0.99 0.75 0.20; 0.85 0.15 0.15];   % GO, CAUTION, NO-GO
    C.amberText = [0.75 0.50 0.00];                                    % readable amber for labels

    C.shp = shaperead('usastatelo.shp', 'UseGeoCoords', true);
end

function addEvents(axs, C, labelFirst)
    % Vertical lines for first rain and severe storms; labels on the first axes only.
    for a = 1:numel(axs)
        for e = 1:2
            lbl = ""; if labelFirst && a == 1, lbl = C.evL(e); end
            xline(axs(a), C.evT(e), '--', lbl, 'Color', C.evColor(e, :), 'LineWidth', 1.3, ...
                  'LabelOrientation', 'horizontal', 'LabelVerticalAlignment', 'top', ...
                  'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
        end
    end
end

function styleMap(ax, C)
    % Borders, Phoenix star, limits and true aspect ratio for a map axes.
    hold(ax, 'on');
    for s = 1:numel(C.shp), plot(ax, C.shp(s).Lon, C.shp(s).Lat, 'k-', 'LineWidth', 0.7); end
    plot(ax, C.lonP, C.latP, 'kp', 'MarkerFaceColor', 'w', 'MarkerSize', 12);
    xlim(ax, [min(C.ds.lon) max(C.ds.lon)]); ylim(ax, [min(C.ds.lat) max(C.ds.lat)]);
    daspect(ax, [1 cosd(35) 1]);
    xlabel(ax, 'Longitude'); ylabel(ax, 'Latitude');
end

function s = phxTitle(C, what)
    s = sprintf('Phoenix grid point (%.2f%sN, %.3f%sW): %s', C.latP, C.deg, abs(C.lonP), C.deg, what);
end

%% =====================================================================
%% Figures
%% =====================================================================
function drawPhxTimeseries(fig, C)
    fig.Position = [100 50 950 950];
    ds = C.ds; t = C.t; i = C.iLon; j = C.iLat;
    series = {squeeze(ds.PW(i, j, :)), 'mm', 'Precipitable water (whole air column)'; ...
              squeeze(ds.QV_gkg(i, j, 72, :)), 'g/kg', 'Specific humidity, lowest layer (~65 m)'; ...
              squeeze(ds.T_C(i, j, 72, :)), C.degC, 'Temperature, lowest layer'; ...
              squeeze(ds.windSpeed(i, j, 72, :)), 'm/s', 'Wind speed, lowest layer (3-hourly snapshots miss short storm gusts)'};
    tl = tiledlayout(fig, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    ax = gobjects(4, 1);
    for p = 1:4
        ax(p) = nexttile(tl, p);
        plot(ax(p), t, series{p, 1}, '-o', 'MarkerSize', 3, 'LineWidth', 1.3); hold(ax(p), 'on');
        ylabel(ax(p), series{p, 2}); title(ax(p), series{p, 3}); grid(ax(p), 'on');
    end
    plot(ax(1), C.obsT, C.obsPW, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
    yline(ax(1), 25.4, ':', '1 inch (monsoon-moist)', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
    ylim(ax(1), [10 55]);
    legend(ax(1), {'MERRA-2', 'Balloon observation'}, 'Location', 'south', 'Orientation', 'horizontal', 'AutoUpdate', 'off');
    addEvents(ax, C, true);
    linkaxes(ax, 'x'); xlim(ax(1), [t(1) - hours(2), t(end) + hours(2)]);
    title(tl, phxTitle(C, 'MERRA-2, Jul 8-14, 2026 (local time, MST)'));
end

function drawPhxDiurnal(fig, C)
    fig.Position = [150 150 800 500];
    t = C.t; tc = squeeze(C.ds.T_C(C.iLon, C.iLat, 72, :));
    dayOf = dateshift(t, 'start', 'day'); days0 = unique(dayOf); nd = numel(days0);
    ax = axes(fig); hold(ax, 'on');
    cmap = interp1([0 1], [C.colE; C.colL], linspace(0, 1, nd));
    for d = 1:nd
        m = dayOf == days0(d);
        plot(ax, hour(t(m)), tc(m), '-o', 'Color', cmap(d, :), 'LineWidth', 1.3, 'MarkerSize', 4, ...
             'DisplayName', string(days0(d), 'eee MMM dd'));
    end
    D = diurnal_cycle(t, tc);
    plot(ax, D.Hour, D.Mean, 'k-', 'LineWidth', 2.5, 'DisplayName', 'Week mean');
    xticks(ax, D.Hour); xlim(ax, [0 24]);
    xlabel(ax, 'Local hour (MST)'); ylabel(ax, ['Temperature (' C.degC ')']);
    title(ax, 'Daily heating cycle at Phoenix, lowest model layer');
    legend(ax, 'Location', 'northwest'); grid(ax, 'on');
end

function drawPwMaps(fig, C)
    fig.Position = [50 100 1500 540];
    ds  = C.ds;
    pwE = time_mean_map(ds, "PW", 'TimeRange', C.early);
    pwL = time_mean_map(ds, "PW", 'TimeRange', C.late);
    dPW = pwL - pwE;
    plMean = squeeze(mean(ds.PL_hPa, [1 2 4]));
    [~, kS] = min(abs(plMean - 600));
    lev = ds.lev(kS);
    uE = time_mean_map(ds, "U", 'TimeRange', C.early, 'Level', lev);
    vE = time_mean_map(ds, "V", 'TimeRange', C.early, 'Level', lev);
    uL = time_mean_map(ds, "U", 'TimeRange', C.late,  'Level', lev);
    vL = time_mean_map(ds, "V", 'TimeRange', C.late,  'Level', lev);

    [LON, LAT] = meshgrid(ds.lon, ds.lat);
    sk = 2; sel = {1:sk:size(LON, 1), 1:sk:size(LON, 2)};
    sc = 0.06;                                % degrees of latitude per (m/s): one fixed scale for both panels
    cl = cosd(35);                            % so arrow directions are true on the map's aspect ratio
    pwLim = [min([pwE(:); pwL(:)]), max([pwE(:); pwL(:)])];
    dMax  = max(abs(dPW(:)));
    divMap = [linspace(0.55, 1, 32)' linspace(0.35, 1, 32)' linspace(0.15, 1, 32)'; ...
              linspace(1, 0.05, 32)' linspace(1, 0.45, 32)' linspace(1, 0.35, 32)'];

    maps   = {pwE, pwL, dPW};
    titles = {C.lblE, C.lblL, "Change (after minus before)"};
    winds  = {{uE, vE}, {uL, vL}, {}};
    tl = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
    for p = 1:3
        ax = nexttile(tl, p);
        imagesc(ax, ds.lon, ds.lat, maps{p}'); set(ax, 'YDir', 'normal');
        styleMap(ax, C);
        if ~isempty(winds{p})
            u = winds{p}{1}'; v = winds{p}{2}';
            quiver(ax, LON(sel{:}), LAT(sel{:}), sc * u(sel{:}) / cl, sc * v(sel{:}), 0, 'k', 'LineWidth', 0.9);
            % reference arrow: 10 m/s
            quiver(ax, -114.6, 30.4, sc * 10 / cl, 0, 0, 'k', 'LineWidth', 1.4, 'MaxHeadSize', 0.8);
            text(ax, -114.6 + sc * 10 / cl + 0.15, 30.4, '10 m/s', 'FontSize', 8, ...
                 'BackgroundColor', 'w', 'Margin', 1);
        end
        title(ax, titles{p});
        cb = colorbar(ax);
        if p < 3
            colormap(ax, parula); clim(ax, pwLim); cb.Label.String = 'Precipitable water (mm)';
        else
            colormap(ax, divMap); clim(ax, [-dMax dMax]); cb.Label.String = 'mm (green = moister)';
        end
        hold(ax, 'off');
    end
    title(tl, sprintf('Column moisture over the Southwest, MERRA-2 2026 (arrows: wind at ~%.0f hPa, same scale in both panels)', plMean(kS)));
end

function drawPhxProfiles(fig, C)
    fig.Position = [100 80 1300 600];
    pv = ["QV_gkg", "RH_pct", "T_C", "windSpeed"];
    pE = vertical_profile(C.ds, C.iLon, C.iLat, pv, 'TimeRange', C.early);
    pL = vertical_profile(C.ds, C.iLon, C.iLat, pv, 'TimeRange', C.late);
    zMax = 14000;
    labels = ["Specific humidity (g/kg)", "Relative humidity (%)", "Temperature (" + C.degC + ")", "Wind speed (m/s)"];
    tl = tiledlayout(fig, 1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
    for p = 1:4
        ax = nexttile(tl, p); hold(ax, 'on');
        kE = pE.HeightAGL_m <= zMax; kL = pL.HeightAGL_m <= zMax;
        plot(ax, pE.(pv(p))(kE), pE.HeightAGL_m(kE) / 1000, '-', 'Color', C.colE, 'LineWidth', 2, 'DisplayName', C.lblE);
        plot(ax, pL.(pv(p))(kL), pL.HeightAGL_m(kL) / 1000, '-', 'Color', C.colL, 'LineWidth', 2, 'DisplayName', C.lblL);
        xlabel(ax, labels(p)); ylim(ax, [0 zMax / 1000]); grid(ax, 'on');
        if p == 1, ylabel(ax, 'Height above ground (km)'); legend(ax, 'Location', 'northeast'); end
        hold(ax, 'off');
    end
    title(tl, phxTitle(C, 'vertical profiles, mean of each period'));
end

function drawAnomalies(fig, C)
    fig.Position = [100 100 1100 720];
    ds = C.ds; t = C.t;
    nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
    low = @(v) double(reshape(ds.(v)(:, :, 72, :), nLon, nLat, nT));
    fields = {double(ds.PW), "Precipitable water (mm)"; low("QV_gkg"), "Moisture, lowest layer (g/kg)"; ...
              low("T_C"), "Temperature, lowest layer (" + C.degC + ")"; low("windSpeed"), "Wind speed, lowest layer (m/s)"};
    methods = ["zscore", "iqr"];
    dayOf = dateshift(t, 'start', 'day'); days0 = unique(dayOf); nd = numel(days0);
    iRain = find(days0 == dateshift(C.evT(1), 'start', 'day'));

    tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    for f = 1:4
        r = remove_diurnal_cycle(fields{f, 1}, t, 3);
        counts = zeros(nd, 2);
        for m = 1:2
            flag = detect_anomalies(r, methods(m), 'Dim', 3);
            for d = 1:nd, counts(d, m) = nnz(flag(:, :, dayOf == days0(d))); end
        end
        ax = nexttile(tl, f);
        b = bar(ax, 1:nd, counts, 'grouped');
        b(1).FaceColor = C.colL; b(2).FaceColor = C.colE;
        set(ax, 'XTick', 1:nd, 'XTickLabel', string(days0, 'MMM dd'));
        ylim(ax, [0, 1.25 * max(counts, [], 'all') + 1]);
        xline(ax, iRain - 0.5, '--k', 'First rain (1:13 AM Jul 13)', 'LabelOrientation', 'horizontal', ...
              'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
        ylabel(ax, 'Flagged grid-point times'); title(ax, fields{f, 2}); grid(ax, 'on');
    end
    lg = legend(nexttile(tl, 1), {'z-score (|z| > 3)', 'IQR (1.5 x IQR)'}, 'Orientation', 'horizontal');
    lg.Layout.Tile = 'south';
    title(tl, 'Anomalies per local day across the region (each point vs its own week, daily cycle removed)');
end

function drawDensityAltitude(fig, C)
    fig.Position = [100 100 1300 500];
    ds = C.ds; t = C.t; cfg = C.cfg;
    aft   = hour(t) == 14 | hour(t) == 17;
    daAft = mean(C.da(:, :, aft), 3);
    daP   = squeeze(C.da(C.iLon, C.iLat, :));
    tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    ax1 = nexttile(tl, 1);
    imagesc(ax1, ds.lon, ds.lat, daAft'); set(ax1, 'YDir', 'normal');
    styleMap(ax1, C);
    contour(ax1, ds.lon, ds.lat, daAft', [cfg.da.caution cfg.da.caution], 'w-', 'LineWidth', 1.5);
    contour(ax1, ds.lon, ds.lat, daAft', [cfg.da.nogo cfg.da.nogo], 'r-', 'LineWidth', 1.5);
    cb = colorbar(ax1); cb.Label.String = 'Density altitude (m)';
    title(ax1, {'Mean afternoon density altitude (2 PM and 5 PM)', ...
                sprintf('white = CAUTION (%d m), red = NO-GO (%d m)', cfg.da.caution, cfg.da.nogo)});
    hold(ax1, 'off');

    ax2 = nexttile(tl, 2);
    plot(ax2, t, daP, '-o', 'MarkerSize', 3, 'LineWidth', 1.3); hold(ax2, 'on');
    yline(ax2, cfg.da.caution, '--', 'CAUTION', 'Color', C.amberText, 'LineWidth', 1.2);
    yline(ax2, cfg.da.nogo,    '--', 'NO-GO',   'Color', C.decColors(3, :), 'LineWidth', 1.2);
    yline(ax2, ds.elevation(C.iLon, C.iLat), ':', 'Ground elevation', 'LabelHorizontalAlignment', 'left');
    ylabel(ax2, 'Density altitude (m)'); grid(ax2, 'on');
    ylim(ax2, [0, max(cfg.da.nogo, max(daP)) * 1.1]);
    title(ax2, phxTitle(C, 'flight layer'));
    hold(ax2, 'off');
    title(tl, 'Density altitude: how high the air "feels" to a drone (MERRA-2, Jul 8-14, 2026)');
end

function drawDecisionMap(fig, C)
    fig.Position = [80 100 1200 520];
    pctGO   = 100 * mean(C.dec == 0, 3);
    pctNOGO = 100 * mean(C.dec == 2, 3);
    greenMap = [linspace(1, 0.20, 64)' linspace(1, 0.63, 64)' linspace(1, 0.17, 64)'];
    redMap   = [linspace(1, 0.85, 64)' linspace(1, 0.15, 64)' linspace(1, 0.15, 64)'];
    panels = {pctGO, "Share of time GO", greenMap; pctNOGO, "Share of time NO-GO", redMap};
    tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    for p = 1:2
        ax = nexttile(tl, p);
        imagesc(ax, C.ds.lon, C.ds.lat, panels{p, 1}'); set(ax, 'YDir', 'normal');
        styleMap(ax, C);
        colormap(ax, panels{p, 3}); clim(ax, [0 100]);
        cb = colorbar(ax); cb.Label.String = '% of the 56 times';
        title(ax, panels{p, 2}); hold(ax, 'off');
    end
    title(tl, sprintf('Drone go/no-go advisor, Jul 8-14, 2026 (%s)', C.cfg.name));
end

function drawPhxDecisions(fig, C)
    fig.Position = [80 80 1300 640];
    t = C.t; cfg = C.cfg; nT = numel(t);
    dP = squeeze(C.dec(C.iLon, C.iLat, :));
    tP = squeeze(C.temp(C.iLon, C.iLat, :));
    wP = squeeze(C.wind(C.iLon, C.iLat, :));
    tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

    ax1 = nexttile(tl, 1); hold(ax1, 'on');
    for i = 1:nT
        plot(ax1, [t(i) - minutes(90), t(i) + minutes(90)], [1 1], '-', 'LineWidth', 30, ...
             'Color', C.decColors(dP(i) + 1, :), 'HandleVisibility', 'off');
    end
    for j = 1:3
        plot(ax1, NaT('TimeZone', C.tz), NaN, 's', 'MarkerSize', 12, 'MarkerFaceColor', C.decColors(j, :), ...
             'MarkerEdgeColor', 'none', 'DisplayName', cfg.labels(j));
    end
    ylim(ax1, [0.4 1.6]); yticks(ax1, []);
    legend(ax1, 'Location', 'northoutside', 'Orientation', 'horizontal');
    iStorm = find(t == datetime(2026, 7, 14, 17, 0, 0, 'TimeZone', C.tz), 1);
    if ~isempty(iStorm)
        % short label, placed between the two event lines so neither crosses it
        text(ax1, t(iStorm) - minutes(100), 0.55, sprintf('%s at 5 PM, ~1 h before storms', cfg.labels(dP(iStorm) + 1)), ...
             'HorizontalAlignment', 'right', 'FontSize', 9, 'FontWeight', 'bold');
    end
    title(ax1, 'Advisor decision (each block = one 3-hourly snapshot)');

    ax2 = nexttile(tl, 2);
    yyaxis(ax2, 'left');
    plot(ax2, t, tP, '-o', 'MarkerSize', 3, 'LineWidth', 1.3);
    yline(ax2, cfg.temp.caution, '--', sprintf('Temp CAUTION %d%s', cfg.temp.caution, C.degC), ...
          'Color', C.amberText, 'LineWidth', 1.2, 'LabelHorizontalAlignment', 'left');
    yline(ax2, cfg.temp.nogo, '--', sprintf('Temp NO-GO %d%s', cfg.temp.nogo, C.degC), ...
          'Color', C.decColors(3, :), 'LineWidth', 1.2, 'LabelHorizontalAlignment', 'left');
    ylabel(ax2, ['Temperature (' C.degC ')']);
    yyaxis(ax2, 'right');
    plot(ax2, t, wP, ':', 'LineWidth', 1.3);
    ylabel(ax2, 'Wind speed (m/s)'); ylim(ax2, [0, cfg.wind.nogo + 2]);
    grid(ax2, 'on');
    title(ax2, sprintf('Advisor inputs at Phoenix: temperature (left) and wind (right; limits %d / %d m/s)', ...
          cfg.wind.caution, cfg.wind.nogo));

    addEvents([ax1 ax2], C, true);
    linkaxes([ax1 ax2], 'x');
    xlim(ax1, [t(1) - hours(2), t(end) + hours(2)]);
    title(tl, phxTitle(C, 'go/no-go advisor, Jul 8-14, 2026 (MST)'));
end
