# TP IoT : la serre connectée (version améliorée)

Chaîne complète : **ESP32 + DHT22 (Wokwi) → broker public → pont Mosquitto → Mosquitto local → Node-RED → InfluxDB → Grafana**.
Identifiant de binôme utilisé partout dans les fichiers : `ihec07`  **<- À CHANGER** (voir ci-dessous).

## 0. Changer l'identifiant (une seule commande)
```bash
python changer_binome.py ihec07 votre_id      # ex. b07
```
Cela remplace `ihec07` dans mosquitto.conf, sketch.ino, flows.json, dashboard, requêtes et simulateur.
Ensuite recopiez `wokwi/sketch.ino` dans Wokwi.

python simulateur\simulateur.py --intervalle 1
docker exec -it mosquitto mosquitto_sub -v -t "iotm/ihec07/#"
python simulateur\simulateur.py --scenario canicule --intervalle 1
python simulateur\simulateur.py --scenario invalide --intervalle 1
# check connection wokwi / mosquito local :
docker exec -it mosquitto mosquitto_sub -v -t "iotm/ihec07/#"

## 1. Contenu
| Fichier | Rôle | Obligatoire (énoncé) ou amélioration |
|---|---|---|
| `docker-compose.yml` | 4 conteneurs (Mosquitto, Node-RED, InfluxDB, Grafana) | **Obligatoire** (inchangé) |
| `mosquitto/mosquitto.conf` | broker local + pont vers test.mosquitto.org | **Obligatoire**, pont restreint à votre identifiant + topic `pompe/etat` |
| `wokwi/*` | ESP32 + DHT22 + LED pompe | **Obligatoire** + `seq`, `greenhouse`, humidité à 1 décimale, état pompe, reconnexion Wi-Fi |
| `nodered/flows.json` | onglet **1 - TP obligatoire** (étapes 3-4-5 + bonus) et onglet **2 - Améliorations** | les deux |
| `grafana/dashboard-serre.json` | dashboard importable (19 panneaux) | Time series + Gauge **obligatoires**, le reste en amélioration |
| `influx/requetes.flux` | toutes les requêtes Flux commentées | les deux |
| `simulateur/simulateur.py` | remplace l'ESP32 pour tester sans Wokwi | amélioration (outil de test) |
| `tests/` | plan de tests + preuves d'exécution | amélioration |

## 2. Démarrage (étapes 1 à 5 de l'énoncé)
1. `docker compose up -d` puis `docker compose ps` : 4 conteneurs « running ».
2. **Node-RED** (http://localhost:1880) : menu ☰ › *Manage palette › Install* : `node-red-contrib-influxdb`. Puis ☰ › *Import* › coller/choisir `nodered/flows.json` › **Deploy**.
   Si le nœud InfluxDB signale un token manquant : ouvrir le serveur « InfluxDB serre », version 2.0, URL `http://influxdb:8086`, token `tp-iot-token`.
3. **Wokwi** : projet ESP32, coller `sketch.ino`, `diagram.json`, `libraries.txt`. Lancer. Vérifier : `docker exec -it mosquitto mosquitto_sub -v -t 'iotm/ihec07/#'`.
4. **Grafana** (http://localhost:3000) : *Connections › Data sources › InfluxDB* : Flux, URL `http://influxdb:8086`, org `iot`, token `tp-iot-token`, bucket `serre`.
   Puis *Dashboards › New › Import* › `grafana/dashboard-serre.json` › choisir la source InfluxDB.
   Plage de temps : **Last 15 minutes**.
5. **Alerte Grafana (> 30 °C)** : *Alerting › Alert rules › New* : requête = panneau « Température » avec `|> last()`, condition *Reduce (last)* puis *Threshold IS ABOVE 30*, évaluation toutes les 10 s, « pending » 0 s.
   (L'alerte demandée par l'énoncé dans Node-RED = nœud *switch* + debug « ALERTE », onglet 1.)

Sans Wokwi, pour tester : `pip install paho-mqtt` puis `python simulateur/simulateur.py --scenario canicule`.

## 3. Ce qui est obligatoire et ce qui est amélioration
- **Onglet 1 de Node-RED** = exactement l'énoncé. Il écrit les données **brutes** dans `mesures`.
- **Onglet 2** n'écrit jamais dans `mesures` (pas de doublon). Il produit : `mesures_valides` (couche nettoyée), `qualite`, `analyse`, `anomalies`, `alertes`, `pompe_cmd`, `pompe_etat`.
- Idée à défendre : *brut* (`mesures`) vs *propre* (`mesures_valides`). Le dashboard affiche le brut pour la courbe/jauge de l'énoncé et le propre pour les moyennes, min/max, corrélation.

## 4. Pompe
- Mode **AUTO** par défaut : ON si humidité < 30 %, OFF si > 40 %, rien entre les deux (hystérésis). Une commande identique à la précédente n'est jamais renvoyée.
- Boutons de l'onglet 2 : *Pompe ON/OFF (manuel)* passent en mode MANUEL ; *Retour mode AUTO* réactive l'automatique.
- Seuils modifiables en haut de chaque nœud *function* (repères `À CHANGER`).

## 5. Limites connues
- Broker public, sans authentification ni chiffrement : usage pédagogique uniquement (voir rapport, section sécurité).
- L'état « dernière commande » de la pompe est en mémoire Node-RED : perdu si Node-RED redémarre.
- Les boutons ON/OFF de l'onglet 1 (énoncé) ne passent pas par l'historique ni par le mode.
