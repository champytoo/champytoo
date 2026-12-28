## The words that the databases have for what there are only so many of.

import std/[strutils, tables]
import ../sim/games except Table

const
  formations* = ["VDEF", "532VD", "SWPVD", "442D", "451D", "CNTN", "532N", "352SW", "352N", "AJAX",
    "442N", "CMSN", "DIAN", "433N", "532A", "442A", "433VA", "424VA", "VATT"]
  styles* = {"CONT": 1, "PASS": 1, "DRCT": 2, "LONG": 3}.toTable
  colorWords* = {"BLA": 128, "WHI": 129, "DWHI": 130, "VLRED": 133, "LRED": 134, "RED": 135,
    "DRED": 136, "VDRED": 137, "VLORA": 138, "LORA": 139, "ORA": 140, "DORA": 141, "VDORA": 142,
    "VLYEL": 143, "LYEL": 144, "YEL": 145, "DYEL": 146, "VDYEL": 147, "VLGRN": 148, "LGRN": 149,
    "GRN": 150, "DGRN": 151, "DGRE": 151, "VDGRN": 152, "VLBLU": 153, "LBLU": 154, "BLU": 155,
    "DBLU": 156, "VDBLU": 157, "VLPUR": 158, "LPUR": 159, "PUR": 160, "DPUR": 180, "VDPUR": 162,
    "VLGRY": 163, "LGRY": 164, "GRY": 165, "DGRY": 166, "VDGRY": 167, "VLCYA": 168, "LCYA": 169,
    "CYA": 170, "DCYA": 171, "VDCYA": 172, "VLTRQ": 173, "LTRQ": 174, "TRQ": 175, "DTRQ": 176,
    "VDTRQ": 177, "VLWIN": 178, "LWIN": 179, "WIN": 180, "DWIN": 181, "VDWIN": 182, "LTUR": 174}
  continents*: array[Continent, string] = ["Africa", "Asia", "CONCACAF", "Europe", "Oceania",
    "South America", "Extinct"]
  regions* = ["Asia", "Balkan", "Brazil", "Great Britain", "Caribbean", "Central Africa",
    "Central America", "Eastern Europe", "France", "Germany", "Italy", "Low Countries",
    "Middle East", "North Africa", "North America", "Northern Europe", "Oceania", "Russia",
    "Scandinavia", "South Africa", "South America", "Southern Europe", "Spain"]

func findWord*(words: openArray[string]; text: string): int =
  ## Where a word is in a list, in small or large letters; -1 if it is not there.
  for place, word in words:
    if cmpIgnoreCase(word, text) == 0: return place
  -1
