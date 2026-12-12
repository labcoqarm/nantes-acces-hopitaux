# Des gares aux hôpitaux : l'accessibilité à Nantes Métropole selon le mode de transport

Ce projet mesure le temps qu'il faut pour rejoindre un hôpital depuis les 18 gares de Nantes Métropole, à pied, à vélo, en voiture ou en transports en commun. Les itinéraires et les isochrones sont calculés avec OpenTripPlanner à partir d'OpenStreetMap et des horaires du réseau Naolib, pour un jeudi ordinaire (20 mars 2025). Le projet vient d'un dossier d'analyse spatiale du M1 Géomatique (2025), repris et corrigé en 2026.

Le rapport complet, avec les cartes interactives, est en ligne : <https://labcoqarm.github.io/nantes-acces-hopitaux/>

![Temps de parcours des gares vers les hôpitaux](figures/durees_gares_hopitaux.png)

![Hôpital le plus rapide à atteindre depuis chaque gare](figures/hopital_le_plus_rapide.png)

## Résultats

Depuis les gares, le trajet médian vers un hôpital prend 25 minutes en voiture, 48 à vélo, 59 en transports en commun et 204 à pied. Pour rejoindre l'hôpital le plus rapide à atteindre, 11 gares sur 18 sont à moins de 15 minutes en voiture, 7 à vélo et 3 en transports en commun. Mauves-sur-Loire, à l'est, est la gare la plus éloignée des hôpitaux dans les quatre modes.

## Méthode

Les 18 gares viennent de la liste SNCF (une par nom) et les 19 hôpitaux d'OpenStreetMap, où ne sont gardés que les objets étiquetés hôpital et nommés. Chaque hôpital est ramené sur la rue publique la plus proche, entre 0 et 175 m, parce que sur une voie privée de son site OTP ne trouve aucun itinéraire.

Le calcul se fait avec OpenTripPlanner 1.5, piloté depuis R par le paquet `opentripplanner`, avec une marche à 0,84 m/s et un vélo à 4 m/s (`router-config.json`). Il compare d'abord le trajet entre l'hôpital le plus proche et le plus éloigné de la gare de Nantes, trace ensuite les isochrones autour de cette gare, puis calcule tous les trajets entre gares et hôpitaux pour les quatre modes, au départ à 8 h. Pour chaque trajet, seul le premier itinéraire proposé par OTP compte : sa durée inclut l'attente et les correspondances, et sa distance additionne tous ses tronçons.

## Corrections par rapport à la version de 2025

- La distance d'un trajet ne comptait qu'un seul tronçon : par exemple 1 km pour 94 minutes de transports en commun depuis Mauves-sur-Loire. Elle additionne maintenant tous les tronçons.
- Les statistiques comptaient une ligne par tronçon et jusqu'à trois itinéraires par trajet : un trajet en transports en commun pesait plusieurs fois dans les médianes. Il y a maintenant une ligne par trajet.
- Le fichier des hôpitaux comptait 43 points : 17 sans nom, 2 sans étiquette d'hôpital (dont « Pose de la première pierre de la Faculté de Chirurgie Dentaire »), un doublon, et 4 lieux étiquetés hôpital qui n'en sont pas (centre de vaccination des voyageurs, centre de parentalité, centre d'imagerie, espace de prévention). L'hôpital « le plus proche » de la gare pouvait être l'un de ces points. Il en reste 19.
- Trois hôpitaux (Hôtel-Dieu, Sèvre et Loire, un site de Daumézon) étaient injoignables quel que soit le mode, et deux autres en voiture : OTP les rattachait à une voie privée ou à un parking de leur site. Ils sont maintenant placés sur la rue publique la plus proche.
- L'itinéraire en transports en commun n'apparaissait pas sur la carte, à cause d'un nom de groupe différent.
- Le boxplot coupait les trajets de plus de 300 minutes avant de calculer les médianes.
- Les cercles des gares étaient proportionnels à la population de la commune entière (celle de Nantes pour la gare de Nantes) : ils ont été retirés.
- Le dernier indicateur moyennait les trajets arrivés avant 9 h, ce qui écartait justement les plus longs. Il est remplacé par le temps vers l'hôpital le plus rapide à atteindre depuis chaque gare.
- Le calcul et le rapport sont séparés : le script enregistre les résultats, le rapport les lit sans relancer OTP.

## Refaire l'analyse

1. Installer Java 8 (OpenTripPlanner 1.5 n'accepte pas les versions suivantes) et les paquets R : `install.packages(c("here", "sf", "dplyr", "ggplot2", "leaflet", "plotly", "opentripplanner"))`.
2. Télécharger l'extrait OpenStreetMap des Pays de la Loire (<https://download.geofabrik.de/europe/france/pays-de-la-loire.html>) dans `otp/graphs/default/`. Le GTFS Naolib de mars 2025 y est déjà.
3. Ouvrir `nantes_acces_hopitaux.Rproj`, lancer `R/00_points_acces.R` (points d'accès des hôpitaux, environ 2 min), puis `R/01_calculs_otp.R`. Au premier lancement, le script télécharge OTP et construit le graphe (environ 15 min, 5 Go de mémoire), puis calcule les trajets (20 à 40 min).
4. Rendre le rapport : `quarto::quarto_render("rapport.qmd")`, qui écrit `index.html`.

## Contenu du dépôt

```
R/00_points_acces.R   hôpitaux ramenés sur la rue publique la plus proche
R/01_calculs_otp.R    itinéraires et isochrones avec OpenTripPlanner, enregistrés dans resultats/
rapport.qmd           rapport Quarto (graphiques, cartes leaflet), rendu dans index.html
donnees/              communes, contour de la métropole, gares, hôpitaux OSM, lignes de tramway
otp/                  configuration d'OTP et GTFS Naolib (le jar, l'extrait OSM et le graphe ne sont pas versionnés)
resultats/            trajets et isochrones calculés
figures/              graphiques du README
```

## Sources

- Nantes Métropole (2025) : arrêts et circuits TAN.
- transport.data.gouv.fr (2025) : Naolib, arrêts, horaires et circuits (GTFS).
- SNCF, via data.gouv.fr (2025) : liste des gares.
- IGN (2025) : ADMIN EXPRESS et BD TOPO.
- Geofabrik (2025) : extrait OpenStreetMap Pays de la Loire, © contributeurs OpenStreetMap, licence ODbL.
- OpenTripPlanner 1.5 et le paquet R `opentripplanner` (rOpenSci).

Licences : OpenStreetMap, GTFS Naolib, données de Nantes Métropole et liste des gares SNCF sous ODbL ; ADMIN EXPRESS et BD TOPO de l'IGN sous Licence Ouverte 2.0 ; OpenTripPlanner sous licence LGPL.

Réalisation : Armand Lecoq.
