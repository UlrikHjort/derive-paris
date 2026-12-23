// Overpass query for the Petite Ceinture, the old railway round Paris,
// closed since 1934 (and to goods since the 1990s): its tracks, in their
// cuttings and tunnels and on their bridges, and the paths laid on it.
// {{bbox}} is replaced by scripts/download_ceinture.sh.
[out:xml][timeout:300][maxsize:536870912];
(
  way["railway"~"^(disused|abandoned)$"]({{bbox}});
  way["disused:railway"="rail"]({{bbox}});
  way["name"~"Petite Ceinture"]({{bbox}});
);
(._;>;);
out body;
