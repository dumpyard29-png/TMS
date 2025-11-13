function pause_gui()
    % Global pause variable that needs to be set in the while loop and the GUI function
    global pause_flag end_flag;
    
    persistent fig;
    if isempty(fig) || ~isvalid(fig)
        fig = figure('Name', 'Closed-loop Control', 'NumberTitle', 'off', ...
                     'Position', [100, 100, 400, 200], 'MenuBar', 'none');
        
        % Plotting specifications for the sizing of buttons and font
        fontSize = 14;
        buttonWidth = 100;
        buttonHeight = 60;
        verticalOffset = 25;
        
        % Pause button
        uicontrol('Style', 'pushbutton', 'String', 'Pause', ...
                  'Position', [40, verticalOffset + 50, buttonWidth, buttonHeight], ...
                  'FontSize', fontSize, 'Callback', @pause_callback);
        
        % Continue button
        uicontrol('Style', 'pushbutton', 'String', 'Continue', ...
                  'Position', [160, verticalOffset + 50, buttonWidth, buttonHeight], ...
                  'FontSize', fontSize, 'Callback', @continue_callback);
        
        % End button
        uicontrol('Style', 'pushbutton', 'String', 'End', ...
                  'Position', [280, verticalOffset + 50, buttonWidth, buttonHeight], ...
                  'FontSize', fontSize, 'Callback', @end_callback);
    end
    
    % GUI updating
    drawnow;
    
    % Create separate functions for changing the pause_flag and for
    % terminating the stimulation loop
    function pause_callback(~, ~)
        pause_flag = true;
        disp('Paused');
    end

    function continue_callback(~, ~)
        pause_flag = false;
        disp('Continuing');
    end

    function end_callback(~, ~)
        % Stops the execution of the loop
        end_flag = true;
        % Close the gui
        if isvalid(fig)
            close(fig);
        end
        disp('Stimulation terminated.');
    end
end