function mp160_stop(libname)

% This function closes BIOPAC Hardware API in MATLAB
%
%   libname         optionaly provide the library name
%
% Assembled by Ivan Alekseichuk, 2021

if nargin < 1
    libname = 'mpdev';
end

if libisloaded(libname)
    
    fprintf(1,'Disconnecting...\n');
    retval = calllib(libname, 'disconnectMPDev');
    unloadlibrary(libname);

    if strcmp(retval, 'MPSUCCESS')
        fprintf(1,'Library closed\n')
    end

else
    fprintf(1,'The library was not connected!\n');
end

end
