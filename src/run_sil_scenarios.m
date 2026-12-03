function R = run_sil_scenarios(csvFile)
%RUN_SIL_SCENARIOS  Software-in-the-loop scenario tests for the go/no-go advisor.
%
%   R = run_sil_scenarios()          % uses tests/scenarios/advisor_scenarios.csv
%   R = run_sil_scenarios(csvFile)
%
%   Each scenario row gives scripted inputs (wind, temperature, density
%   altitude), the expected decision and text the reason must contain.
%   The advisor is run on every row and the result compared with the
%   expectation. Adding a scenario means adding a row - no code changes.
%
%   Output table: ID, Requirement, Description, ExpectedDecision,
%   ActualDecision, DecisionOK, ReasonOK, Pass, ActualReason

arguments
    csvFile (1,1) string = ""
end

if csvFile == ""
    root = fileparts(fileparts(mfilename('fullpath')));
    csvFile = fullfile(root, 'tests', 'scenarios', 'advisor_scenarios.csv');
end
assert(isfile(csvFile), 'Scenario file not found: %s', csvFile);

S   = readtable(csvFile, 'TextType', 'string', 'Delimiter', ',');
cfg = advisor_settings();

[d, r] = go_no_go(S.Wind_ms, S.T_C, S.DensityAlt_m, cfg);
ActualDecision = cfg.labels(d + 1)';
DecisionOK = ActualDecision == S.ExpectedDecision;
ReasonOK   = contains(r, S.ExpectedReasonContains);
Pass       = DecisionOK & ReasonOK;

R = table(S.ID, S.Requirement, S.Description, S.ExpectedDecision, ActualDecision, ...
          DecisionOK, ReasonOK, Pass, r, ...
          'VariableNames', {'ID','Requirement','Description','ExpectedDecision', ...
                            'ActualDecision','DecisionOK','ReasonOK','Pass','ActualReason'});
end
