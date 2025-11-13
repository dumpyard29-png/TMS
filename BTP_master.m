function BTP_master(elec_interest, targetPhase, targetFreq, rest_length_in_sec,...
    how_many_pulses, nblock, num_chans, phase_list, fnative, fs, intTrigInterval,...
    stim_type, num_pulse, IPI, lpt_address)
% Master script to run closed-loop TMS with the BTP method.
%
% Usage [example without custom phase_list]:
%   BTP_master([1, 2, 3, 4], 'random', [3 7], 180, 100, 4); (will run 4
%   phase targets randomly across 4 blocks)
% Usage [example with custom phase_list]:
%   BTP_master([1, 2, 3, 4], 'random', [3 7], 180, 100, 2, 21, {‘peak’,
%   ’trough’}); (will only randomly run peak and trough across two blocks,
%   assuming 21 channels which is the argument before phase_list)
%
% Inputs:
%   elec_interest       - ['Electrode_of_interest' 'Surrounding_electrodes'] e.g., [8 11 43 12 40 7 39 6 41] ...
%   targetPhase         - target phase (can be: 'peak', 'trough', 'power', 'open' or angle)
%                           Angle is a number in degrees which correspond
%                           to the desired phase in degree (0: peak). 
%                           Power will deliver pulses at high
%                           amplitude states at random phase angles. Open
%                           will deliver pulses at random timing regardless
%                           of frequency, power, or phase. 'random' will
%                           create a balanced pseudorandom list for each 
%                           block cycling through 'trough', 'peak', and 
%                           'power' (optionally also through 'open').
%   targetFreq          - Band of interest in Hz, e.g. [3 7] [8 13] [14 30]
%   fs                  - processing sampling rate in Hz
%   fnative             - native sampling rate in Hz
%   rest_length_in_sec  - how long (in seconds) to record the resting state for training
%   how_many_pulses     - how many TMS pulses apply during the online stimulation per block
%   phase_list          - Cell array of phase targets to include if random
%                         was chosen for targetPhase
%   num_chans           - An integer number of channels included in the recording
%   nblock              - how many pulses per block
%   intTrigInterval     - Minimum interval between trials in seconds [from to], e.g., [2 3]
%   stim_type           - Stimulation type: 'single' or 'burst'
%   num_pulse           - Number of pulses in the burst (ignored if stim_type is'single', can be [])
%   IPI                 - Inter pulse interval in ms (ignored if stim_type is'single', can be [])
%   lpt_address         - PC specific adress of LPT port for triggering
%
% Expected lower-level functions:
%   LSL libraries for EEG       BTP_train_error_func.m
%   BTP_fast_bandfilt_mat.m     BTP_padding_mat.m
%   BTP_training_opt.m          BTP_online.m
%   BTP_peaks_mat.m             BTP_rest.m
%   BTP_xconstraint.m           BTP_pad_lookup.m
%   balanced_random_vector.m    consecutive_repetitions.m
%   inpoutx64.dll               Mathworks Signal Processing Toolbox  
%   Fieldtrip Toolbox (validated in 2020-21) ft_preproc_bandpassfilter %%%%%%%%%%%%%%%%Replace with own code%%%%%%%
%
% Hardware specifics:
%   Tailored to BrainProducts ActiChamp 64ch + Magstim/Magventure TMS
%
% Sina Shirinpour and Ivan Alekseichuk, 2022
% Modified and extended for application with Non-human primate experiments 
% by Malte Güth, 2025
% Version 3.4.0

% ____Test Port____
% s = serial('com5'); % MAC serial port
% fopen(s);
% fprintf(s, 'WRITE 255 5000 0\n');
% fprintf(s, 'WRITE 255 5000 0\n');
% fclose(s);

%% Define the default parameters
% Global parameters
if nargin < 15
    lpt_address     = 'COM5'; % LPT output port for inpoutx64.dll
end
if nargin < 14
    IPI             = 20; % Interpulse interval for burst
end
if nargin < 13
    num_pulse       = 3;
end
if nargin < 12
    stim_type       = 'single';
end
if nargin < 11
    intTrigInterval = [2 3];
end
if nargin < 10
    fs              = 1000;
end
if nargin < 9
    fnative         = 5000; 
end
if nargin < 8
    phase_list      = {}; 
end
if nargin < 7
    num_chans       = 21; 
end
if nargin < 6
    nblock          = 1; 
end


%% Parameters
technical_delay     = 10; % Technical delay in ms
delay_tolerance     = 2; % Delay tolerance in ms
wait_after          = 5; % Seconds after the last pulse to record

% Set amplitude z-threshold
if strcmpi(targetPhase, 'open')
    power_cutoff = 0; % Remove z-value thresholding, so whole power spectrum will be targeted
else
    power_cutoff = 1.5;
end

% training parameters
slide_window_train = 3;
opt_max_eval = 200; % max number of evaluations for the optimization

% Master script specific parameters
global are_we_happy fire_tms;
fire_tms = 0;
are_we_happy = 0;

%% Reminder Start
remind_fig = figure('Units','normal','Position', [0.30 0.40 0.40 0.30]);
uicontrol(remind_fig, 'Style', 'PushButton', 'String', ['Proceed to Training ...' ' (Selected phase - ' upper(targetPhase) ')'], 'FontSize', 16,...
     'Units','normal', 'Position',[0.1 0.08 0.8 0.2], 'Callback', 'delete(gcbf)');
uicontrol(remind_fig, 'Style', 'Text', 'String', 'Please cofirm the following steps:', 'FontSize', 14, 'Units','normal','Position', [0.2 0.85 0.6 0.1]);
uicontrol(remind_fig, 'Style', 'Text', 'String', '1. Start LSL/ActiChamp Connector and link EEG', 'FontSize', 14, 'Units','normal','Position', [0.2 0.7 0.6 0.1]);
% uicontrol(remind_fig, 'Style', 'PushButton', 'String', 'Start Connector now ...', 'FontSize', 12, 'Units','normal', 'Position',[0.1 0.63 0.8 0.1], 'Callback', {@startLSL, 1});
uicontrol(remind_fig, 'Style', 'Text', 'String', '2. Start AcqKnowledge to monitor/record EMG', 'FontSize', 14, 'Units','normal','Position', [0.2 0.5 0.6 0.1]);
% uicontrol(remind_fig, 'Style', 'PushButton', 'String', 'Start AcqKnowledge now ...', 'FontSize', 12, 'Units','normal', 'Position',[0.1 0.43 0.8 0.1], 'Callback', {@startAcqKnow, 1});
uicontrol(remind_fig, 'Style', 'Text', 'String', '3. Use AcqKnowledge to save EMG at the end', 'FontSize', 14, 'Units','normal','Position', [0.2 0.3 0.6 0.1]);
uiwait(gcf);

%% Sanity checks
close all;

if ~(strcmpi(stim_type, 'burst') || strcmpi(stim_type, 'single'))
    error('Stim_type can only be ''single'' or ''burst''.');
end

if strcmpi(stim_type, 'burst')
    burst_len = (num_pulse-1)*IPI*fs/1000;
    if burst_len > fs/mean(targetFreq)
        warning('Stimulation burst seems to be too long. Lower the number of pulses or IPI.');
    end
end

if exist('lsl_loadlib') == 0
    error('LSL library is not found!');
end

if rem(fnative, fs) ~= 0
    error('Native and Pocessing sampling rate should be proportional, e.g. 10:1');
end

%% Convert 
error_msg = ['Target phase can only be a number or one of these 5 strings:' ...
            ' ''peak'', ''trough'', ''power'', ''open'', or ''random'''];
if ~isnumeric(targetPhase)
    if ischar(targetPhase)
        switch lower(targetPhase)
            case 'trough'
                angle = 180;
            case 'peak'
                angle = 360;
            case 'power'
                angle = 180;
            case 'open'
                angle = 180;
            case 'random'
                % Do nothing
            otherwise
                error(error_msg);
        end
    else
        error(error_msg);
    end
else
    targetPhase =  wrapTo360(targetPhase);
    if targetPhase == 0
        targetPhase = 360;
        angle = targetPhase;
    end
end
    
%% Training
% Plot results into the figure
hist_figure = figure;
    
while are_we_happy == 0  
    % Step 1 of 2 (Get the data)
    disp('Starting the training session...');
    [allVec_rest, allTs_rest] = BTP_rest(fnative, fs, rest_length_in_sec);

    % Step 2 of 2 (Calculate the optimal projection parameters)
    param = [];
    param.targetFreq = targetFreq;
    param.fs = fs;
    param.elec_interest = elec_interest;
    param.slide_window = slide_window_train;
    param.power_cutoff = power_cutoff;
    param.technical_delay = technical_delay;
    param.delay_tolerance = delay_tolerance;
    param.opt_max_eval = opt_max_eval;
    param.stim_type = stim_type;
    if strcmpi(stim_type, 'burst')
        param.num_pulse = num_pulse;
        param.IPI = IPI;
    end
    
    if strcmpi(targetPhase, 'random')
        if isempty(phase_list) % If random and no custom list is supplied, build the standard list of phase targets
            training_phase = cell(4,1); % If no phase targets are passed, set to all four by default
            % Proceed as usual and find the projection parameters for each of the phases
            % IMPORTANT: order is 'trough' 'peak' 
            param.targetPhase = 180;
            [proj_dist(1), best_edge(1), flip(1), win_length(1), training_error(1), training_phase{1}] = BTP_training_opt(allVec_rest(1:num_chans,:), param);
            disp('Trained trough.');
            param.targetPhase = 360;
            [proj_dist(2), best_edge(2), flip(2), win_length(2), training_error(2), training_phase{2}] = BTP_training_opt(allVec_rest(1:num_chans,:), param);
            disp('Trained peak.');
            % Copy parameters for 'power' and 'open' condition (no need for running
            % training again)
            [proj_dist(3), best_edge(3), flip(3), win_length(3), training_error(3), training_phase(3)] = deal(proj_dist(2), best_edge(2), flip(2), win_length(2), training_error(2), training_phase(2));
            [proj_dist(4), best_edge(4), flip(4), win_length(4), training_error(4), training_phase(4)] = deal(proj_dist(2), best_edge(2), flip(2), win_length(2), training_error(2), training_phase(2));
            phase_list = {'trough' 'peak', 'power', 'open'};
            % Optionally, length(phase_list)/2 can be set to 2 below, because in this use case scenario 
            % the length of phase_list will always be 4 with only 2 trained phase targets.
            % Therefore, the superfluous panels will contain copies of the training results for the trained targets, 
            % not to be confused with training results for open and power!
            for ii = 1:length(phase_list)
                subplot(2,length(phase_list)/2,ii);
                polarhistogram(training_phase{ii}, 36);
                title(phase_list(ii));
            end
        else 
            % If random and custom list is supplied, check for the 
            % phase_list and iterate over the entries
            training_phase = cell(length(phase_list),1); % Adjust the cell array size to size of phase_list
            for phase = 1:length(phase_list)
                phase_label = phase_list{phase};
                % Sepcify targeted angle based on current target
                switch phase_label
                    case 'trough'
                        angle = 180;
                    case 'peak'
                        angle = 360;
                    case 'open'
                        angle = 180;
                    case 'power'
                        angle = 180;
                    otherwise
                        error(['Unknown phase target: ', phase_label]);
                end
                param.targetPhase = angle;
                % If open is the current target, set the parameters to
                % default values and run training for all other targets
                switch phase_label
                    case 'open'
                        % Some previous errors came from these default parameters 
                        % not being correctly added or overwriting other parameters
                        % under certain use cases of the new optional phase_list argument.
                        % The adjustments below will hopefully prevent this error.
                        proj_dist(phase) = 81;
                        best_edge(phase) = 3;
                        flip(phase) = 1;
                        win_length(phase) = 2048;
                        training_error(phase) = 0;
                        training_phase{phase} = cell(1,1);
                    otherwise
                        [proj_dist(phase), best_edge(phase), flip(phase), win_length(phase), training_error(phase), training_phase{phase}] = BTP_training_opt(allVec_rest(1:num_chans,:), param);
                end
                disp(['Trained ', phase_label, '.']);
            end
            % If open is passed as part of a phase_list with a random position in the phase_list,
            % this code adjustment will catch open and skip the plotting to avoid errors.
            % Unlike the plotting loop above, this loop needs to be adjusted to the variable length
            % of phase_list, since the number of trained phase targets is not fixed.
            for phase = 1:length(phase_list)
                if strcmpi(phase_list{phase}, 'open')
                    continue
                end
                subplot(length(phase_list),1,phase);
                polarhistogram(training_phase{phase}, 36);
                title(phase_list(phase));
            end
        end
    elseif strcmpi(targetPhase, 'power')
        phase_list = {'power'};
        param.targetPhase = angle;
        [proj_dist, best_edge, flip, win_length, training_error, training_phase] = BTP_training_opt(allVec_rest(1:num_chans,:), param);
        disp('Trained power.');
    elseif strcmpi(targetPhase, 'open')
        % Create set of parameters that won't be used later (just added, so
        % only minimal changes need to be made in later code)
        phase_list = {'open'};
        param.targetPhase = angle;
        proj_dist = 81;
        best_edge = 3;
        flip = 1;
        win_length = 2048;
        training_error = 0;
        training_phase = cell(1,1);
        disp('Open-loop stimulation selected. Training will be skipped.');
    else
        phase_list = {targetPhase};
        param.targetPhase = angle;
        [proj_dist, best_edge, flip, win_length, training_error, training_phase] = BTP_training_opt(allVec_rest(1:num_chans,:), param);
        polarhistogram(training_phase, 36);
    end

    % Plot
%     polarhistogram(hist_axes, training_phase, 36);
    uicontrol(hist_figure, 'Style', 'PushButton', 'String', 'Accept', 'FontSize', 14, ...
        'Units','normal', 'Position',[0.05 0.05 0.2 0.1], 'Callback', {@histbuttonCallback, 1});
    uicontrol(hist_figure, 'Style', 'PushButton', 'String', 'Again', 'FontSize', 14, ...
        'Units','normal', 'Position',[0.75 0.05 0.2 0.1], 'Callback', 'uiresume(gcbf)');
    uiwait(gcf);
end

close all;
disp('The training is done. [OK!]');

%% Stimulation
% Trigger the stimulation function

for j = 1:nblock
    letsgo = figure('Units','normal','Position', [0.42 0.42 0.20 0.15]);
    uicontrol(letsgo, 'Style', 'Text', 'String', 'Did you arm the TMS machine?', 'FontSize', 14, 'Units','normal','Position', [0.1 0.68 0.8 0.15]);
    uicontrol(letsgo, 'Style', 'PushButton', 'String', 'Yes', 'FontSize', 14, ...
        'Units','normal', 'Position',[0.1 0.2 0.8 0.35], 'Callback', 'delete(gcbf)');
    uiwait(gcf);

    letsgo = figure('Units','normal','Position', [0.42 0.42 0.16 0.20]);
    uicontrol(letsgo, 'Style', 'PushButton', 'String', 'Start Stimulation', 'FontSize', 14, ...
         'Units','normal', 'Position',[0.1 0.4 0.8 0.35], 'Callback', {@startStimCallback, 1});
    uicontrol(letsgo, 'Style', 'PushButton', 'String', 'Abort', 'FontSize', 14, ...
         'Units','normal', 'Position',[0.1 0.1 0.8 0.25], 'Callback', 'delete(gcbf)');
    uicontrol(letsgo, 'Style', 'Text', 'String', ['Stim Block ' int2str(j) ' of ' int2str(nblock)], 'FontSize', 14, 'Units','normal','Position', [0.1 0.78 0.8 0.15]);
    uiwait(gcf);

    % Stimulation function
    if fire_tms == 1
        disp('Initiating the stimulation...');

        param = [];
        param.targetPhase = targetPhase;
        param.fnative = fnative;
        param.fs = fs;
        param.proj_dist = proj_dist;
        param.elec_interest = elec_interest;
        param.targetFreq = targetFreq;
        param.trigInt = intTrigInterval;
        param.edge = best_edge;
        param.win_length = win_length;
        pad_length = BTP_pad_lookup(win_length);
        param.pad_length = pad_length;
        param.power_cutoff = power_cutoff;
        param.technical_delay = technical_delay;
        param.delay_tolerance = delay_tolerance;
        param.flip = flip;
        param.lpt_address = lpt_address;
        param.how_many_pulses = how_many_pulses;
        param.wait_after = wait_after;
        param.phase_list = phase_list;
        param.num_chans = num_chans;
        param.lpt_address = lpt_address;

        start_timestamp = char(datetime('now','Format','ddMMM_HHmmss'));
        [allVec, allTs, allEvent_marker, allTs_marker, allTs_trigger, ind_TrigInt, ind_targetPhase] = BTP_online(param);

        % force data output
        if ~exist('.\DATA', 'dir'); mkdir('.\DATA'); end
        save(['DATA\data_block_' int2str(j) '_' start_timestamp], 'allVec', 'allTs','allTs_marker', 'allTs_trigger',...
            'ind_TrigInt', 'ind_targetPhase', 'allEvent_marker');       
        if exist('allTs_rest', 'var')
            save(['DATA\data_block_' int2str(j) '_' start_timestamp], 'allTs_rest', '-append');
        end
        if exist('allVec_rest', 'var')
            save(['DATA\data_block_' int2str(j) '_' start_timestamp], 'allVec_rest', '-append');
        end
        save(['DATA\data_block_' int2str(j) '_' start_timestamp], 'elec_interest', 'proj_dist', 'fnative', 'fs', 'win_length',...
            'targetFreq', 'best_edge', 'technical_delay', 'delay_tolerance', 'lpt_address', 'how_many_pulses', 'intTrigInterval',...
            'pad_length', 'power_cutoff', 'flip', 'training_error', 'training_phase', 'phase_list', 'stim_type', '-append'); 
    else
        warning('The stimulation function was aborted!');       
    end

    if fire_tms == 0
        break;  
    end
    
    fire_tms = 0;
    
end

disp('The stimulation is done. [OK!]');

%% Reminder End
remind_fig2 = figure('Units','normal','Position', [0.30 0.50 0.40 0.20]);
uicontrol(remind_fig2, 'Style', 'PushButton', 'String', 'Finish', 'FontSize', 14,...
     'Units','normal', 'Position',[0.1 0.1 0.8 0.25], 'Callback', 'delete(gcbf)');
uicontrol(remind_fig2, 'Style', 'Text', 'String', 'The stimulation is done!', 'FontSize', 14, 'Units','normal','Position', [0.2 0.8 0.6 0.1]);
uicontrol(remind_fig2, 'Style', 'Text', 'String', 'Please remember to unlink the LSL/ActiChamp Connector.', 'FontSize', 14, 'Units','normal','Position', [0.2 0.65 0.6 0.1]);
uiwait(gcf);

end

function histbuttonCallback(~, ~, new_val)
% Sub-function to service the histogram plotting during the training
    global are_we_happy
    are_we_happy = new_val;
    close all;
end

function startStimCallback(~, ~, new_val)
% Sub-function to service/trigger the TMS stimulation function
    global fire_tms
    fire_tms = new_val;
    close all;
end
