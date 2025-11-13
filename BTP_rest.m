function [allVec_rest, allTs_rest] = BTP_rest(fnative, fs, rest_length_in_sec)
% Record resting state data for the training algorithm
num_chans           = 21; % NUMBER OF CHANNELS change this number to match EEG recording montage

%% Initialization
downsample = floor(fnative/fs);
allVec_rest = nan(num_chans, rest_length_in_sec*fs);
allTs_rest = nan(1, rest_length_in_sec*fs);

%% Close prieviously opened inlet streams in case it was not closed properly
try
    inlet.close_stream();
    inlet_marker.close_stream();
catch
end

%% instantiate the library
disp('Loading the library...');
lib = lsl_loadlib();

% resolve a stream...
disp('Resolving an EEG stream...');
result_eeg = {};
while isempty(result_eeg)
    result_eeg = lsl_resolve_byprop(lib,'name','NeuroneStream');
end

% create a new inlet
disp('Opening an inlet...');
inlet = lsl_inlet(result_eeg{1});

%%
disp('Now receiving data...');
sample = 0; % Number of samples recieved
downsample_idx = floor(fnative/fs); % Index used for downsampling

while 1
    [vec,ts] = inlet.pull_sample(1);
    if isempty(vec)
        break; % End cycle if didn't receive data within certain time
    end
    if downsample_idx == downsample
        sample = sample+1;
        allVec_rest(:,sample) = vec';
        allTs_rest(:,sample) = ts;
        if mod(sample/fs, 30) == 0
            disp(['time: ' num2str(sample/fs) ' s']);
        elseif sample == 1
            disp('time: 0 s');
        end
        if sample == rest_length_in_sec*fs
            break
        end
        downsample_idx = 1;
    else
        downsample_idx = downsample_idx + 1;
    end
end

inlet.close_stream();
disp('Finished receiving');

end