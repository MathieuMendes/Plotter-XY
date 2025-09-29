% Lire toutes les données brutes du fichier CSV
filename = 'Z21_serpentin_20250825_1résonateur.csv';
data_raw = readcell(filename, 'Delimiter', ',');

% Initialiser la matrice complexe
[nRows, nCols] = size(data_raw);
Z = NaN(nRows, nCols);  % on initialise avec des NaN (plus sûr)

% Convertir chaque cellule en nombre complexe
for i = 1:nRows
    for j = 1:nCols
        cell_val = data_raw{i,j};
        if ischar(cell_val) || isstring(cell_val)
            str = strrep(char(cell_val), 'i', 'j');  % remplacer i par j
            cval = str2num(str);  % tenter de convertir en complexe

            if ~isempty(cval)
                Z(i,j) = cval;
            else
                Z(i,j) = NaN;  % si conversion échoue, on met NaN
            end
        elseif isnumeric(cell_val)
            Z(i,j) = cell_val;  % déjà un nombre
        else
            Z(i,j) = NaN;  % toute autre chose → NaN
        end
    end
end

% Créer la grille de coordonnées
[X, Y] = meshgrid(1:nCols, 1:nRows);

% Partie réelle
figure;
surf(X, Y, real(Z), 'EdgeColor', 'none');
title('Partie réelle');
xlabel('Colonne'); ylabel('Ligne'); zlabel('Re(Z)');
colorbar; view(3);

% Partie imaginaire
figure;
surf(X, Y, imag(Z), 'EdgeColor', 'none');
title('Partie imaginaire');
xlabel('Colonne'); ylabel('Ligne'); zlabel('Im(Z)');
colorbar; view(3);

% Module
figure;
surf(X, Y, abs(Z), 'EdgeColor', 'none');
title('Module |Z|');
xlabel('Colonne'); ylabel('Ligne'); zlabel('|Z|');
colorbar; view(3);
