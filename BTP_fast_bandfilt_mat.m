function [datFilt, trueFreq] = BTP_fastbandfilt_mat(dat, sampleRate, targetFreq)
% Performs "brickwall" filtering using forward and inverse FFT
% Attention: to keep the dat length at nextpow2 is smart.
% Output:
%   datFilt - filtered data (same dim as input dat)
%   trueFreq - true frequency interval [min max]
% Input: 
%   dat - time series [channels time-points]
%   sampleRate - sampling in Hz
%   targetFreq - bandpass frequency in Hz [min max]
%   targetFreq can be [0 max] or [min 1e9] for low- or highpass filtering

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

freqCoef = linspace(0, sampleRate, size(dat, 2)); 
[~, lowCut] = min(abs(targetFreq(1) - freqCoef));  
[~, highCut] = min(abs(targetFreq(2) - freqCoef));  
trueFreq = [freqCoef(lowCut) freqCoef(highCut)];
freqDomain = fft(dat');  
freqDomain([1:lowCut-1 highCut+1:end], :) = 0;
datFilt = 2 * real(ifft(freqDomain))'; 

end