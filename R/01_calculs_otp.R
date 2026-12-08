# Accessibilité des hôpitaux depuis les gares de Nantes Métropole : itinéraires et isochrones calculés avec OpenTripPlanner 1.5
# Lancer depuis le projet RStudio, après R/00_points_acces.R. Il faut Java 8 ; le jar OTP et le graphe sont créés dans otp/ s'ils manquent (voir README).
# Écrit resultats/resultats.gpkg et resultats/trajets_gares_hopitaux.csv, lus ensuite par rapport.qmd. Durée : 20 à 40 min, plus 15 min au premier lancement pour construire le graphe.

library(here)
library(sf)
library(dplyr)
library(opentripplanner)

# Jeudi 20 mars 2025, dans la période de validité du GTFS Naolib fourni (6 mars au 2 mai 2025)
dateMatin <- as.POSIXct("2025-03-20 08:00:00", tz = "Europe/Paris")
dateApresMidi <- as.POSIXct("2025-03-20 16:30:00", tz = "Europe/Paris")

# 1. Données, passées en WGS84 pour OTP

communes <- st_read(here("donnees", "communes.geojson"), quiet = TRUE) |>
  st_transform(4326) |>
  select(codeInsee = INSEE_COM, commune = NOM)

# Gares de la métropole, une seule par nom (le fichier SNCF répète Nantes, Doulon et La Chapelle-Centre)
gares <- st_read(here("donnees", "gares.geojson"), quiet = TRUE) |>
  distinct(libelle, .keep_all = TRUE) |>
  select(gare = libelle) |>
  st_transform(4326) |>
  st_join(communes) |>
  filter(!is.na(codeInsee))
gareCentrale <- filter(gares, gare == "Nantes")

# Hôpitaux ramenés sur la rue publique la plus proche par R/00_points_acces.R
hopitaux <- st_read(here("donnees", "hopitaux_acces.geojson"), quiet = TRUE) |>
  select(hopital)
message(nrow(gares), " gares et ", nrow(hopitaux), " hôpitaux retenus")

# Hôpitaux le plus proche et le plus éloigné de la gare de Nantes, à vol d'oiseau
distanceGare <- as.numeric(st_distance(hopitaux, gareCentrale))
hopitalProche <- hopitaux[which.min(distanceGare), ]
hopitalLoin <- hopitaux[which.max(distanceGare), ]

# 2. Serveur OpenTripPlanner (jar et graphe créés au premier lancement seulement)

dossierOtp <- here("otp")
jarOtp <- file.path(dossierOtp, "otp-1.5.0-shaded.jar")
if (!file.exists(jarOtp)) otp_dl_jar(path = dossierOtp, cache = FALSE)
if (!file.exists(file.path(dossierOtp, "graphs", "default", "Graph.obj"))) otp_build_graph(otp = jarOtp, dir = dossierOtp, memory = 5000)
otp_setup(otp = jarOtp, dir = dossierOtp, memory = 5000)
otpcon <- otp_connect(timezone = "Europe/Paris")

modes <- list(
  "Marche" = "WALK",
  "Vélo" = "BICYCLE",
  "Voiture" = c("CAR", "WALK"),
  "Transports en commun" = c("TRANSIT", "WALK")
)

# 3. Trajet entre l'hôpital le plus proche et le plus éloigné de la gare, un itinéraire par mode

itinHopitaux <- lapply(names(modes), function(m) mutate(otp_plan(otpcon, fromPlace = st_coordinates(hopitalProche)[1, ], toPlace = st_coordinates(hopitalLoin)[1, ], mode = modes[[m]], date_time = dateApresMidi, numItineraries = 1), modeTransport = m))
itinHopitaux <- bind_rows(itinHopitaux)

# 4. Isochrones depuis la gare de Nantes (paliers plus courts pour la voiture)

paramIso <- list(
  "Marche" = list(marche = 5000, minutes = c(15, 30, 45, 60)),
  "Vélo" = list(marche = 5000, minutes = c(15, 30, 45, 60)),
  "Voiture" = list(marche = 1000, minutes = c(5, 10, 15, 20, 30)),
  "Transports en commun" = list(marche = 1500, minutes = c(15, 30, 45, 60))
)
isochrones <- lapply(names(paramIso), function(m) mutate(otp_isochrone(otpcon, fromPlace = st_coordinates(gareCentrale)[1, ], mode = modes[[m]], maxWalkDistance = paramIso[[m]]$marche, date_time = dateMatin, cutoffSec = paramIso[[m]]$minutes * 60), modeTransport = m, minutes = time / 60))
isochrones <- bind_rows(isochrones)

# 5. Toutes les gares vers tous les hôpitaux, pour chaque mode

# Paires rangées en diagonales (l'hôpital est décalé de d rangs par rapport à la gare) : 342 paires, chacune une fois
paires <- expand.grid(iGare = seq_len(nrow(gares)), decalage = seq_len(nrow(hopitaux)) - 1) |>
  mutate(iHop = (iGare + decalage - 1) %% nrow(hopitaux) + 1)
marcheMax <- c("Marche" = 5000, "Vélo" = 1000, "Voiture" = 500, "Transports en commun" = 800)

# Envoyées toutes ensemble, les requêtes attendent leur tour et expirent au bout de 10 s : on les envoie par paquets de 6
# Un paquet réunit 6 gares et 6 hôpitaux différents, car otp_plan s'arrête si toutes les requêtes d'un paquet échouent
taillePaquet <- 6
paquets <- split(seq_len(nrow(paires)), paste(paires$decalage, ceiling(paires$iGare / taillePaquet)))
calculerPaquet <- function(i, m) suppressMessages(otp_plan(otpcon, fromPlace = st_coordinates(gares)[paires$iGare[i], , drop = FALSE], toPlace = st_coordinates(hopitaux)[paires$iHop[i], , drop = FALSE], fromID = gares$gare[paires$iGare[i]], toID = hopitaux$hopital[paires$iHop[i]], mode = modes[[m]], date_time = dateMatin, maxWalkDistance = marcheMax[[m]], numItineraries = 1, ncores = taillePaquet))
calculerMode <- function(m) {
  message(format(Sys.time(), "%H:%M"), " : trajets des gares vers les hôpitaux, ", m)
  resultats <- lapply(paquets, calculerPaquet, m = m)
  mutate(bind_rows(Filter(is.data.frame, resultats)), modeTransport = m)
}
itinMulti <- lapply(names(modes), calculerMode)
itinMulti <- bind_rows(itinMulti)

# Une ligne par trajet : OTP renvoie une ligne par tronçon, la distance du trajet est la somme des tronçons
trajets <- itinMulti |>
  st_drop_geometry() |>
  group_by(modeTransport, gare = fromPlace, hopital = toPlace) |>
  summarise(nbItineraires = n_distinct(startTime), dureeMin = first(duration) / 60, distanceKm = sum(leg_distance) / 1000, .groups = "drop")
stopifnot(all(trajets$nbItineraires == 1))
# Quelques trajets sans itinéraire sont normaux ; au-delà de 15 %, OTP n'a pas répondu à temps
manquants <- nrow(paires) * length(modes) - nrow(trajets)
message(manquants, " trajets gare-hôpital sans itinéraire trouvé par OTP")
print(count(trajets, modeTransport))
if (manquants > 0.15 * nrow(paires) * length(modes)) stop("Trop de trajets manquants : baisser taillePaquet (section 5) et relancer")

# 6. Enregistrement des résultats

dir.create(here("resultats"), showWarnings = FALSE)
fichierGpkg <- here("resultats", "resultats.gpkg")
# append = FALSE remplace chaque couche si le fichier existe déjà
st_write(itinHopitaux, fichierGpkg, layer = "itineraires_hopitaux", append = FALSE, quiet = TRUE)
st_write(isochrones, fichierGpkg, layer = "isochrones", append = FALSE, quiet = TRUE)
st_write(gares, fichierGpkg, layer = "gares", append = FALSE, quiet = TRUE)
st_write(mutate(hopitaux, role = case_when(hopital == hopitalProche$hopital ~ "Départ", hopital == hopitalLoin$hopital ~ "Arrivée", TRUE ~ NA)), fichierGpkg, layer = "hopitaux", append = FALSE, quiet = TRUE)
write.csv(select(trajets, -nbItineraires), here("resultats", "trajets_gares_hopitaux.csv"), row.names = FALSE, fileEncoding = "UTF-8")

otp_stop(warn = FALSE)
