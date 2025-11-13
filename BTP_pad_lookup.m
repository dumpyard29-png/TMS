function pad_length = BTP_pad_lookup(win_length)
% Find the shortest pad length so that [pad win_length pad] length would be
% a pow of 2 for fast filtering.

% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

pad_length = (2.^nextpow2(win_length+0.5) - win_length)/2;

end