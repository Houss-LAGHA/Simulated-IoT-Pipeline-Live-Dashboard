// TP IoT – La serre connectée
// ESP32 + DHT22 simulés sur Wokwi, publication MQTT toutes les 5 s.
// LED bleue (GPIO 2) = pompe d'arrosage, commandée par MQTT (bonus).

#include <WiFi.h>
#include <PubSubClient.h>
#include "DHTesp.h"

// ---- À CHANGER : votre identifiant de binôme (à remplacer partout, cf. changer_binome.py) ----
const char* BINOME = "ihec07";
// ------------------------------------------------------------------------------------------

const char* WIFI_SSID = "Wokwi-GUEST";   // réseau Wi-Fi du simulateur
const char* WIFI_PASS = "";
const char* MQTT_HOST = "test.mosquitto.org";
const int   MQTT_PORT = 1883;

const int PIN_DHT  = 15;
const int PIN_POMPE = 2;

DHTesp dht;
WiFiClient wifiClient;
PubSubClient mqtt(wifiClient);

char topicMesures[64];
char topicCmd[64];
char topicEtat[64];          // AJOUT : état réel de la pompe renvoyé vers Node-RED
unsigned long dernierEnvoi = 0;
unsigned long sequence = 0;  // AJOUT : numéro de message (détection de doublons / pertes)
bool pompeAllumee = false;   // AJOUT : mémorise l'état de la LED

void publierEtat();   // déclarée ici car utilisée dans recevoir()

// Appelée à chaque message reçu sur un topic auquel on est abonné
void recevoir(char* topic, byte* payload, unsigned int len) {
  String msg;
  for (unsigned int i = 0; i < len; i++) msg += (char)payload[i];
  Serial.printf("Commande reçue sur %s : %s\n", topic, msg.c_str());
  digitalWrite(PIN_POMPE, msg == "ON" ? HIGH : LOW);
  pompeAllumee = (msg == "ON");
  publierEtat();   // AJOUT : confirme l'état réel à Node-RED / Grafana
}

void publierEtat() {
  mqtt.publish(topicEtat, pompeAllumee ? "ON" : "OFF");
}

void connecterWifi() {
  Serial.print("Connexion Wi-Fi");
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  while (WiFi.status() != WL_CONNECTED) {
    delay(250);
    Serial.print(".");
  }
  Serial.println(" OK");
}

void connecterMqtt() {
  while (!mqtt.connected()) {
    String clientId = String("esp32-") + BINOME + "-" + String(random(0xffff), HEX);
    Serial.print("Connexion MQTT... ");
    if (mqtt.connect(clientId.c_str())) {
      Serial.println("OK");
      mqtt.subscribe(topicCmd);
    } else {
      Serial.printf("échec (code %d), nouvel essai dans 2 s\n", mqtt.state());
      delay(2000);
    }
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(PIN_POMPE, OUTPUT);
  dht.setup(PIN_DHT, DHTesp::DHT22);

  snprintf(topicMesures, sizeof(topicMesures), "iotm/%s/serre/s1/mesures", BINOME);
  snprintf(topicCmd, sizeof(topicCmd), "iotm/%s/serre/s1/pompe/cmd", BINOME);
  snprintf(topicEtat, sizeof(topicEtat), "iotm/%s/serre/s1/pompe/etat", BINOME);

  connecterWifi();
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(recevoir);
}

void loop() {
  // AJOUT : reconnexion automatique si le Wi-Fi ou le broker tombent (test n°14)
  if (WiFi.status() != WL_CONNECTED) connecterWifi();
  if (!mqtt.connected()) connecterMqtt();
  mqtt.loop();

  if (millis() - dernierEnvoi > 5000) {
    dernierEnvoi = millis();
    TempAndHumidity m = dht.getTempAndHumidity();
    if (isnan(m.temperature) || isnan(m.humidity)) {
      Serial.println("Lecture du capteur impossible");
      return;
    }
    sequence++;
    char payload[160];
    // JSON v2 = JSON d'origine (device, temperature, humidite) + greenhouse + seq
    // humidite avec 1 décimale (au lieu de 0) pour ne pas perdre d'information
    snprintf(payload, sizeof(payload),
             "{\"device\":\"%s-capt01\",\"greenhouse\":\"s1\",\"seq\":%lu,\"temperature\":%.1f,\"humidite\":%.1f}",
             BINOME, sequence, m.temperature, m.humidity);
    mqtt.publish(topicMesures, payload);
    Serial.printf("Publié sur %s : %s\n", topicMesures, payload);
    publierEtat();   // AJOUT : l'état de la pompe est republié à chaque cycle
  }
}
