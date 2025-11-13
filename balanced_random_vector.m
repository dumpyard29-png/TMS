function balanced_vector = balanced_random_vector(how_many_pulses, phase_list, n)
    
    % Create vector of random numbers
    rand_idx = randi(length(phase_list), [1,how_many_pulses]);
    
    % Get unique values and their counts
    unique_vals = unique(rand_idx);
    num_unique_vals = length(unique_vals);
    
    % Calculate how many times each unique value appears and get the
    % highest count
    counts = histc(rand_idx, unique_vals);
    max_count = max(counts);
    
    % Prepare the final vector with the correct number of repetitions
    balanced_vector = [];
    for i = 1:num_unique_vals
        balanced_vector = [balanced_vector repmat(unique_vals(i), 1, max_count)];
    end
    
    % Shuffle the vector to balance repetitions
    balanced_vector = balanced_vector(randperm(length(balanced_vector)));
    
    % Ensure no value appears consecutively more than 'n' times
    while consecutive_repetitions(balanced_vector, n)
        balanced_vector = balanced_vector(randperm(length(balanced_vector)));  % Shuffle again if condition is violated
    end
end