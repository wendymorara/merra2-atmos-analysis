%% run_phase5_step2.m
% Phase 5, Step 2 - Build the Excel report and CSV files (DR-08).
% Close NASA_MERRA2_Analysis_Report.xlsx in Excel before running.

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

tic;
report = export_report();
fprintf('=== EXCEL REPORT (%.1f s) ===\n', toc);
fprintf('Workbook: %s\n', fullfile('outputs', 'exports', 'NASA_MERRA2_Analysis_Report.xlsx'));
fprintf('CSV copies: %s\n\n', fullfile('outputs', 'exports', 'report'));
disp(report(:, {'Sheet', 'Rows', 'Columns'}));

% Show the key findings as written into the workbook
kf = readtable(fullfile('outputs', 'exports', 'NASA_MERRA2_Analysis_Report.xlsx'), ...
               'Sheet', 'Key_Findings', 'TextType', 'string');
fprintf('=== KEY FINDINGS (read back from the workbook) ===\n');
for i = 1:height(kf)
    fprintf('%d. [%s] %s\n\n', kf.No(i), kf.Topic(i), kf.Finding(i));
end
