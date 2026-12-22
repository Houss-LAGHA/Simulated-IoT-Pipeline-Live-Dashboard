#!/usr/bin/env python3
"""
Simulateur de l'ESP32 + DHT22 (même rôle que Wokwi) - utilisé pour tester la chaîne sans Wokwi.

Il publie sur le broker LOCAL (localhost:1883) exactement le même JSON que sketch.ino,
écoute la commande de la pompe et renvoie son état, comme le vrai sketch.

Installation :  pip install paho-mqtt
Exemples :
    python simulateur.py                         # scénario normal, 1 mesure / 5 s
    python simulateur.py --scenario canicule     # température qui monte au-dessus de 30 °C
    python simulateur.py --scenario invalide     # envoie des données invalides
    python simulateur.py --scenario doublons     # renvoie 2 fois certains messages
    python simulateur.py --intervalle 0.5 -n 200 # accéléré, 200 messages
"""
import argparse, json, random, time
import paho.mqtt.client as mqtt

# ======================= À CHANGER : paramètres de la simulation =======================
BINOME = "ihec07"            # votre identifiant de binôme (doit être le même que dans Node-RED)
HOTE, PORT = "localhost", 1883

TEMP_DEPART  = 24.0          # °C au départ
HUM_DEPART   = 45.0          # % au départ
DERIVE_HUM   = -0.6          # baisse d'humidité à chaque mesure (sol qui sèche)
GAIN_POMPE   = +2.0          # hausse d'humidité à chaque mesure quand la pompe est ON
BRUIT_TEMP, BRUIT_HUM = 0.15, 0.2   # petit bruit aléatoire
# ========================================================================================

topic_mes  = f"iotm/{BINOME}/serre/s1/mesures"
topic_cmd  = f"iotm/{BINOME}/serre/s1/pompe/cmd"
topic_etat = f"iotm/{BINOME}/serre/s1/pompe/etat"

ap = argparse.ArgumentParser()
ap.add_argument("--scenario", choices=["normal", "canicule", "invalide", "doublons"], default="normal")
ap.add_argument("--intervalle", type=float, default=5.0, help="secondes entre deux mesures")
ap.add_argument("-n", type=int, default=0, help="nombre de mesures (0 = infini)")
ap.add_argument("--hote", default=HOTE)
args = ap.parse_args()

pompe = False
def on_message(c, u, msg):
    """Réception d'une commande ON/OFF : comme recevoir() dans sketch.ino"""
    global pompe
    texte = msg.payload.decode(errors="replace").strip()
    print(f"  <- Commande reçue sur {msg.topic} : {texte}")
    pompe = (texte == "ON")
    c.publish(topic_etat, "ON" if pompe else "OFF")

cli = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id=f"sim-{BINOME}-{random.randint(0, 65535):x}")
cli.on_message = on_message
cli.connect(args.hote, PORT, 60)
cli.subscribe(topic_cmd)
cli.loop_start()

temp, hum, seq = TEMP_DEPART, HUM_DEPART, 0
try:
    while args.n == 0 or seq < args.n:
        seq += 1
        # --- évolution physique simplifiée ---
        temp += random.gauss(0, BRUIT_TEMP)
        if args.scenario == "canicule":
            temp += 0.4                      # chauffe continue
        hum += (GAIN_POMPE if pompe else DERIVE_HUM) + random.gauss(0, BRUIT_HUM)
        hum = max(0.0, min(100.0, hum))

        payload = {"device": f"{BINOME}-capt01", "greenhouse": "s1", "seq": seq,
                   "temperature": round(temp, 1), "humidite": round(hum, 1)}

        # --- scénarios de défauts ---
        if args.scenario == "invalide" and seq % 3 == 0:
            payload = random.choice([
                {"device": f"{BINOME}-capt01", "seq": seq, "temperature": 999.0, "humidite": 50.0},   # aberrante
                {"device": f"{BINOME}-capt01", "seq": seq, "humidite": 50.0},                         # température manquante
                {"device": f"{BINOME}-capt01", "seq": seq, "temperature": "NaN", "humidite": 50.0},   # mauvais type
            ])
        texte = json.dumps(payload)
        cli.publish(topic_mes, texte)
        if args.scenario == "doublons" and seq % 4 == 0:
            cli.publish(topic_mes, texte)    # même message envoyé 2 fois (même seq)
        cli.publish(topic_etat, "ON" if pompe else "OFF")
        print(f"-> {texte}   pompe={'ON' if pompe else 'OFF'}")
        time.sleep(args.intervalle)
finally:
    time.sleep(0.3); cli.loop_stop(); cli.disconnect()
