#!/usr/bin/env python3
"""Build ATAK data packages for the home node into OUTDIR:
  HomeNode-Maps.zip   online map sources (USGS satellite and topo; Esri satellite and streets)
  HomeNode-Radar.zip  a KML network link to http://<address>:<port>/radar.kmz, refreshed every 5 min
usage: make-map-packs.py OUTDIR [--maps] [--radar ADDRESS PORT]
Manifest uids are fixed per package, so uploading a new version replaces the old one on phones.
SPDX-License-Identifier: GPL-2.0-or-later"""
import sys, uuid, zipfile

NS = uuid.UUID("5b0e4a52-63a0-4a39-9d43-2d1f1d1e7a11")
SOURCES = [
    ("usgs_imagery", "USGS Satellite", 16, "jpg",
     "https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/{$z}/{$y}/{$x}"),
    ("usgs_topo", "USGS Topo", 16, "jpg",
     "https://basemap.nationalmap.gov/arcgis/rest/services/USGSTopo/MapServer/tile/{$z}/{$y}/{$x}"),
    ("esri_imagery", "Esri Satellite", 19, "jpg",
     "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{$z}/{$y}/{$x}"),
    ("esri_streets", "Esri Streets", 19, "jpg",
     "https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{$z}/{$y}/{$x}"),
]


def manifest(name, entries):
    uid = uuid.uuid5(NS, name)
    rows = "\n".join(f'    <Content ignore="false" zipEntry="{e}"/>' for e in entries)
    return f"""<MissionPackageManifest version="2">
  <Configuration>
    <Parameter name="uid" value="{uid}"/>
    <Parameter name="name" value="{name}"/>
    <Parameter name="onReceiveDelete" value="true"/>
  </Configuration>
  <Contents>
{rows}
  </Contents>
</MissionPackageManifest>
"""


def maps(out):
    entries = []
    with zipfile.ZipFile(f"{out}/HomeNode-Maps.zip", "w", zipfile.ZIP_DEFLATED) as z:
        for key, title, maxz, typ, url in SOURCES:
            xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<customMapSource>
  <name>{title}</name>
  <minZoom>0</minZoom>
  <maxZoom>{maxz}</maxZoom>
  <tileType>{typ}</tileType>
  <tileUpdate>false</tileUpdate>
  <url>{url}</url>
  <backgroundColor>#000000</backgroundColor>
</customMapSource>
"""
            z.writestr(f"maps/{key}.xml", xml); entries.append(f"maps/{key}.xml")
        z.writestr("MANIFEST/manifest.xml", manifest("Home Node Maps", entries))


def radar(out, addr, port):
    kml = f"""<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
<Document>
  <name>Weather radar (NEXRAD)</name>
  <NetworkLink>
    <name>Radar (refreshes every 5 min)</name>
    <refreshVisibility>0</refreshVisibility>
    <Link>
      <href>http://{addr}:{port}/radar.kmz</href>
      <refreshMode>onInterval</refreshMode>
      <refreshInterval>300</refreshInterval>
    </Link>
  </NetworkLink>
</Document>
</kml>
"""
    with zipfile.ZipFile(f"{out}/HomeNode-Radar.zip", "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("radar/radar-link.kml", kml)
        z.writestr("MANIFEST/manifest.xml", manifest("Home Node Weather Radar", ["radar/radar-link.kml"]))


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    out = a.pop(0)
    if "--maps" in a:
        maps(out)
    if "--radar" in a:
        i = a.index("--radar"); radar(out, a[i + 1], a[i + 2])
