function [status] = mp160_ready(dllpath, apidir, mptype, mpmethod, sample_rate, sn, chan_on, dig_chan)

% This function initiates BIOPAC Hardware API in MATLAB
%
% Usage:
%   retval         return value for diagnostic purposes
%   dllpath        fullpath to mpdev.dll (ie C:\mpdev.dll)
%   apidir         directory where mdpev.h 
%   mptype         enumerated value for MP device, refer to the documentation
%   mpmethod       enumerated value for MP communication method, refer to the
%   sample_rate    sample rate for data aquisiton in Hz
%   sn             serial Number of the mp160 if necessary  
%   chan_on        raw with channel numbers to record from (e.g., [1 8 16])
%   dig_chan       raw with digital/trigger channel numbers to record from (e.g., [1 8 16])
%
% Assembled by Ivan Alekseichuk, 2021

%% Parameters

libname = 'mpdev';
hname = 'mpdev.h';
dllname = 'mpdev.dll';
aCH = int32(zeros(1,16)); % number of active channels of the amplifier (def for MP160 is 16)
dig_aCH = int32(zeros(1,16)); % number of digital channels of the amplifier (def for MP160 is 16)

%% Errors and defaults

if nargin < 8
    dig_chan = 9; % For MEP, Channel D8 (counting from 0) is the trigger channels
    disp('Recording trigger channel D8 by default');
end

if nargin < 7
    chan_on = 1; % For MEP, Channel 1 is data fromERS100C
    disp('Recording EMG channel 1 by default');
end

if nargin < 6
    sn = 'auto';
    disp('Using automatic serial number');
end

if nargin < 5
    sample_rate = 10000;
    disp('Using 10 kHz sampling rate');
end

if nargin < 4
    mpmethod = 11;
    disp('Using MP method 11 (default for MP160)');
end

if nargin < 3
    mptype = 103;
    disp('Using MP device enumerator 103 (default for MP160)');
end

if nargin < 2
    apidir = 'C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\';
    disp('Using default API directory');
end

if nargin < 1
    dllpath ='C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\x64\mpdev.dll';
    disp('Using default DLL path');
end

if isnumeric(dllpath) || isnumeric(apidir)
    error('DLL and Header Directory has to be string')
end

if exist(dllpath) ~= 3 && exist(dllpath) ~= 2
    error('DLL file does not exist');
end

if exist(strcat(apidir,hname)) ~= 2
    error('Header file does not exist');
end

if length(chan_on)+length(dig_chan) ~= 2
    error('This matlab wrapper is hardcoded to acquire exactly two channels - say thanks to the braindead BIOPAC engineerers');
end

%% Check if the library is already loaded
if libisloaded(libname)
    calllib(libname, 'disconnectMPDev');
    unloadlibrary(libname);
end

%% Load library and connect

loadlibrary(dllpath, strcat(apidir,hname));
fprintf(1, '\nMPDEV.DLL Loaded [OK!]\n');


[retval, sn] = calllib(libname, 'connectMPDev', mptype, mpmethod, sn);
if ~strcmp(retval, 'MPSUCCESS')
    warning('Failed to Connect!');
    calllib(libname, 'disconnectMPDev');
else
    fprintf(1, 'Amplifier connected [OK!]\n');
end

%% Configure

sample_flag = 1000/sample_rate;

retval = calllib(libname, 'setSampleRate', sample_flag);
fprintf(1,'Sample rate set to %d Hz\n', sample_rate);

if ~isempty(chan_on)
    aCH(chan_on) = 1; 
    [retval, aCH] = calllib(libname, 'setAcqChannels', aCH);
    if ~strcmp(retval,'MPSUCCESS')
        fprintf(1,'Failed to Set Acq Channels!\n');
    else
        fprintf(1,'Analogue channel %d is ON\n', find(aCH==1));
    end
end

if ~isempty(chan_on)
    dig_aCH(dig_chan) = 1; 
    [retval, dig_aCH] = calllib(libname, 'setDigitalAcqChannels', dig_aCH);
    if ~strcmp(retval,'MPSUCCESS')
        fprintf(1,'Failed to Set Digital Acq Channels!\n');
    else
        fprintf(1,'Digital channel D%d is ON\n', find(dig_aCH==1)-1);
    end
end

status = 'SUCCESS';

end