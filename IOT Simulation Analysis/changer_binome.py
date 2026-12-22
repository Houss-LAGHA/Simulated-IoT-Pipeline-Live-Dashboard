#!/usr/bin/env python3
"""
Remplace l'identifiant de binôme dans TOUS les fichiers du projet.
Usage :  python changer_binome.py <ancien> <nouveau>
Exemple : python changer_binome.py ihec01 b07
(Dans sketch.ino de Wokwi, il faut ensuite recopier le fichier modifié dans Wokwi.)
"""
import sys, pathlib
if len(sys.argv) != 3:
    sys.exit(__doc__)
ancien, nouveau = sys.argv[1], sys.argv[2]
racine = pathlib.Path(__file__).parent
n = 0
for f in racine.rglob("*"):
    if f.is_file() and f.suffix in {".conf", ".ino", ".json", ".py", ".md", ".flux", ".yml", ".txt"} and f.name != "changer_binome.py" and "evidence" not in f.parts:  # les preuves de test ne sont pas touchées
        t = f.read_text(encoding="utf8")
        if ancien in t:
            f.write_text(t.replace(ancien, nouveau), encoding="utf8")
            print("modifié :", f.relative_to(racine)); n += 1
print(f"{n} fichier(s) modifié(s) : {ancien} -> {nouveau}")
