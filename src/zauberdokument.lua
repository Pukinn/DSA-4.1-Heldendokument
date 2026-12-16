require("stdext")
local data = require("data")
local common = require("common")

local zauberdokument = {}

function zauberdokument.asp_regeneration()
  tex.sprint([[\rule{0pt}{1em}]])
  if data:cur("KL") ~= "" and data:cur("IN") ~= "" then
    local val = common.schaden.parse("1W6")
    local ar = data.Vorteile.Magisch.AstraleRegeneration
    if ar ~= nil then
      val.num = val.num + ar
    end
    if data.Nachteile.Magisch.AstralerBlock then
      val.num = val.num - 1
    end
    local mr = data.SF.Magisch.MeisterlicheRegeneration
    if mr ~= nil then
      val.num = val.num + 3 + math.round(data:cur(mr) / 3)
      tex.sprint(-2, val.num)
    else
      local reg = data.SF.Magisch:getlist("Regeneration")
      for i=1,2 do
        if reg[i] then
          val.num = val.num + 1
        end
      end
      common.schaden.render(val)
    end
  end
end

-- Ritualtabelle: Spaltenbreiten und optionale Spalten "Wirkungsdauer" (WD), "Reichweite" und "Technik".
local RIT_DAUER = 2.0      -- cm, Breite der Dauer-Spalte ohne Wirkungsdauer (= Breite der Kosten-Spalte)
local RIT_NAME_WIRKUNG = 11.9  -- cm, Gesamtbreite von Name + Wirkung ohne optionale Spalten (Hochformat)
local RIT_BREITE_HOCH = 18.4   -- cm, Breite des Tabelleninhalts im Hochformat; Mehrbreite geht an die Wirkung
local RIT_NAME_MAX = 4.0   -- cm, Maximalbreite der Namensspalte
local RIT_TECHNIK_MAX = RIT_DAUER * 2.5  -- cm, Maximalbreite der Technik-Spalte (2,5 x Kosten)
local RIT_SPALTE_PAD = 0.1552  -- cm, Platzbedarf einer zusätzlichen Spalte (2 x tabcolsep + Trennlinie)
local RIT_UEBERSTAND = 0.1888  -- cm (5,37pt), um den die Tabelle mit den Grundbreiten über die Box hinausragt

-- Die optionalen Felder stehen hinten (Index 9 bis 11), damit bestehende positionale Einträge gültig bleiben.
local RIT_WIRKUNGSDAUER = 9
local RIT_REICHWEITE = 10
local RIT_TECHNIK = 11
local RIT_MERKMALE = 12  -- nur benannt angebbar; Spalte ganz hinten
local RIT_MERKMALE_MAX = 3.0  -- cm, Maximalbreite der Merkmale-Spalte

local ritual_mit_wirkungsdauer = false
local ritual_mit_reichweite = false
local ritual_mit_technik = false
local ritual_mit_merkmale = false

local function irgendwo_belegt(rituale, anzahl, index)
  for i = 1, anzahl do
    if common.zeilen_belegt(rituale[i][index]) then
      return true
    end
  end
  return false
end

-- Misst die natürliche Breite der Spalte mit Kopfzelle `kopf` und Werten aus Feld `index`
-- der angezeigten Rituale und legt sie in der TeX-Länge `laenge` ab (höchstens max_cm,
-- plus kleine Reserve, damit der längste Eintrag sicher nicht umbricht).
local function spaltenbreite_messen(laenge, kopf, rituale, anzahl, index, max_cm, zeilen_von)
  zeilen_von = zeilen_von or function(r) return common.zeilen(r[index]) end
  tex.sprint([[\settowidth{]] .. laenge .. [[}{\scriptsize\textbf{]] .. kopf .. [[}}]])
  for i = 1, anzahl do
    for _, zeile in ipairs(zeilen_von(rituale[i])) do
      if zeile ~= "" then
        common.text_breite_max(laenge, zeile)
      end
    end
  end
  tex.sprint(string.format(
    [[\addtolength{%s}{0.5pt}\ifdim%s>%.5fcm %s=%.5fcm\fi]], laenge, laenge, max_cm, laenge, max_cm))
end

-- Die Probenspalte ersetzt die frühere Gruppe aus drei Zellen à 0,55 cm mit zwei Punkten dazwischen.
-- Sie wächst bis zur Breite von "XX•XX•XX +Mod." mit dem breitesten Eintrag und ist nie schmaler als vorher.
-- Legt die Breite in \ritualprobew ab.
local RIT_PROBE_BASIS = 1.65  -- cm, drei Zellen (ohne die Breite der beiden Punkte)
local function probenbreite_messen(rituale, anzahl)
  tex.sprint([[\settowidth{\zlbul}{\textbullet}]])
  tex.sprint([[\settowidth{\zlprobemin}{XX\textbullet{}XX\textbullet{}XX}]])
  tex.sprint([[\settowidth{\zlprobemax}{XX\textbullet{}XX\textbullet{}XX +Mod.}\ritualprobew=0pt ]])
  for i = 1, anzahl do
    common.breite_max([[\ritualprobew]], function() common.probe_zelle(rituale[i]) end)
  end
  tex.sprint([[\addtolength{\ritualprobew}{0.5pt}]])
  tex.sprint([[\ifdim\ritualprobew>\zlprobemax \ritualprobew=\zlprobemax\fi]])
  tex.sprint([[\ifdim\ritualprobew<\zlprobemin \ritualprobew=\zlprobemin\fi]])
  tex.sprint(string.format([[\ifdim\ritualprobew<\dimexpr %.5fcm+2\zlbul\relax \ritualprobew=\dimexpr %.5fcm+2\zlbul\relax\fi]],
    RIT_PROBE_BASIS, RIT_PROBE_BASIS))
end

-- Setzt die Spaltendefinition \ritualcols, die Kopfzellen-Makros und die Längen \ritualnamew
-- (Name), \ritualtechw (Technik) und \ritualwirkw (Wirkung / Anmerkung).
--  * Name: so breit wie der längste angezeigte Name (höchstens RIT_NAME_MAX).
--  * Wirkungsdauer (WD): erscheint, wenn mindestens ein angezeigtes Ritual eine hat; Dauer und WD sind dann
--    je 2/3 der normalen Breite.
--  * Reichweite: erscheint, wenn mindestens ein angezeigtes Ritual eine hat; so breit wie WD, vor der Wirkung.
--  * Technik: erscheint, wenn mindestens ein angezeigtes Ritual eine hat; ganz hinten, so breit wie der
--    längste Eintrag (höchstens RIT_TECHNIK_MAX).
-- Die Wirkung bekommt jeweils die übrige Breite. Muss im Schriftkontext der Tabelle aufgerufen werden.
function zauberdokument.ritual_spalten(num_rows, linewidth_sp)
  local rituale = data.Magie.Rituale
  local anzahl = math.min(num_rows, #rituale)

  ritual_mit_wirkungsdauer = irgendwo_belegt(rituale, anzahl, RIT_WIRKUNGSDAUER)
  ritual_mit_reichweite = irgendwo_belegt(rituale, anzahl, RIT_REICHWEITE)
  ritual_mit_technik = irgendwo_belegt(rituale, anzahl, RIT_TECHNIK)
  ritual_mit_merkmale = false
  for i = 1, anzahl do
    if common.merkmale_belegt(rituale[i].Merkmale) then
      ritual_mit_merkmale = true
      break
    end
  end

  spaltenbreite_messen([[\ritualnamew]], "Ritualname", rituale, anzahl, 1, RIT_NAME_MAX)
  probenbreite_messen(rituale, anzahl)
  if ritual_mit_technik then
    spaltenbreite_messen([[\ritualtechw]], "Technik", rituale, anzahl, RIT_TECHNIK, RIT_TECHNIK_MAX)
  end
  if ritual_mit_merkmale then
    spaltenbreite_messen([[\ritualmerkw]], "Merkmale", rituale, anzahl, RIT_MERKMALE, RIT_MERKMALE_MAX,
      function(r) return common.merkmale_zeilen(r.Merkmale) end)
  end

  -- Im Querformat ist die Box breiter; die zusätzliche Breite bekommt die Wirkung.
  local extra = (linewidth_sp - tex.sp(RIT_BREITE_HOCH .. "cm")) / tex.sp("1cm")
  local total = RIT_NAME_WIRKUNG + extra - RIT_UEBERSTAND  -- cm für Name + Wirkung (+ Technik)

  local dauer = RIT_DAUER
  local dauerspalten, wdkopf, reichspalte, reichkopf = "", "", "", ""
  if ritual_mit_wirkungsdauer then
    dauer = RIT_DAUER * 2 / 3
    total = total - (2 * dauer - RIT_DAUER) - RIT_SPALTE_PAD
    dauerspalten = [[|x{\ritualdauerw}]]
    wdkopf = [[\scriptsize\textbf{WD} &]]
  end
  local reich = RIT_DAUER * 2 / 3
  if ritual_mit_reichweite then
    total = total - reich - RIT_SPALTE_PAD
    reichspalte = [[|x{\ritualreichw}]]
    reichkopf = [[\scriptsize\textbf{Reichw.} &]]
  end
  tex.sprint(string.format([[\ritualdauerw=%.5fcm\ritualreichw=%.5fcm]], dauer, reich))

  -- Breite der Wirkung = übrige Breite - Name (- Technik - Merkmale)
  local abzug = ""
  local techspalte, techkopf, merkspalte, merkkopf = "", "", "", ""
  if ritual_mit_technik then
    abzug = abzug .. string.format([[-\ritualtechw-%.5fcm]], RIT_SPALTE_PAD)
    techspalte = [[|p{\ritualtechw}]]
    techkopf = [[& \scriptsize\textbf{Technik}]]
  end
  if ritual_mit_merkmale then
    abzug = abzug .. string.format([[-\ritualmerkw-%.5fcm]], RIT_SPALTE_PAD)
    merkspalte = [[|p{\ritualmerkw}]]
    merkkopf = [[& \scriptsize\textbf{Merkmale}]]
  end
  tex.sprint(string.format([[\ritualwirkw=\dimexpr %.5fcm-\ritualnamew%s-\ritualprobew+%.5fcm+2\zlbul\relax]],
    total, abzug, RIT_PROBE_BASIS))

  tex.sprint([[\def\ritualcols{p{\ritualnamew}|x{\ritualprobew}|x{\ritualdauerw}|x{2cm}]]
    .. dauerspalten .. reichspalte .. [[|p{\ritualwirkw}]] .. techspalte .. merkspalte .. "}")
  tex.sprint([[\def\ritualwdkopf{]] .. wdkopf .. [[}\def\ritualreichkopf{]] .. reichkopf
    .. [[}\def\ritualtechkopf{]] .. techkopf .. [[}\def\ritualmerkkopf{]] .. merkkopf .. [[}]])
end

-- Höhe jedes Rituals in Textzeilen (von ritual_hoehen gemessen)
local ritual_hoehen_tab = {}

-- Misst für jedes angezeigte Ritual, wie viele Textzeilen seine mehrzeiligen Zellen (Name, Probe, Wirkung,
-- Technik) bei den aktuellen Spaltenbreiten belegen; die Zeile ist so hoch wie die höchste dieser Zellen.
-- Muss nach ritual_spalten im Schriftkontext der Tabelle aufgerufen werden; die Ergebnisse stehen erst
-- nach dem Ende des \directlua-Aufrufs zur Verfügung.
function zauberdokument.ritual_hoehen(num_rows)
  ritual_hoehen_tab = {}
  local rituale = data.Magie.Rituale
  local function messen(i, breite, zentriert, zelle)
    common.zeilen_messen(breite, zentriert, zelle, "zauberdokument.ritual_hoehe_setzen", i)
  end
  for i = 1, math.min(num_rows, #rituale) do
    local r = rituale[i]
    messen(i, [[\ritualnamew]], false, function() tex.sprint(-2, r[1]) end)
    messen(i, [[\ritualprobew]], true, function() common.probe_zelle(r) end)
    messen(i, [[\ritualwirkw]], false, function() common.zeilen_setzen(r[7]) end)
    if ritual_mit_technik then
      messen(i, [[\ritualtechw]], false, function() tex.sprint(-2, r[RIT_TECHNIK]) end)
    end
    if ritual_mit_merkmale then
      messen(i, [[\ritualmerkw]], false, function() common.merkmale_setzen(r.Merkmale) end)
    end
  end
end

function zauberdokument.ritual_hoehe_setzen(i, zeilen)
  ritual_hoehen_tab[i] = math.max(ritual_hoehen_tab[i] or 1, zeilen)
end

-- Gibt die Zeilen der Ritualtabelle aus (nach ritual_spalten und ritual_hoehen). Mehrzeilige Rituale
-- belegen mehrere der num_rows Textzeilen; der Rest wird mit leeren Zeilen aufgefüllt.
function zauberdokument.ritual_zeilen(num_rows)
  local anzahl_spalten = 5
  if ritual_mit_wirkungsdauer then anzahl_spalten = anzahl_spalten + 1 end
  if ritual_mit_reichweite then anzahl_spalten = anzahl_spalten + 1 end
  if ritual_mit_technik then anzahl_spalten = anzahl_spalten + 1 end
  if ritual_mit_merkmale then anzahl_spalten = anzahl_spalten + 1 end

  local zeilen = {}
  local belegt = 0
  local wirkung_spalte, merkmale_spalte -- Spalten, deren Inhalt eine Liste ist
  for i, r in ipairs(data.Magie.Rituale) do
    local h = ritual_hoehen_tab[i] or 1
    if belegt + h > num_rows then break end
    belegt = belegt + h
    -- Reihenfolge: Name, Probe, Dauer, Kosten, [WD], [Reichweite], Wirkung, [Technik]
    local z = {r[1], r, r[5], r[6]}
    local n = 4
    local function add(v) n = n + 1; z[n] = v end
    if ritual_mit_wirkungsdauer then add(r[RIT_WIRKUNGSDAUER]) end
    if ritual_mit_reichweite then add(r[RIT_REICHWEITE]) end
    add(r[7])
    wirkung_spalte = n
    if ritual_mit_technik then add(r[RIT_TECHNIK]) end
    if ritual_mit_merkmale then
      add(r[RIT_MERKMALE])
      merkmale_spalte = n
    end
    zeilen[i] = z
  end
  local ausgabe = {[2] = function(r) common.probe_zelle(r) end}
  if wirkung_spalte ~= nil then
    ausgabe[wirkung_spalte] = common.zeilen_setzen
  end
  if merkmale_spalte ~= nil then
    ausgabe[merkmale_spalte] = common.merkmale_setzen
  end
  common.inner_rows(zeilen, anzahl_spalten, #zeilen + math.max(0, num_rows - belegt), ausgabe)
end

return zauberdokument
