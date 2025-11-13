function [allVec, allTs, allEvent_marker, allTs_marker, allTs_trigger, ind_TrigInt, ind_targetPhase] = BTP_online(param)
% Closed-loop algorithm using BTP method to detect peak/trough and project
% the next desired phase
% allVec: Raw EEG (channel*sample)
% allTs: Timestamp of each sample
% allTs_marker: Timestamp of event markers
% allTs_trigger: Timestamp of the sample at which triggers were delivered
% ind_TrigInt: Minimum interval between consecutive triggers
% ind_targetPhase: The targetted phase at each trigger time point (for random)

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

%% Parameters
targetPhase = param.targetPhase;
fnative = param.fnative;
fs = param.fs;
proj_dist = param.proj_dist;
elec_interest = param.elec_interest;
targetFreq = param.targetFreq;
trigInt = param.trigInt;
edge = param.edge;
win_length = param.win_length;
pad_length = param.pad_length;
power_cutoff = param.power_cutoff;
technical_delay = param.technical_delay;
delay_tolerance = param.delay_tolerance;
flip = param.flip;
lpt_address = param.lpt_address;
how_many_pulses = param.how_many_pulses;
wait_after = param.wait_after;
phase_list = param.phase_list;
% I moved the variables formerly set below to
% to the standard parameter transfer to avoid bugs
% and have them only set once at the beginning of BTP_master
num_chans = param.num_chans;
lpt_address = param.lpt_address;

pulses_count = 1; % start the pulse count

%% Randomize across trials
% Randomize inter trigger intervals
ind_TrigInt = round(trigInt(1) + (trigInt(2)-trigInt(1)) .* rand(1, how_many_pulses), 1);

% Create three blocks of 
if strcmpi(targetPhase, 'random')
    rand_idx = balanced_random_vector(how_many_pulses, phase_list, 3);
    ind_targetPhase = phase_list(rand_idx);
    ind_proj_dist = proj_dist(rand_idx);
    ind_edge = edge(rand_idx);
    ind_flip = flip(rand_idx);
    ind_win_length = win_length(rand_idx);
    ind_pad_length = pad_length(rand_idx);
else
    ind_targetPhase = repelem({targetPhase}, how_many_pulses);
    ind_proj_dist = repelem(proj_dist, how_many_pulses);
    ind_edge = repelem(edge, how_many_pulses);
    ind_flip = repelem(flip, how_many_pulses);
    ind_win_length = repelem(win_length, how_many_pulses);
    ind_pad_length = repelem(pad_length, how_many_pulses);
end

%% Initialization
downsample = floor(fnative/fs);
allVec = nan(num_chans, round((how_many_pulses*max(trigInt) + wait_after)*fs));
allTs = nan(1, round((how_many_pulses*max(trigInt) + wait_after)*fs));

%% Initialize LPT Port
s = serial(com_port); % MAC serial port
fopen(s); 
fprintf('Serial Port OPEN\n');
% Initialize access to the inpoutx64 low-level I/O driver
% config_io;
% Optional step: verify that the inpoutx64 driver was successfully initialized
% global cogent;
% if( cogent.io.status ~= 0 )
%     error('inp/outp installation failed');
% end
% % write a value to the LPT output port
% outp(lpt_address, 0); % sets all pins to 0

%% Close prieviously opened inlet streams in case it was not closed properly
try
    inlet.close_stream();
    inlet_marker.close_stream();
catch
end

%% Instantiate the LSL library
disp('Loading the library...');
lib = lsl_loadlib();

% Resolve a stream...
disp('Resolving an EEG stream...');
result_eeg = {};
while isempty(result_eeg)
    result_eeg = lsl_resolve_byprop(lib,'name','NeuroneStream');
end

result_marker = {};
while isempty(result_marker)
    result_marker = lsl_resolve_byprop(lib,'name','NeuroneStream_triggers');
end

% Create a new inlet
disp('Opening an inlet...');
inlet = lsl_inlet(result_eeg{1});
inlet_marker = lsl_inlet(result_marker{1});

%% Start the real-time phase detection
disp('Now receiving data...');
sample = 0; % Number of samples recieved
downsample_idx = downsample;
allTs_trigger = [];
allTs_marker = [];
allEvent_marker = [];
trig_timer = tic; % Used for timing between triggers

% For the GUI control
% Set the global pause_flag in the while loop for online execution and in the GUI
global pause_flag end_flag;
% Start out the GUI by not pausing or ending (flag to false)
pause_flag = false;
end_flag = false;

% Run the while loop and close if the number of pulses is reached or 
% the end_flag is switched to true
while pulses_count <= how_many_pulses && ~end_flag

    % Open the pause GUI and update user selections
    pause_gui();
    % Only execute real-time processing if the pause_flag is set to false
    if ~pause_flag

        % Execute the real-time analysis part
        [vec,ts] = inlet.pull_sample(1);
        [marker,ts_marker] = inlet_marker.pull_chunk();
        allTs_marker = [allTs_marker ts_marker];
        allEvent_marker = [allEvent_marker marker];
        %%% Add marker values
        if isempty(vec)
            break; % End cycle if didn't receive data within the certain time
        end
        if downsample_idx == downsample
            sample = sample+1;
            allVec(:,sample) = vec';
            allTs(:,sample) = ts;
            downsample_idx = 1;
            if sample >= ind_win_length(pulses_count) && toc(trig_timer) > ind_TrigInt(pulses_count) % Enough samples & enough time between triggers
                if length(elec_interest) == 1
                    chunk = allVec(elec_interest,sample-ind_win_length(pulses_count)+1:sample)-allVec(num_chans,sample-ind_win_length(pulses_count)+1:sample);
                else
                    ref = mean(allVec(elec_interest(2:end),sample-ind_win_length(pulses_count)+1:sample));
                    chunk = allVec(elec_interest(1),sample-ind_win_length(pulses_count)+1:sample)-ref;
                end
    
                % Signal padding to avoid edging artifacts
                chunk_tmp = BTP_padding_mat(chunk, ind_pad_length(pulses_count), ind_pad_length(pulses_count), 'edge');
                chunk_tmp = BTP_fast_bandfilt_mat(chunk_tmp, fs, targetFreq);
                chunk_filt = chunk_tmp(ind_pad_length(pulses_count)+1:end - ind_pad_length(pulses_count));
    
                if strcmpi(ind_targetPhase{pulses_count}, 'open')
                    power_cutoff = 0; % Remove z-value thresholding, so whole power spectrum will be targeted
                    locs_peak = randi([1, ind_win_length(pulses_count)], 1); % Instead of selecting the proper phase angle, select a random time point in the current window
                elseif strcmpi(ind_targetPhase{pulses_count}, 'power')
                    power_cutoff = 1.5;
                    locs_peak = randi([1, ind_win_length(pulses_count)], 1); % Instead of selecting the proper phase angle, select a random time point in the current window
                else
                    power_cutoff = 1.5;
                    locs_peak = BTP_peaks_mat(ind_flip(pulses_count) * chunk_filt(1:end-ind_edge(pulses_count)));
                end
    
                if length(locs_peak) < 1
                    continue
                end
    
                z_chunk = zscore(chunk_filt);
                if abs(z_chunk(locs_peak)) < power_cutoff
                    continue
                end
                
                nextTarget = locs_peak + ind_proj_dist(pulses_count);
            
                if abs(nextTarget-ind_win_length(pulses_count)-round(technical_delay*fs/1000)) <= delay_tolerance
                    % Send trigger
                    fprintf(s, 'WRITE 1 500 0\n');
                    trig_timer = tic; % Reset timer after each trigger
                    allTs_trigger = [allTs_trigger ts];
                    disp(['Stim # ' num2str(pulses_count)]);
                    pulses_count = pulses_count + 1;
                end
            end
        else
            downsample_idx = downsample_idx + 1;
        end
    end
end

post_stim_time = tic;
while toc(post_stim_time) < wait_after
    [vec, ts] = inlet.pull_sample(1);    
     if downsample_idx == downsample
        sample = sample+1;
        allVec(:,sample) = vec';
        allTs(:,sample) = ts;
        [marker,ts_marker] = inlet_marker.pull_chunk();
        allTs_marker = [allTs_marker ts_marker];
        allEvent_marker = [allEvent_marker marker];
        downsample_idx = 1;
    else
        downsample_idx = downsample_idx + 1;
     end    
end


inlet.close_stream();
inlet_marker.close_stream();
disp('Finished receiving');
% clear cogent
fclose(s);
disp('Closed LPT Port');

end