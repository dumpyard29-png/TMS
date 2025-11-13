function flag = consecutive_repetitions(vector, n)
    % Helper function to check if any value appears consecutively more than 'n' times
    flag = false;
    count = 1;
    
    for i = 2:length(vector)
        if vector(i) == vector(i-1)
            count = count + 1;
            if count > n
                flag = true;  % Found consecutive repetition more than 'n' times
                return;
            end
        else
            count = 1;  % Reset count for new number
        end
    end
end