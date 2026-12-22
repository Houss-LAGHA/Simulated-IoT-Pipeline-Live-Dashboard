# Plan de tests : 14 tests exigés

**Légende** : ✅ exécuté pour de vrai (preuve dans `tests/evidence/`) · 🟡 exécuté en partie / avec un substitut · ⬜ **à faire par vous** (Docker/Wokwi/Grafana non disponibles dans mon environnement : colonne « obtenu » vide, à remplir avec vos captures).

**Environnement de mes tests** : Mosquitto 2 réel, **Node-RED 5.0.11 réel avec `flows.json`**, `node-red-contrib-influxdb` 0.7.0 réel, simulateur Python à la place de l'ESP32, et un **faux InfluxDB** (petit serveur HTTP qui enregistre ce que Node-RED envoie). Ni InfluxDB réel, ni Grafana, ni Wokwi, ni test.mosquitto.org n'ont été utilisés.

| # | Test | Procédure | Résultat attendu | Résultat obtenu | Statut / preuve |
|---|---|---|---|---|---|
| 1 | ESP32 se connecte au Wi-Fi simulé | Lancer Wokwi, ouvrir le moniteur série | « Connexion Wi-Fi… OK » puis « Connexion MQTT… OK » | *(à remplir)* | ⬜ capture du moniteur série |
| 2 | Publication MQTT | Wokwi : « Publié sur iotm/… » toutes les 5 s | JSON `{device, greenhouse, seq, temperature, humidite}` | Avec le simulateur : 15 messages publiés, JSON conforme | 🟡 `T_scenarios_ABC.txt` (A) ; Wokwi ⬜ |
| 3 | Réception par Mosquitto | `docker exec -it mosquitto mosquitto_sub -v -t 'iotm/ihec07/#'` | un message / 5 s | 15 messages reçus sur 15 envoyés (broker local, simulateur) | 🟡 `T_scenarios_ABC.txt` (A) ; Docker ⬜ |
| 4 | Bridge MQTT | Publier côté « public », lire côté local ; publier une commande côté local, lire côté « public » | mesure + état de **mon** identifiant reçus en local ; mesure d'un autre binôme **non** reçue ; commande renvoyée | Exactement cela, avec le vrai `mosquitto.conf` (seuls port et adresse modifiés) et un faux broker public local | 🟡 `T_scenarios_G_bridge.txt` ; avec test.mosquitto.org ⬜ |
| 5 | Traitement JSON Node-RED | Debug : tableau de 2 objets (fields, tags) | fields `{temperature, humidite}` / tags `{serre, device}` | Point écrit : `mesures,device=ihec07-capt01,serre=s1 humidite=44.5,temperature=24.1` | 🟡 `T_scenarios_ABC.txt` ; capture de l'onglet debug ⬜ |
| 6 | Insertion InfluxDB | Data Explorer : bucket `serre`, measurement `mesures`, champ `temperature` | courbe | Format de ligne correct vers un faux serveur (floats, 2 tags) | 🟡 InfluxDB réel ⬜ |
| 7 | Affichage Grafana | Importer le dashboard, Last 15 minutes | courbe, jauge et KPI affichés | *(à remplir)* | ⬜ capture du dashboard. **Requêtes Flux non validées sur un vrai InfluxDB.** |
| 8 | Dépassement du seuil | Wokwi : température > 30, ou `--scenario canicule` | jauge rouge ; mesures > 30 | 26 mesures > 30 °C envoyées (max 39,0) | 🟡 `T_scenarios_ABC.txt` (B) ; jauge ⬜ |
| 9 | Déclenchement d'alerte | idem | « ALERTE » dans le debug ; 1 événement historisé par franchissement | **un seul** `temp_haute` malgré 26 mesures > 30, puis `retour_normal` à 25 °C | 🟡 `T_scenarios_ABC.txt` (B) ; debug « ALERTE » et règle Grafana ⬜ |
| 10 | Commande manuelle | Boutons ON/OFF (onglet 1 et 2) | commande publiée sur `.../pompe/cmd`, LED Wokwi | ON (onglet 1), ON/OFF (onglet 2) publiés ; 2e ON identique ignoré ; mode MANUEL bloque l'auto | 🟡 `T_scenarios_DF.txt` (D) ; LED Wokwi ⬜ |
| 11 | Commande automatique | Retour AUTO + humidité 20 % | ON envoyé | ON automatique avec `humidite=20` | ✅ `T_scenarios_DF.txt` (D) |
| 12 | Hystérésis | humidités : 35 36 41 38 35 29 29 33 39 40,5 41 | OFF à 41 (état initial), ON à 29, OFF à 40,5 ; rien entre 30 et 40, aucune répétition | exactement : OFF, ON, OFF (3 commandes sur 11 mesures) | ✅ `T12_hysteresis.txt` |
| 13 | Données manquantes / invalides / doublons | `--scenario invalide` et `--scenario doublons` | invalides et doublons rejetés de `mesures_valides`, comptés dans `qualite` | 5 invalides sur 15 (champ manquant, "NaN", 999 °C) ; 3 doublons sur 15 ; `mesures_valides` = 10 et 12 points. **Le 999 est bien dans la couche brute `mesures`** (onglet 1, conforme à l'énoncé, sans validation) | ✅ `T_scenarios_ABC.txt` (C1, C2) |
| 14 | Déconnexion / reconnexion | Couper Mosquitto 4 s pendant le flux | reprise automatique, trou détecté | Node-RED « Disconnected » puis « Connected », 16 → 32 mesures, `perdus=28`, intervalle 7,3 s | 🟡 `T_scenarios_E.txt` (broker) ; couper Wi-Fi/Wokwi ⬜ |
| + | Détection d'anomalie (amélioration) | 20 mesures stables ~24 °C puis un pic à 29 °C | anomalie détectée, sans alerte > 30 | point `anomalies` avec z = 24,8 ; 0 alerte | ✅ `T_scenarios_DF.txt` (F) |

## Défauts trouvés pendant mes tests
- Un test a d'abord donné un faux résultat car une **ancienne instance Node-RED** gardait son état en mémoire. Cela a mis en évidence que l'état de la pompe vit en mémoire (limite documentée).
- Les valeurs aberrantes de l'onglet 1 (énoncé) polluent `mesures` : d'où la couche `mesures_valides`.
