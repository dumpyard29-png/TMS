function data_filt = BTP_GT_bandfilt(data, Fs, Fbp, order)

% Applies a band-pass Two-pass FIR filter of the data to calculate the ground truth signal.
% data      - Data vector (1 X Ntime)
% Fs        - Sampling frequency in Hz
% Fbp       - Frequency band, specified as [Fhp Flp] in Hz
% order     - Optional filter order, dependent on frequency band and data length

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

% Set the default filter order later
if nargin < 4 || isempty(order)
  order = [];
end

% Compute filter coefficients
if isempty(order)
    order = 3*fix(Fs/min(Fbp));
end

% Cap the order length
if order > floor((size(data,2)-1)/3)
    order = floor(size(data,2)/3) - 1;
end

Fn = Fs/2; % Nyquist frequency
B = fir1(order, [min(Fbp)/Fn max(Fbp)/Fn]);

% Demean the data before filtering
data = data - mean(data);

data_filt = filtfilt(B, 1, data);