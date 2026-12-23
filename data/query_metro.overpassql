// Overpass query for the metro where it runs in the open: its tracks on
// the viaducts and bridges, and the stations up there.  {{bbox}} is
// replaced by scripts/download_metro.sh.
[out:xml][timeout:300][maxsize:536870912];
(
  way["railway"="subway"]["tunnel"!~"."]({{bbox}});
  way["railway"="subway"]["tunnel"="no"]({{bbox}});
  way["railway"="platform"]["subway"="yes"]({{bbox}});
  way["public_transport"="platform"]["subway"="yes"]({{bbox}});
);
(._;>;);
out body;
