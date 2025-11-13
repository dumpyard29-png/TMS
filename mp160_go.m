function mp160_go(libname, sample_rate, mep_length)

% This function starts MEP recordings using BIOPAC Hardware API in MATLAB
%
%   libname         optionaly provide the library name
%   sample_rate     sample rate for data aquisiton in Hz
%   mep_length      how long in seconds the MEP trial (pre+post)
%
% Assembled by Ivan Alekseichuk, 2021

%% Sanity checks

if nargin < 3
    mep_length = 1.2;
end

if nargin < 2
    sample_rate = 10000;
end

if nargin < 1
    libname = 'mpdev';
end

if ~libisloaded(libname)
    error('The library is not connected - run "mp160_ready.m" first!\n');
end

warning('off','MATLAB:subplot:InvalidPositionSyntax');

%% Start deamon and acquisition

retval = calllib(libname, 'startMPAcqDaemon');
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'FAILED to set acquisition daemon!\n');
    calllib(libname, 'stopAcquisition');
    return
end

retval = calllib(libname, 'startAcquisition');
if ~strcmp(retval,'MPSUCCESS')
    fprintf(1,'FAILED to start acquisition!\n');
    calllib(libname, 'stopAcquisition');
else
    fprintf(1,'Start acquisition [OK!]\n');
end

%% Data flow
% ATTENTION, receiveMPData pulls all channels data into ONE vector, so, for
% two cahnnels the vector is: [chan-1_sample-1 chan-2_sample_1 chan-1_sample-2 chan-2_sample-2 ...]

% Buffer
all_MEPs = nan(100,sample_rate*mep_length);
numRead = 0;
numValuesToRead = 2*sample_rate*0.02; % read buffer every X s  [CRITICAL PARAMETER!]
buffer(1:numValuesToRead) = double(0); %initialize the correct amount of data
all_data = double(zeros(1, 30*sample_rate)); % 30 seconds long buffer
all_trigger = all_data;

% Some counters and clocks
nbuff = length(buffer(1:2:end));
nall_data = length(all_data);
trigger = 0;
ntrig = 0;
nmep = 0;
            
% Create figure for the stream
fig_stream = figure('Units', 'normal', 'Position', [0.05 0.5 0.9 0.40]);
h_stream = axes(fig_stream, 'Position',[0.05 0.2 0.9 0.7], 'FontSize',12);

% Create GUI
H_stream = uicontrol(fig_stream, 'Style', 'PushButton', 'String', 'END', 'FontSize', 16, 'Position',[30 20 100 50], 'Callback', 'delete(gcbf)');
slide_stream = uicontrol(fig_stream, 'Style', 'Slider','Min',1,'Max',10,'Value',5, 'Position', [250 20 250 50]); 
rescale_stream = uicontrol(fig_stream, 'Style', 'Slider','Min',0.1,'Max',20,'Value',1, 'Position', [600 20 250 50]);
uicontrol(fig_stream, 'Style', 'Text', 'String', '1', 'FontSize', 16, 'Position',[230 10 20 50]);
uicontrol(fig_stream, 'Style', 'Text', 'String', '10', 'FontSize', 16, 'Position',[500 10 40 50]);
uicontrol(fig_stream, 'Style', 'Text', 'String', '0.1', 'FontSize', 16, 'Position',[560 10 40 50]);
uicontrol(fig_stream, 'Style', 'Text', 'String', '20', 'FontSize', 16, 'Position',[850 10 40 50]);
uicontrol(fig_stream, 'Style', 'Text', 'String', 'EMG Stream', 'FontSize', 16, 'Units','normal','Position', [0.41 0.92 0.2 0.05]);
uicontrol(fig_stream, 'Style', 'Text', 'String', 'Time, s', 'FontSize', 12, 'Units','normal','Position', [0.41 0.1 0.2 0.05]);
uicontrol(fig_stream, 'Style', 'Text', 'String', 'mV', 'FontSize', 12, 'Units','normal','Position', [0.01 0.5 0.02 0.05]);

% MEP figure
mep_figure = figure('Units', 'normal', 'Position', [0.05 0.05 0.7 0.35]);
H_mep = uicontrol(mep_figure, 'Style', 'PushButton', 'String', 'Close', 'FontSize', 16,  'Position',[30 420 100 50], 'Callback', 'delete(gcbf)');
h_mep1 = subplot('Position', [0.10 0.10 0.4 0.85]);
h_mep2 = subplot('Position', [0.55 0.35 0.4 0.60]);
h_mep4 = subplot('Position', [0.55 0.10 0.40 0.15]);

% Vizualization parameters
Dx = 5*sample_rate; % display X s by default
y1 = -1; y2 = 1;   % default y-axis

    % online processing
    while (ishandle(H_stream))
    tmp = tic;
               
        % read the data
        [retval, buffer, numRead]  = calllib(libname, 'receiveMPData', buffer, numValuesToRead, numRead); 
        
        % TMS pulse check
        if max(buffer(2:2:end)) > 4
            tms_pulse = tic;
            trigger = 1;
            ntrig = ntrig + 1;
        end
        if trigger == 1 && toc(tms_pulse) < 0.2
            colorcode = [0.8500 0.3250 0.0980];
        else 
            colorcode = [0 0.4470 0.7410];
        end
        
        % update the longer buffer
        all_data(1:end-nbuff) = all_data(1+nbuff:end);
        all_data(end-nbuff+1:end) = buffer(1:2:end);
        
        % trigger buffer (?)
        all_trigger(1:end-nbuff) = all_trigger(1+nbuff:end);
        all_trigger(end-nbuff+1:end) = buffer(2:2:end);
        
        % beging ploting        
        stream_plot = plot(h_stream, all_data, 'Color', colorcode);       
        ylim(h_stream, [y1 y2]);
        Dx = round(get(slide_stream,'Value'))*sample_rate;
        xlim(h_stream, [nall_data-Dx nall_data]);
        xticks(h_stream, 0:nall_data/30:nall_data)
        xticklabels(h_stream, ((0:nall_data/30:nall_data)-nall_data) / sample_rate);

        if get(rescale_stream,'Value') ~= 1
            y2 = get(rescale_stream,'Value');
            y1 = -1*y2;
        else
            y1 = min([y1, min(all_data)]);
            y2 = max([y2, max(all_data)]);
        end
         
        drawnow limitrate; 
        % end ploting
        
        % MEP plotting
        if trigger == 1 && toc(tms_pulse) >= mep_length/2
            nmep = nmep+1;
            all_MEPs(nmep,:) = all_data(end-mep_length*sample_rate+1:end);
            all_MEPs_triggers(nmep,:) = all_trigger(end-mep_length*sample_rate+1:end);
            mep_plot(all_MEPs(nmep,:), all_MEPs_triggers(nmep,:), sample_rate, y1, y2, h_mep1, h_mep2, h_mep4, mep_length)          
            trigger = 0;
        end
        
    toc(tmp);
    end

%% Stop acquisition

retval = calllib(libname, 'stopAcquisition');
if ~strcmp(retval,'MPSUCCESS')
   fprintf(1,'Failed to Stop\n');
else  
   fprintf(1,'Stoped acquisition [OK!]\n');
end

if ntrig > 0
    all_MEPs = all_MEPs(all(~isnan(all_MEPs),2),:);
    all_MEPs_triggers = all_MEPs_triggers(all(~isnan(all_MEPs_triggers),2),:);
    tmp = genvarname(char(datetime('now')));
    assignin('base', ['data_all_MEPs_' tmp], all_MEPs);
    assignin('base', ['data_all_MEPs_triggers_' tmp], all_MEPs_triggers);
end

end

function mep_plot(all_data, all_trigger, sample_rate, y1, y2, h_mep1, h_mep2, h_mep4, mep_length)
    
    plot(h_mep1, all_data); 
    title(h_mep1, 'MEP');
    ylabel(h_mep1, 'Voltage, mV');
    xlabel(h_mep1, 'Time, samples');
    ylim(h_mep1, [y1 y2]);
    xlim(h_mep1, [0 length(all_data)]);
    line(h_mep1, [find(all_trigger>4,1) find(all_trigger>4,1)], [y1 y2], 'Color', 'black');
       
    plot(h_mep2, all_data, 'Color', [0.8500 0.3250 0.0980 0.5]);
    title(h_mep2, 'MEP (auto-scale)');
    ylabel(h_mep2, 'Voltage, mV');
    xlabel(h_mep2, 'Time, samples');
    ylim(h_mep2, 'auto');
%    xlim(h_mep2, [sample_rate*(mep_length/4) length(all_data)-sample_rate*(mep_length/4)]);
    xlim(h_mep2, [find(all_trigger>4,1)-sample_rate*0.1 find(all_trigger>4,1)+sample_rate*0.2]);
    
    plot(h_mep4, all_trigger, 'LineWidth', 1, 'Color', 'black');
%    title(h_mep4, 'Trigger');
    ylim(h_mep4, 'auto');
%    xlim(h_mep4, [sample_rate*(mep_length/4) length(all_data)-sample_rate*(mep_length/4)]);
    xlim(h_mep4, [find(all_trigger>4,1)-sample_rate*0.1 find(all_trigger>4,1)+sample_rate*0.2]);
    
end
