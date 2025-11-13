ft_defaults;
folder = '.\DATA';
file = 'data_block_1_11Jan_111324.mat';

data_raw = load([folder '\' file]);
%%
channel = data_raw.elec_interest;
targetFreq = data_raw.targetFreq;
fs = data_raw.fs;
%%
data = data_raw.allVec;
data(:,isnan(data(1,:))) = [];
t = data_raw.allTs;
t(:,isnan(t)) = [];
t = t - t(1);
[~,index] = ismember(data_raw.allTs_trigger,data_raw.allTs);
system_delay = 10; % ms
adjusted_index = index + system_delay*fs/1000;
%%
if length(channel) == 1
    data_laplacian = data(channel(1),:)-mean(data(36,:));
else
    data_laplacian = data(channel(1),:)-mean(data(channel(2:end),:));
end
data_filt = ft_preproc_bandpassfilter(data_laplacian, fs, targetFreq, [], 'fir','twopass');

%     figure;
%     plot(t,data_laplacian,t(adjusted_index),data_laplacian(adjusted_index),'o');

phase = angle(hilbert(data_filt));
phase_tms = phase(adjusted_index);
%% detect
% if isequal(data_raw.ind_targetPhase, repmat(360, 1, length(data_raw.ind_targetPhase)))
%     data_raw.ind_targetPhase = repmat('peak', length(data_raw.ind_targetPhase), 1);
% end

peak_idx = find(data_raw.ind_targetPhase == 360); % find(strcmp(data_raw.ind_targetPhase, 'peak'));
trough_idx = find(strcmp(data_raw.ind_targetPhase, 'trough'));
rise_idx = find(strcmp(data_raw.ind_targetPhase, 'zero+'));
fall_idx = find(strcmp(data_raw.ind_targetPhase, 'zero-'));

phase_tms_peak = phase_tms(peak_idx);
phase_tms_trough = phase_tms(trough_idx);
phase_tms_rise = phase_tms(rise_idx);
phase_tms_fall = phase_tms(fall_idx);
%%
figure;
subplot(2,2,1)
polarhistogram(phase_tms_peak,36);
title('peak');
subplot(2,2,2)
polarhistogram(phase_tms_trough,36);
title('trough');
subplot(2,2,3)
polarhistogram(phase_tms_rise,36);
title('rise');
subplot(2,2,4)
polarhistogram(phase_tms_fall,36);
title('fall');