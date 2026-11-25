# Points d'accès des hôpitaux : le point OSM de chaque hôpital, ramené sur la rue publique la plus proche
# Sans ça, OTP rattache certains hôpitaux à une voie privée de leur site (Hôtel-Dieu, Daumézon, Sèvre et Loire) et ne trouve aucun itinéraire
# Lancer une fois depuis le projet RStudio, avec l'extrait OSM dans otp/graphs/default (voir README). Écrit donnees/hopitaux_acces.geojson.

library(here)
library(sf)
library(dplyr)

# Hôpitaux OSM : objets étiquetés hôpital et nommés (le fichier contient aussi des entrées et des points sans nom)
# Quatre lieux étiquetés hôpital dans OSM mais qui n'en sont pas sont écartés
pasHopitaux <- c("Centre Nantais de la Parentalité", "Centre du Voyage International", "Hall santé", "I.R.M. de l'Atlantique")
hopitaux <- st_read(here("donnees", "hopitaux_osm.geojson"), quiet = TRUE) |>
  filter(amenity %in% "hospital" | healthcare %in% "hospital", !is.na(name), !name %in% pasHopitaux) |>
  distinct(name, .keep_all = TRUE) |>
  select(hopital = name) |>
  st_transform(2154)

# Rues publiques à moins de 2 km des hôpitaux (voies de service, chemins et voies piétonnes exclus)
typesRues <- c("primary", "primary_link", "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified", "residential", "living_street")
requete <- paste0("SELECT * FROM lines WHERE highway IN ('", paste(typesRues, collapse = "', '"), "')")
zone <- st_as_text(st_transform(st_as_sfc(st_bbox(st_buffer(hopitaux, 2000))), 4326))
rues <- st_read(here("otp", "graphs", "default", "pays-de-la-loire-latest.osm.pbf"), query = requete, wkt_filter = zone, quiet = TRUE) |>
  st_transform(2154)

# Point le plus proche sur la rue publique la plus proche de chaque hôpital
ruesProches <- rues[st_nearest_feature(hopitaux, rues), ]
liens <- st_nearest_points(hopitaux, ruesProches, pairwise = TRUE)
pointsAcces <- st_cast(liens, "POINT")[seq(2, 2 * nrow(hopitaux), by = 2)]
hopitauxAcces <- hopitaux |>
  mutate(ecartM = round(as.numeric(st_distance(hopitaux, pointsAcces, by_element = TRUE)))) |>
  st_set_geometry(pointsAcces) |>
  st_transform(4326)
print(arrange(st_drop_geometry(hopitauxAcces), desc(ecartM)))

st_write(hopitauxAcces, here("donnees", "hopitaux_acces.geojson"), delete_dsn = TRUE, quiet = TRUE)
