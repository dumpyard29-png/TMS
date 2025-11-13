function [local_error, phase_diff] = BTP_train_error_func(data_training, proj_dist, edge, flip, win_length, param)
% Simulates the performance of the BTP algorithm using the given parameters
% and returns the error which is used for the optimization together with
% the difference between the predicted and desired phase per trial.

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

%% Parameters

num_chans           = 21; % NUMBER OF CHANNELS change this number to match EEG recording montage

targetFreq = param.targetFreq;
fs = param.fs;
elec_interest = param.elec_interest;
slide_window = param.slide_window;
power_cutoff = param.power_cutoff;
delay_tolerance = param.delay_tolerance;
technical_delay = param.technical_delay;
targetPhase = param.targetPhase;
stim_type = param.stim_type;
flip = double(string(flip));
win_length = double(string(win_length));
pad_length = BTP_pad_lookup(win_length);

%% Burst adjustment
if strcmpi(stim_type, 'burst')
    num_pulse = param.num_pulse;
    IPI = param.IPI;
    burst_adj = round((num_pulse-1)*IPI*fs/1000/2);
else
    burst_adj = 0;
end

%% Ground truth
persistent EEG_phase
if isempty(EEG_phase)
    %% Referece data
    if length(elec_interest) == 1
        data_ref = data_training(elec_interest, :)-data_training(num_chans, :);
    else
        ref = mean(data_training(elec_interest(2:end), :));
        data_ref = data_training(elec_interest(1), :)-ref;
    end
    %% Ground truth
%     GT_filt = ft_preproc_bandpassfilter(data_ref, fs, targetFreq, [], 'fir','twopass');
    GT_filt = BTP_GT_bandfilt(data_ref, fs, targetFreq);
    EEG_phase = angle(hilbert(GT_filt));
end

%% Precalculate filtered and z-score trials to speed up
persistent chunk_clean_pre z_chunk_clean_pre
if isempty(chunk_clean_pre)
    chunk_clean_pre = {}; % Initialize empty cell array
    z_chunk_clean_pre = {};
end

cell_ind = find(cellfun(@(c) size(c, 2)==win_length, chunk_clean_pre)); % Find index of cell with the width of win_length
if isempty(cell_ind)
    % Calculate the variables
    if length(elec_interest) == 1
        data_ref = data_training(elec_interest, :)-data_training(num_chans, :);
    else
        ref = mean(data_training(elec_interest(2:end), :));
        data_ref = data_training(elec_interest(1), :)-ref;
    end
    training_length = size(data_training, 2) - 5*fs;

    chunk_mat = buffer(data_ref(1:training_length+win_length),win_length,win_length-slide_window, 'nodelay')';
    chunk_mat(end, :) = [];
    chunk_tmp = BTP_padding_mat(chunk_mat, pad_length, pad_length, 'edge');
    chunk_filt = BTP_fast_bandfilt_mat(chunk_tmp, fs, targetFreq);
    chunk_clean = chunk_filt(:, pad_length+1:end - pad_length);
    z_chunk_clean = zscore(chunk_clean, 0, 2);
    chunk_clean_pre{end+1} = chunk_clean;
    z_chunk_clean_pre{end+1} = z_chunk_clean;
else
    % Recover precalculated variables
    chunk_clean = chunk_clean_pre{cell_ind};
    z_chunk_clean = z_chunk_clean_pre{cell_ind};
end
%% Simulate trials
locs_peak = BTP_peaks_mat(flip * chunk_clean(:, 1:end-edge)); % if signal is flipped, finds trough instead
ind = sub2ind(size(z_chunk_clean), (1:numel(locs_peak)).', locs_peak); % linear index of last peak per row
locs_peak(abs(z_chunk_clean(ind)) < power_cutoff) = nan;
nextTarget = locs_peak + proj_dist;

ind = find(abs(nextTarget-win_length-round(technical_delay*fs/1000)) <= delay_tolerance);
ind(isnan(ind)) = [];
phase_diff = wrapToPi(EEG_phase(nextTarget(ind) + (ind-1)*slide_window + burst_adj) - deg2rad(targetPhase));

% local_error = 1/(pi*sum(~isnan(phase_diff))) * sum(abs(phase_diff),'omitnan');
errorTerm1 = 1/(pi*sum(~isnan(phase_diff))) * sum(abs(phase_diff),'omitnan');  % accuracy
% errorTerm2 = abs(sum(-1*(phase_diff<0) + (phase_diff>0)) / length(phase_diff));   % balanced variance is better
errorTerm2 = abs(sum(sign(phase_diff)) / length(phase_diff)); % balanced variance is better
errorTerm3 = proj_dist / floor(fs/targetFreq(1));   % shorter proj_dist is better (keep consistent with projVar_hi_bound)
local_error = 0.8*errorTerm1 + 0.15*errorTerm2 + 0.05*errorTerm3; % keep range from 0 to 1

end