function retval = mp160_test(dllpath, apidir, mptype, mpmethod, sample_rate, sn, chan_on, dig_chan)
% MPDEVDEMO BIOPAC Hardware API Demonstration for MATLAB
% This function will illustrate how to use the BIOPAC Hardware API in MATLAB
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

% Assembled by Ivan Alekseichuk, 2021

%% Parameters

libname = 'mpdev';
hname = 'mpdev.h';
dllname = 'mpdev.dll';
aCH = int32(zeros(1,16)); % number of active channels of the amplifier (def for MP160 is 16)
dig_aCH = int32(zeros(1,16)); % number of digital channels of the amplifier (def for MP160 is 16)

% apidir = 'C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\';
% dllpath ='C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\x64\mpdev.dll';

%% Error checking

if nargin < 9
    dig_chan = 9; % For MEP, Channel D8 (counting from 0) is the trigger channels
    warning('No channels set, recording form 1 and 8 by default');
end

if nargin < 7
    chan_on = 1; % For MEP, Channel 1 is data fromERS100C
    warning('No channels set, recording form 1 and 8 by default');
end

if nargin < 6
    sn = 'auto';
    warning('No serual number set, using auto function');
end

if nargin < 5
    sample_rate = 10000;
    warning('No sample rate given, using 10kHz');
end

if nargin < 4
    mpmethod = 11;
    warning('No communication method set, using 11 (def for MP160)');
end

if nargin < 3
    mptype = 103;
    warning('Missing MP device enumerator, using 103 (def for MP160)');
end

if nargin < 2
    apidir = 'C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\';
    warning('Missing API directory, using the default');
end

if nargin < 1
    dllpath ='C:\Program Files (x86)\BIOPAC Systems, Inc\BIOPAC Hardware API 2.2.3 Research\x64\mpdev.dll';
    warning('Missing DLL path, using the default');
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
    error('This matlab wrapper is hardcoded to aquire exactly two channels - say thanks to the braindead BIOPAC engineerers');
end

%check if the library is already loaded
if libisloaded(libname)
    calllib(libname, 'disconnectMPDev');
    unloadlibrary(libname);
end

%% load library

loadlibrary(dllpath,strcat(apidir,hname));
fprintf(1, '\nMPDEV.DLL LOADED!!!\n');
% libfunctions(libname, '-full');

%Connect
fprintf(1, 'Connecting...\n');
[retval, sn] = calllib(libname, 'connectMPDev', mptype, mpmethod, sn);
if ~strcmp(retval, 'MPSUCCESS')
    warning('Failed to Connect!');
    calllib(libname, 'disconnectMPDev');
    return
end
fprintf(1, 'Connected\n');

%% Configure

sample_flag = 1000/sample_rate;

retval = calllib(libname, 'setSampleRate', sample_flag);
if ~strcmp(retval,'MPSUCCESS')
   fprintf(1,'Failed to Set Sample Rate.\n');
   calllib(libname, 'disconnectMPDev');
   return
end
fprintf(1,'Sample rate set to %dHz\n', sample_rate);

fprintf(1,'Setting to acquire the data\n');
aCH(chan_on) = 1; 
[retval, aCH] = calllib(libname, 'setAcqChannels',aCH);
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'Failed to Set Acq Channels!\n');
    calllib(libname, 'disconnectMPDev');
    return
end
fprintf(1,'Channel %d is ON\n', find(aCH==1));

fprintf(1,'Setting digital/trigger channels\n');
dig_aCH(dig_chan) = 1; 
[retval, dig_aCH] = calllib(libname, 'setDigitalAcqChannels',dig_aCH);
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'Failed to Set Digital Acq Channels!\n');
    calllib(libname, 'disconnectMPDev');
    return
end
fprintf(1,'Digital Channel D%d is ON\n', find(dig_aCH==1)-1);

%% Acquire
tic
fprintf(1,'Start Acquisition Daemon\n');
retval = calllib(libname, 'startMPAcqDaemon');
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'Failed to Start Acquisition Daemon.\n');
    calllib(libname, 'disconnectMPDev');
    return
end

fprintf(1,'Start Acquisition\n');
retval = calllib(libname, 'startAcquisition');
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'Failed to Start Acquisition.\n');
    calllib(libname, 'disconnectMPDev');
    return
end

%% Data flow
% ATTENTION, receiveMPData pulls all channels data into ONE vector, so, for
% two cahnnels the vector is: [chan-1_sample-1 chan-2_sample_1 chan-1_sample-2 chan-2_sample-2 ...]

% clear tbuff
numRead = 0;
numValuesToRead = 200000;
tbuff(1:numValuesToRead) = double(0); %initialize the correct amount of data

figure();

[retval, tbuff, numRead]  = calllib(libname, 'receiveMPData', tbuff, numValuesToRead, numRead); 

subplot(2,1,1);
plot(tbuff(1:2:end));
subplot(2,1,2);
plot(tbuff(2:2:end));

%% Stop acquisition

fprintf(1,'Stop Acquisition\n');
retval = calllib(libname, 'stopAcquisition');
if ~strcmp(retval,'MPSUCCESS')
   fprintf(1,'Failed to Stop\n');
   calllib(libname, 'disconnectMPDev');
   return
end

toc









%%

fprintf(1,'Start Acquisition\n');
retval = calllib(libname, 'startAcquisition');
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'Failed to Start Acquisition.\n');
    calllib(libname, 'disconnectMPDev');
    return
end

num_data = 10;
data(1, num_data*2*sample_rate) = double(0);
[retval, data] = calllib(libname, 'getMPBuffer', num_data*sample_rate, data);


fprintf(1,'Stop Acquisition\n');
retval = calllib(libname, 'stopAcquisition');
if ~strcmp(retval,'MPSUCCESS')
   fprintf(1,'Failed to Stop\n');
   calllib(libname, 'disconnectMPDev');
   return
end


figure;
subplot(2,1,1);
plot(data(1:2:end));
subplot(2,1,2);
plot(data(2:2:end));



%% Disconnect

fprintf(1,'Disconnecting...\n')
retval = calllib(libname, 'disconnectMPDev');
unloadlibrary(libname);

