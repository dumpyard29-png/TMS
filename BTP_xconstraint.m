function constrain = BTP_xconstraint(optData, max_technical_delay)
% Static constraint for the BTP bayesian optimization.

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.1.0

% max_technical_delay = 10; % system specific; measure
constrain = optData.proj_dist > optData.edge + max_technical_delay;

end