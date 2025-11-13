function [proj_dist, edge, flip, win_length, error, phase_diff] = BTP_training_opt(data_training, param)
% This function returns the best value for the following parameters:
%  proj_dist  - expected projection length to target the phase of interest
%  edge       - number of samples for edge removal
%  flip       - projection starting point (1: peak, -1: trough)
%  win_length - window length
%  error      - performance error (1-accuracy)
%  phase_diff - difference between the predicted and desired phase per trial

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

% Parameters
targetFreq = param.targetFreq;
targetPhase = param.targetPhase;
fs = param.fs;
elec_interest = param.elec_interest;
slide_window = param.slide_window;
power_cutoff = param.power_cutoff;
technical_delay = param.technical_delay;
delay_tolerance = param.delay_tolerance;
opt_max_eval = param.opt_max_eval;
stim_type = param.stim_type;
if strcmpi(stim_type, 'burst')
    num_pulse = param.num_pulse;
    IPI = param.IPI;
end

delay = round((technical_delay + delay_tolerance)*fs/1000);

%% Subfunction parameters
param_sub = [];
param_sub.targetFreq = targetFreq;
param_sub.fs = fs;
param_sub.elec_interest = elec_interest;
param_sub.slide_window = slide_window;
param_sub.power_cutoff = power_cutoff;
param_sub.technical_delay = technical_delay;
param_sub.delay_tolerance = delay_tolerance;
param_sub.targetPhase = targetPhase;
param_sub.stim_type = stim_type;
if strcmpi(stim_type, 'burst')
    param_sub.num_pulse = num_pulse;
    param_sub.IPI = IPI;
end

%% Set Bayesian optimizer
clear('BTP_train_error_func');
Fxn = @(input)BTP_train_error_func(data_training, input.proj_dist, input.edge, input.flip, input.win_length, param_sub);

projVar_hi_bound = floor(fs/(targetFreq(1)));
projVar_lo_bound = delay;
projVar = optimizableVariable('proj_dist', [projVar_lo_bound projVar_hi_bound], 'Type', 'integer');

edgeVar_hi_bound = floor(fs/(targetFreq(2))*0.9);
edgeVar_lo_bound = 0;
edgeVar = optimizableVariable('edge', [edgeVar_lo_bound edgeVar_hi_bound], 'Type', 'integer');

flip_options = {'-1' '1'};
flipVar = optimizableVariable('flip', flip_options, 'Type','categorical');

win_options = {'256' '384' '512' '768' '1024' '1536' '2048' '3072'}; % all pre-coded win_ and pad_ lengths
win_options = win_options(str2double(win_options)-(fs/targetFreq(1))*1.5 > 0); % remove too short windows (no less than 1.5 cycles)
win_options = win_options(str2double(win_options) <= (fs/targetFreq(1))*8); % remove too long windows (no more than 8 cycles)
winVar = optimizableVariable('win_length', win_options, 'Type', 'categorical');

% Start optimization (control 'PlotFcn' and 'Verbose' for online output)
res = bayesopt(Fxn, [projVar,edgeVar,flipVar,winVar], 'MaxObjectiveEvaluations',opt_max_eval, 'UseParallel',true,...
     'XConstraintFcn',@(input)BTP_xconstraint(input, delay), 'PlotFcn',[], 'Verbose',1);

%% Select best parameters
proj_dist = bestPoint(res).proj_dist;
edge = bestPoint(res).edge;
flip = double(string(bestPoint(res).flip));
win_length = double(string(bestPoint(res).win_length));
error = res.MinEstimatedObjective;

%% calculate phases for polarhistograms
[~, phase_diff] = BTP_train_error_func(data_training, proj_dist, edge, flip, win_length, param_sub);
end
