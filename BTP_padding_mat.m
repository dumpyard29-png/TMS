function dat_padded = BTP_padding_mat(dat, leftpad, rightpad, method)
% Ivan Alekseichuk and Sina Shirinpour, 2022
% Version: 3.2.0

switch(method)
    case 'mirror'
        dat_padded = [fliplr(dat(:,2:leftpad+1)) dat fliplr(dat(:,end-rightpad:end-1))];
    case 'edge'
        dat_padded = [repmat(dat(:,1),1,leftpad) dat repmat(dat(:,end),1,rightpad)];
    case 'zero'
        len = size(dat,1);
        dat_padded = [zeros(len,leftpad) dat zeros(len,rightpad)];
    otherwise
        error('Unknown method of data padding!');
end