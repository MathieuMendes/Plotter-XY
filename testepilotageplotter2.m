clc;
clear;

%% === CONFIGURATION ===
arduinoPort = "COM9";  % ⚠️ adapte à ton port
baudrate = 9600;
vnaResource = "USB0::2733::414::106946::0::INSTR";  % VISA address

%% === CONNEXION AU PORT SÉRIE ===
disp("🔌 Connexion au port série...");
s = serialport(arduinoPort, baudrate);
flush(s);
pause(2);  % temps de boot de l’Arduino
cleanupObj = onCleanup(@() delete(s));  % ferme le port proprement

%% === ATTENTE DE LA DEMANDE 'START' ===
disp("⌛ En attente de la demande 'START' de l'Arduino...");
while true
    if s.NumBytesAvailable > 0
        msg = strtrim(readline(s));
        fprintf("📝 Arduino → %s\n", msg);
        if contains(msg, "En attente de START")
            pause(0.5);  % sécurité
            writeline(s, "START");
            disp("✅ START envoyé !");
            break;
        end
    end
    pause(0.1);
end

%% === INITIALISATION DU VNA ===
disp("📡 Connexion au VNA...");
vna = RS_ZNBT8_PNA(vnaResource);
vna.Initialize;
disp("✅ VNA initialisé.");

%% === INITIALISATION VARIABLES ===
serpentin = {};
colonneActuelle = [];
inverser = false;

disp("📈 Acquisition en cours... Ctrl+C pour arrêter.");

%% === LECTURE ET ACQUISITION SYNCHRONISÉE ===
while true
    if s.NumBytesAvailable > 0
        msg = strtrim(readline(s));
        fprintf("📝 Arduino → %s\n", msg);

        % 💥 Arrêt d'urgence
        if contains(lower(msg), "emergency") || contains(lower(msg), "arrête")
            disp("🛑 Arrêt d’urgence reçu.");
            break;
        end

        % ↩️ Changement de direction
        if contains(msg, "CHANGEMENT_DIRECTION")
            if inverser
                colonneActuelle = flipud(colonneActuelle);
            end
            if ~isempty(colonneActuelle)
                serpentin{end+1} = colonneActuelle;
            end
            colonneActuelle = [];
            inverser = ~inverser;
            disp("🔁 Sens inversé.");
        end

        % 🧲 Lecture VNA
        if contains(msg, "STEP_MESURE_Z21")
            try
                data = vna.readData(1, 's');  % Trace 1 → Z21
                colonneActuelle = [colonneActuelle; data'];
                disp("📡 Z21 mesuré.");
            catch ME
                warning("⚠️ Erreur VNA : %s", ME.message);
            end
        end
    end
    pause(0.05);  % éviter surcharge CPU
end

%% === AJOUT DERNIÈRE COLONNE SI OUBLIÉE ===
if ~isempty(colonneActuelle)
    if inverser
        colonneActuelle = flipud(colonneActuelle);
    end
    serpentin{end+1} = colonneActuelle;
end

%% === EXPORT CSV (format complexe "a+bi") ===
if isempty(serpentin)
    warning("⚠️ Aucune donnée à enregistrer.");
else
    maxLen = max(cellfun(@(c) size(c,1), serpentin));
    nbCols = numel(serpentin);
    complex_matrix = strings(maxLen, nbCols);

    for k = 1:nbCols
        data = serpentin{k};
        len = size(data,1);
        for n = 1:len
            complex_matrix(n,k) = sprintf('%.6f%+.6fi', real(data(n)), imag(data(n)));
        end
        complex_matrix(len+1:end, k) = "";
    end

    % En-têtes (facultatif)
    headers = compose("Z21_%d", 1:nbCols);
    filename = ['Z21_serpentin_' datestr(now,'yyyymmdd_HHMMSS') '.csv'];
    fid = fopen(filename, 'w');
    fprintf(fid, '%s,', headers{1:end-1});
    fprintf(fid, '%s\n', headers{end});
    fclose(fid);
    writematrix(complex_matrix, filename, 'WriteMode', 'append');

    disp(['✅ CSV sauvegardé dans : ' filename]);
end

% Nettoyage final
clear vna;
