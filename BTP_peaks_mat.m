function peak_locs = BTP_peaks_mat(data)
% Faster function to find the last peak in every row
% Returns nan if peak not found
% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

mat = and(data(:,2:end-1) >= data(:,1:end-2), data(:,2:end-1) >= data(:,3:end));
[~, peak_locs] = max(fliplr(mat), [], 2);
peak_locs = size(data, 2) - peak_locs;

end