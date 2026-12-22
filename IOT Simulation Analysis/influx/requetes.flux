// =====================================================================
// Requêtes Flux du projet (Grafana > panneau > Query, ou InfluxDB > Data Explorer > Script Editor)
// Dans Grafana : v.timeRangeStart / v.timeRangeStop = plage de temps choisie en haut à droite.
// L'énoncé écrit v.timeRange.start : si Grafana signale une erreur sur 'timeRange', utilisez la forme ci-dessous.
// Dans InfluxDB Data Explorer, remplacez ces deux variables par  range(start: -15m)
//
// Deux couches de données :  'mesures' = brut (onglet 1, énoncé)  |  'mesures_valides' = nettoyé (onglet 2)
// =====================================================================

// ---- [OBLIGATOIRE] Courbe température (Time series) - donnée brute 'mesures'
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures" and r._field == "temperature")

// ---- [OBLIGATOIRE] Jauge température = dernière valeur - donnée brute 'mesures'
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures" and r._field == "temperature")
  |> last()

// ---- Courbe humidité (données valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "humidite")

// ---- Jauge humidité (données valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "humidite")
  |> last()

// ---- Température moyenne (valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "temperature")
  |> mean()

// ---- Température minimale (valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "temperature")
  |> min()

// ---- Température maximale (valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "temperature")
  |> max()

// ---- Humidité moyenne (valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and r._field == "humidite")
  |> mean()

// ---- Nombre de mesures reçues (brut)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures" and r._field == "temperature")
  |> group()
  |> count()

// ---- Nombre d'alertes (franchissements de 30 °C)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "alertes" and r._field == "temperature" and r.type == "temp_haute")
  |> group()
  |> count()

// ---- Nombre d'anomalies (z-score)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "anomalies" and r._field == "z")
  |> group()
  |> count()

// ---- Messages rejetés (invalides + doublons)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "qualite" and r._field == "valide")
  |> filter(fn: (r) => float(v: r._value) < 0.5)
  |> group()
  |> count()

// ---- État de la pompe (1 = ON, 0 = OFF)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "pompe_etat" and r._field == "etat")
  |> last()

// ---- Fraîcheur : âge de la dernière mesure en secondes (brut)
from(bucket: "serre")
  |> range(start: -1h)
  |> filter(fn: (r) => r._measurement == "mesures" and r._field == "temperature")
  |> group()
  |> last()
  |> map(fn: (r) => ({_time: r._time, _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0}))

// ---- Corrélation de Pearson température/humidité (valides)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mesures_valides" and (r._field == "temperature" or r._field == "humidite"))
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
  |> covariance(columns: ["temperature", "humidite"], pearsonr: true)
  |> keep(columns: ["_value"])

// ---- Moyenne mobile et prévision 10 min
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "analyse" and (r._field == "moyenne_mobile" or r._field == "prevision_10min"))

// ---- Fréquence de réception (intervalle entre messages)
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "qualite" and r._field == "intervalle_s")
  |> filter(fn: (r) => r._value > 0.0)

// ---- Historique des commandes de pompe
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "pompe_cmd" and r._field == "etat")
  |> group()
  |> keep(columns: ["_time", "commande", "source", "mode", "_value"])
  |> sort(columns: ["_time"], desc: true)

// ---- Historique des alertes
from(bucket: "serre")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "alertes" and r._field == "temperature")
  |> group()
  |> keep(columns: ["_time", "type", "_value"])
  |> sort(columns: ["_time"], desc: true)

