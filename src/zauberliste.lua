local schema = require("schema")
local data = require("data")
local common = require("common")

local repraesentationen = {
  label = {
    Ach      = "Kristallomantisch",
    Alh      = "Alhanisch",
    Bor      = "Borbaradianisch",
    Dru      = "Druidisch",
    Dra      = "Drachisch",
    Elf      = "Elfisch",
    Fee      = "Feen",
    Geo      = "Geodisch",
    Gro      = "Grolmisch",
    ["Gül"]  = "Güldenländisch",
    Kob      = "Koboldisch",
    Kop      = "Kophtanisch",
    Hex      = "Hexisch",
    Mag      = "Gildenmagisch",
    Mud      = "Mudramulisch",
    Nac      = "Nachtalbisch",
    Srl      = "Scharlatanisch",
    Sch      = "Schelmisch"
  }
}
setmetatable(repraesentationen.label, {
  __call = function(self, name)
    res = self[name]
    return res ~= nil and res or name
  end
})

function repraesentationen.render(self, list)
  for i, item in ipairs(list) do
    if i ~= 1 then
      tex.sprint(-2, ", ")
    end
    tex.sprint(-2, self.label(item))
  end
end

local zauberliste = {
  repraesentationen = repraesentationen
}

-- Zeilen pro Seite (Hochformat / Querformat)
local ZEILEN_HOCH = 49
local ZEILEN_QUER = 30
-- Breite des Tabelleninhalts im Hochformat und Grundbreiten der Spalten Name und Merkmale
local BREITE_HOCH = 18.4  -- cm
local NAME_HOCH = 6.95    -- cm
local MERKMALE_HOCH = 5.2 -- cm
-- Die Tabelle mit den Grundbreiten ist um diesen Betrag breiter als die Box; er wird von der Spalte
-- Merkmale abgezogen, damit rechts derselbe Abstand zum Rahmen bleibt wie links.
local UEBERSTAND = 0.18   -- cm
-- Die Spalte "Lern" ist um diesen Betrag breiter als die frühere Grundbreite von 0,55 cm, damit der
-- Gedächtnis-Faktor neben der Spalte Platz hat; die Spalte Name gibt die Breite ab.
local LERN_MEHR = 0.2     -- cm
-- Frühere feste Breiten der Spalten ZfW und Rep, jetzt ihre Maximalbreite
local ZFW_BREITE = 0.65 -- cm
local REP_BREITE = 0.8  -- cm

local function ist_quer()
  -- current_page ist für Seiten ohne Parameter (void) nicht gesetzt, daher der Seitentyp separat
  return common.current_kind == "ZauberlisteQuer"
end

-- Ab der zweiten Seite entfällt der Kopfblock mit Repräsentationen, Merkmalen usw.; der frei werdende Platz
-- (etwa 6 Zeilen) bietet ZEILEN_FOLGESEITEN_MEHR zusätzlichen Zeilen Raum.
local ZEILEN_FOLGESEITEN_MEHR = 5

local function zeilen_pro_seite(seite)
  local n = ist_quer() and ZEILEN_QUER or ZEILEN_HOCH
  if seite ~= nil and seite > 1 then
    n = n + ZEILEN_FOLGESEITEN_MEHR
  end
  return n
end

-- Die Spalte "Seite" erscheint nur, wenn mindestens ein Zauber eine Seitenzahl hat.
local SEITE_BREITE = 0.7  -- cm, Breite der Spalte "Seite"
local SEITE_PAD = 0.1552  -- cm, Platzbedarf der Spalte neben ihrer Breite (2 x tabcolsep + Trennlinie)
local mit_seite = true

local function hat_seitenzahl(z)
  local seite = z.Seite
  return seite ~= nil and seite ~= ""
end

local function irgendwo_seite()
  for _, z in ipairs(data.Magie.Zauber) do
    if hat_seitenzahl(z) then
      return true
    end
  end
  return false
end

-- Im Querformat gibt es zusätzlich die Spalte "Wirkung" vor Merkmale.
-- Merkmale richtet sich dort nach dem breitesten Eintrag, mindestens so breit wie die Überschrift und höchstens
-- so breit wie der Text MERKMALE_MAX_TEXT. Der Name bekommt die Breite
-- des breitesten Namens, mindestens NAME_MIN_QUER der Breite, die er sonst hätte, und höchstens so breit
-- wie der Text NAME_MAX_TEXT (längere Namen brechen um). Die Wirkung bekommt die übrige Breite.
local NAME_BASIS_QUER = 0.5
local NAME_MIN_QUER = 0.6 * 0.6 * NAME_BASIS_QUER
local NAME_FAKTOR = 0.8 -- Name im Querformat: Minimal- und Maximalbreite um 20 % verkleinert
local NAME_MAX_TEXT = "Blick in die Gedanken" -- Maximalbreite des Namens im Querformat: so breit wie dieser Text
local MERKMALE_MAX_TEXT = "Objekt, Temporal," -- Maximalbreite der Merkmale im Querformat: so breit wie dieser Text
local WIRKUNG_PAD = 0.1552 -- cm, Platzbedarf der Spalte neben ihrer Breite (2 x tabcolsep + Trennlinie)
local NAME_RESERVE = 0.5   -- pt, kleine Reserve, damit der längste Name sicher nicht umbricht
-- Die Probenspalte ersetzt die frühere Gruppe aus drei Zellen à 0,55 cm mit zwei Punkten dazwischen.
-- Sie wächst bis zur Breite von "XX•XX•XX +Mod." mit dem breitesten Eintrag und ist mindestens so breit wie "MM•MM•MM".
local PROBE_BASIS = 1.65   -- cm, drei Zellen (ohne die Breite der beiden Punkte)
local PROBE_RESERVE = 0.5  -- pt, kleine Reserve, damit der breiteste Eintrag sicher nicht umbricht
-- Im Querformat gibt es außerdem die optionalen Spalten "Dauer" und "Kosten" zwischen ZfW und Wirkung; sie
-- erscheinen nur, wenn mindestens ein Zauber einen Wert hat. Dauer ist so breit wie "XX Aktionen", Kosten
-- mindestens so breit wie "XX AsP" und höchstens wie "XX Aktionen"; dazwischen richtet sich die Breite nach
-- dem breitesten Eintrag, danach bricht der Text um.
-- Außerdem steht Komp im Querformat hinter Rep.
-- Dahinter folgen die optionalen Spalten "WD" (Wirkungsdauer) und "Reichw." (Reichweite) mit denselben Regeln;
-- sie sind mindestens so breit wie der Text "Reichw." der Überschrift und höchstens so breit wie "XX Aktionen".
-- ZfW und Rep sind so breit wie ihr breitester Eintrag, mindestens so breit wie ihre Überschrift und höchstens
-- so breit wie früher (ZFW_BREITE, REP_BREITE); die frei werdende Breite geht an Name bzw. Wirkung.
-- Danach folgt "Ziel": mindestens so breit wie die Überschrift, höchstens 130 % von "(Einzelobjekt)".
-- Hinter der Wirkung steht die optionale Spalte "Modifikationen / Varianten" (Zeilen wie bei der Wirkung):
-- mindestens so breit wie "Modifikationen /" der Überschrift, höchstens 120 % von
-- "KL bei Vertraute/Reit/Haustiere +3 - +5".
local ZIEL_MAX_FAKTOR = 1.3
-- Aussehen der Marken (Modifikationen/Varianten): einfarbige Pillen ohne Rand, auf allen Zeilen gleich.
-- Füllung: Grauwert (0 = schwarz, 1 = weiß) oder drei RGB-Werte als Text, getrennt für graue und weiße
-- Tabellenzeilen (\rowcolors{2}{white}{gray!30}: die erste Zeile der Tabelle ist grau, die zweite weiß usw.);
-- rand = -1: kein Rand, sonst Grauwert des Randes. Maße in pt: Randbreite, Eckenradius (große Werte = Pille),
-- Abstand zur Zeilenhöhe oben/unten, Innenabstand links/rechts, Abstand zwischen Marken.
local MARKE = {
  fuellung_auf_grau = "0.78", fuellung_auf_weiss = "0.78",
  rand = -1, randbreite = 0.4,
  radius = 99, einzug = 0.5, innen = 3, abstand = 3,
}

local MOD_MAX_FAKTOR = 1.2
-- Davor steht die optionale Spalte "Technik" (vor Merkmale): mindestens so breit wie die Überschrift,
-- höchstens das Dreifache davon.
local TECHNIK_MAX_FAKTOR = 3
local MOD_KOPF = {raw = [[\raggedright\arraybackslash Modifikationen~/ \mbox{Varianten}]]} -- Umbruch nur hinter dem "/", "Varianten" nicht getrennt
-- Verteilung der Breite im Querformat (Prioritäten): Alle Spalten bekommen zuerst ihre Mindestbreite (breitestes
-- Wort bzw. Überschrift; Probe: "MM•MM•MM"), die Wirkung WIRKUNG_MIN. Der Rest wird in dieser Reihenfolge bis zur
-- jeweiligen Wunschbreite (breitester Eintrag, begrenzt durch das Maximum der Spalte) aufgefüllt:
--   1. Wirkung bis WIRKUNG_ZIEL, dann Modifikationen (und Technik)   2. Probe
--   3. Dauer, Kosten, WD, Reichw.   4. Ziel   5. Merkmale   6. alles Übrige geht an die Wirkung
-- Ziel und Merkmale werden im Querformat nicht getrennt und können bis auf ihr breitestes Wort schrumpfen.
-- Reicht der Platz nicht einmal für die Mindestbreiten, wird zuletzt die Wirkung schmaler.
local WIRKUNG_MIN = 3  -- cm
local WIRKUNG_ZIEL = 6 -- cm
local LINKSBUENDIG = [[\raggedright\arraybackslash]] -- TeX: kein Blocksatz
local KEINE_TRENNUNG = [[\hyphenpenalty=10000 \exhyphenpenalty=10000 ]] -- TeX: Wörter nicht trennen
local SPALTE_RESERVE = 0.5 -- pt, kleine Reserve, damit der breiteste Eintrag sicher nicht umbricht
local mit_wirkung = false
local mit_mod = false
-- Die Spalte Technik wird auf der Zauberliste derzeit nicht angezeigt (das Feld bleibt gültig).
local TECHNIK_ANZEIGEN = false
local mit_tech = false
local function mod_belegt()
  for _, z in ipairs(data.Magie.Zauber) do
    if #z.Modifikationen > 0 then return true end
  end
  return false
end

local cm = tex.sp("1cm")

-- Optionale Zusatzspalten des Querformats in der Reihenfolge von links nach rechts.
-- min/max liefern die Grenzen der Breite in cm (nach messen()); aktiv und breite setzt spalten().
local ZUSATZ = {
  {feld = "Dauer", kopf = "Dauer", mess = "zldauermess", wort = "zldauerwort", kopfbreite = "zldauerkopf",
    min = function() return tex.dimen.zldauermin / cm end,
    max = function() return tex.dimen.zldauermin / cm end},
  {feld = "Kosten", kopf = "Kosten", mess = "zlkostenmess", wort = "zlkostenwort", kopfbreite = "zlkostenkopf",
    min = function() return tex.dimen.zlkostenmin / cm end,
    max = function() return tex.dimen.zldauermin / cm end},
  {feld = "Wirkungsdauer", kopf = "WD", mess = "zlwdmess", wort = "zlwdwort", kopfbreite = "zlwdmin",
    min = function() return (tex.dimen.zlwdmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zldauermin / cm end},
  {feld = "Reichweite", kopf = "Reichw.", mess = "zlreichmess", wort = "zlreichwort", kopfbreite = "zlwdmin",
    min = function() return (tex.dimen.zlwdmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zldauermin / cm end},
  {feld = "Ziel", kopf = "Ziel", mess = "zlzielmess", wort = "zlzielwort", kopfbreite = "zlzielmin", keine_trennung = true,
    min = function() return (tex.dimen.zlzielmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zlzielmax / cm * ZIEL_MAX_FAKTOR end},
}

local function irgendwo_belegt(feld)
  for _, z in ipairs(data.Magie.Zauber) do
    if common.zeilen_belegt(z[feld]) then
      return true
    end
  end
  return false
end

-- Breiten der Spalten in cm (von spalten gesetzt) und Höhe jedes Zaubers in Textzeilen (von hoehen gemessen)
local breiten = {}
local zeilenhoehen = {}

-- Setzt die Länge \zlextra (Mehrbreite gegenüber dem Hochformat).
function zauberliste.extra(linewidth_sp)
  tex.sprint(string.format([[\global\zlextra=%dsp]], linewidth_sp - tex.sp(BREITE_HOCH .. "cm")))
end

local zelle_merkmale -- siehe unten
local marken_setzen -- siehe unten

-- Misst in der Schrift der Tabelle die Breite des breitesten Namens (inklusive Spezialisierungen und
-- Hauszauber-Symbol, nur im Querformat) in \zlmess, die des breitesten Probe-Eintrags in \zlprobemess sowie
-- die Referenzbreiten der Probe "MM•MM•MM" (\zlprobemin) und "XX•XX•XX +Mod." (\zlprobemax) und die Breite
-- eines Punktes (\zlbul). Muss im Schriftkontext der Tabelle aufgerufen werden; die Ergebnisse stehen erst
-- nach dem Ende des \directlua-Aufrufs zur Verfügung.
-- Misst die Breite jedes Wortes des Textes und merkt sich das breiteste in der TeX-Länge `laenge`
local function woerter_messen(laenge, text)
  for wort in text:gmatch("%S+") do
    common.text_breite_max(laenge, wort)
  end
end

function zauberliste.messen()
  tex.sprint(string.format([[\zltagpad=%spt \zltaggap=%spt ]], MARKE.innen, MARKE.abstand))
  tex.sprint([[\settowidth{\zlbul}{\textbullet}]])
  tex.sprint([[\settowidth{\zlprobemin}{MM\textbullet{}MM\textbullet{}MM}]])
  tex.sprint([[\settowidth{\zlprobemax}{XX\textbullet{}XX\textbullet{}XX +Mod.}\zlprobemess=0pt \zlmess=0pt ]])
  tex.sprint([[\settowidth{\zldauermin}{XX Aktionen}\settowidth{\zlkostenmin}{XX AsP}]])
  tex.sprint([[\zldauermess=0pt \zlkostenmess=0pt ]])
  tex.sprint([[\settowidth{\zlwdmin}{\scriptsize\dsaSH{}Reichw.}\zlwdmess=0pt \zlreichmess=0pt ]])
  tex.sprint([[\settowidth{\zlzielmin}{\scriptsize\dsaSH{}Ziel}\settowidth{\zlzielmax}{(Einzelobjekt)}\zlzielmess=0pt ]])
  tex.sprint([[\settowidth{\zlnamemax}{]] .. NAME_MAX_TEXT .. [[}]])
  tex.sprint([[\settowidth{\zlzfwmin}{\scriptsize\dsaSH{}ZfW}\settowidth{\zlrepmin}{\scriptsize\dsaSH{}Rep}\zlzfwmess=0pt \zlrepmess=0pt ]])
  tex.sprint([[\settowidth{\zlmodmin}{\scriptsize\dsaSH{}Modifikationen~/}]])
  tex.sprint([[\settowidth{\zlmodmax}{KL bei Vertraute/Reit/Haustiere +3 - +5}\zlmodmess=0pt ]])
  tex.sprint([[\settowidth{\zltechmin}{\scriptsize\dsaSH{}Technik}\zltechmess=0pt ]])
  tex.sprint([[\settowidth{\zlmerkmin}{\scriptsize\dsaSH{}Merkmale}\zlmerkmess=0pt ]])
  tex.sprint([[\settowidth{\zlmerkmax}{]] .. MERKMALE_MAX_TEXT .. [[}]])
  tex.sprint([[\settowidth{\zldauerkopf}{\scriptsize\dsaSH{}Dauer}\settowidth{\zlkostenkopf}{\scriptsize\dsaSH{}Kosten}]])
  for _, sp in ipairs(ZUSATZ) do
    tex.sprint([[\]] .. sp.wort .. [[=0pt ]])
  end
  tex.sprint([[\zlmodwort=0pt \zltechwort=0pt \zlmerkwort=0pt ]])
  for _, z in ipairs(data.Magie.Zauber) do
    if ist_quer() then
      for _, sp in ipairs(ZUSATZ) do
        for _, zeile in ipairs(common.zeilen(z[sp.feld])) do
          common.text_breite_max([[\]] .. sp.mess, zeile)
          woerter_messen([[\]] .. sp.wort, zeile)
        end
      end
      common.text_breite_max([[\zltechmess]], z.Technik)
      woerter_messen([[\zltechwort]], z.Technik)
      -- Modifikationen sind Marken: \zlmodmess = alle Marken eines Zaubers in einer Zeile,
      -- \zlmodwort = die breiteste einzelne Marke (wird nie umgebrochen)
      common.breite_max([[\zlmodmess]], function() marken_setzen(z.Modifikationen, nil) end)
      for _, zeile in ipairs(common.zeilen(z.Modifikationen)) do
        common.breite_max([[\zlmodwort]], function() marken_setzen(zeile, nil) end)
      end
      for _, zeile in ipairs(common.merkmale_zeilen(z.Merkmale)) do
        common.text_breite_max([[\zlmerkmess]], zeile)
        woerter_messen([[\zlmerkwort]], zeile)
      end
    end
    common.breite_max([[\zlprobemess]], function() common.probe_zelle(z) end)
    common.text_breite_max([[\zlzfwmess]], z.ZfW ~= nil and tostring(z.ZfW) or "")
    common.text_breite_max([[\zlrepmess]], z.Repraesentation)
    if ist_quer() then
      local zeilen = common.spezialisierungen_zeilen(z.Name, z.Spezialisierungen)
      for i, zeile in ipairs(zeilen) do
        common.breite_max([[\zlmess]], function()
          tex.sprint(-2, zeile)
          if i == #zeilen and z.Hauszauber then
            tex.sprint([[ \faHome]])
          end
        end)
      end
    end
  end
end

-- Setzt die Spaltendefinition \zlcols und merkt sich die Breiten.
-- Entfällt die Spalte "Seite", bekommt der Name ihre Breite.
-- Die Probenspalte wächst mit ihrem breitesten Eintrag; die zusätzliche Breite geht im Hochformat vom
-- Namen ab, im Querformat von der Wirkung.
-- Im Querformat werden Name und Merkmale verkleinert und die frei werdende Breite geht an die Wirkung.
-- Muss nach zauberliste.messen() aufgerufen werden.
function zauberliste.spalten(linewidth_sp)
  mit_seite = irgendwo_seite()
  mit_wirkung = ist_quer()
  local extra = (linewidth_sp - tex.sp(BREITE_HOCH .. "cm")) / cm
  local name = NAME_HOCH + extra / 2 - LERN_MEHR
  local merkmale = MERKMALE_HOCH + extra / 2 - UEBERSTAND
  local seitenspalte = [[y{]] .. SEITE_BREITE .. [[cm}|]]
  if not mit_seite then
    name = name + SEITE_BREITE + SEITE_PAD
    seitenspalte = ""
  end

  local probe_alt = PROBE_BASIS + 2 * tex.dimen.zlbul / cm
  local probe_min = tex.dimen.zlprobemin / cm
  local probe_max = math.max(probe_min, tex.dimen.zlprobemax / cm)
  local probe_gemessen = (tex.dimen.zlprobemess + PROBE_RESERVE * 65536) / cm
  local probe = math.max(probe_min, math.min(probe_max, probe_gemessen))
  local mehr = probe - probe_alt

  -- ZfW und Rep: breitester Eintrag, mindestens Überschrift, höchstens frühere Breite
  local function schmal(max, min_dimen, mess_dimen)
    local mn = (tex.dimen[min_dimen] + SPALTE_RESERVE * 65536) / cm
    local gm = (tex.dimen[mess_dimen] + SPALTE_RESERVE * 65536) / cm
    return math.max(mn, math.min(math.max(mn, max), gm))
  end
  local zfw = schmal(ZFW_BREITE, "zlzfwmin", "zlzfwmess")
  local rep = schmal(REP_BREITE, "zlrepmin", "zlrepmess")
  local gespart = (ZFW_BREITE - zfw) + (REP_BREITE - rep)

  local wirkung = 0
  local modbreite, techbreite = 0, 0
  mit_mod = false
  mit_tech = false
  for _, sp in ipairs(ZUSATZ) do
    sp.aktiv = mit_wirkung and irgendwo_belegt(sp.feld)
    sp.breite = 0
  end
  local spec
  if mit_wirkung then
    -- Breite, die Name und Merkmale sonst zusammen hätten, plus die der Wirkung (ohne deren eigenen Rand);
    -- davon gehen Name und alle belegten Spalten ab, der Rest ist die Wirkung (siehe WIRKUNG_MIN)
    local pool = name + merkmale - WIRKUNG_PAD + probe_alt + gespart  -- Probe ist hier eine Spalte der Verteilung
    local gemessen = (tex.dimen.zlmess + NAME_RESERVE * 65536) / cm
    local name_min = name * NAME_MIN_QUER * NAME_FAKTOR
    local name_max = math.max(name_min, (tex.dimen.zlnamemax + NAME_RESERVE * 65536) / cm * NAME_FAKTOR)
    name = math.max(name_min, math.min(name_max, gemessen))
    pool = pool - name

    local function mass(register)
      return (tex.dimen[register] + SPALTE_RESERVE * 65536) / cm
    end
    -- Wunschbreite: breitester Eintrag, mindestens `min`, höchstens `max`; Mindestbreite: breitestes Wort
    -- bzw. Überschrift (aber nie mehr als die Wunschbreite)
    local function spalte(mess, wort, kopf, min, max, rand)
      local wunsch = math.max(min, math.min(math.max(min, max), mass(mess)))
      local boden = math.min(wunsch, math.max(mass(kopf), mass(wort)))
      return {wunsch = wunsch, boden = boden, breite = boden, rand = rand}
    end

    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then
        sp.spalte = spalte(sp.mess, sp.wort, sp.kopfbreite, sp.min(), sp.max(), WIRKUNG_PAD)
      end
    end
    mit_mod = mod_belegt()
    mit_tech = TECHNIK_ANZEIGEN and irgendwo_belegt("Technik")
    local modspalte_ = mit_mod and spalte("zlmodmess", "zlmodwort", "zlmodmin", mass("zlmodmin"),
      math.max(tex.dimen.zlmodmax / cm * MOD_MAX_FAKTOR, mass("zlmodwort")), WIRKUNG_PAD) or nil
    local techspalte_ = mit_tech and spalte("zltechmess", "zltechwort", "zltechmin", mass("zltechmin"),
      tex.dimen.zltechmin / cm * TECHNIK_MAX_FAKTOR, WIRKUNG_PAD) or nil
    local probespalte = {wunsch = probe, boden = probe_min, breite = probe_min, rand = 0}
    local merkspalte = spalte("zlmerkmess", "zlmerkwort", "zlmerkmin", mass("zlmerkmin"),
      tex.dimen.zlmerkmax / cm + SPALTE_RESERVE / 72.27 * 2.54, 0)
    local wirkspalte = {wunsch = WIRKUNG_ZIEL, boden = WIRKUNG_MIN, breite = WIRKUNG_MIN, rand = 0}

    local alle = {merkspalte, wirkspalte, probespalte}
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then alle[#alle + 1] = sp.spalte end
    end
    for _, c in ipairs({modspalte_, techspalte_}) do
      if c then alle[#alle + 1] = c end
    end
    local rest = pool
    for _, c in ipairs(alle) do
      rest = rest - c.breite - c.rand
    end
    if rest < 0 then
      -- nicht einmal die Mindestbreiten passen: zuletzt wird die Wirkung schmaler (mindestens 1 cm)
      wirkspalte.breite = math.max(wirkspalte.breite + rest, 1)
      rest = 0
    end
    local function auffuellen(liste)
      for _, c in ipairs(liste) do
        local mehr_c = math.max(0, math.min(c.wunsch - c.breite, rest))
        c.breite = c.breite + mehr_c
        rest = rest - mehr_c
      end
    end
    local kurz, ziel = {}, {}
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then
        table.insert(sp.keine_trennung and ziel or kurz, sp.spalte)
      end
    end
    auffuellen({wirkspalte})
    auffuellen({modspalte_ or {wunsch = 0, breite = 0}, techspalte_ or {wunsch = 0, breite = 0}})
    auffuellen({probespalte})
    auffuellen(kurz)
    auffuellen(ziel)
    auffuellen({merkspalte})
    wirkspalte.breite = wirkspalte.breite + rest  -- alles Übrige geht an die Wirkung

    local zusatz = ""
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then
        sp.breite = sp.spalte.breite
        zusatz = zusatz .. string.format([[%sx{%.5fcm}|]],
          sp.keine_trennung and ">{" .. KEINE_TRENNUNG .. "}" or "", sp.breite)
      end
    end
    local modspalte = ""
    for _, c in ipairs({modspalte_, techspalte_}) do
      if c then modspalte = modspalte .. string.format([[>{%s}p{%.5fcm}|]], LINKSBUENDIG, c.breite) end
    end
    wirkung = wirkspalte.breite
    merkmale = merkspalte.breite
    probe = probespalte.breite
    modbreite = modspalte_ and modspalte_.breite or 0
    techbreite = techspalte_ and techspalte_.breite or 0
    spec = string.format([[%s>{%s}p{%.5fcm}|x{%.5fcm}|x{%.5fcm}|%sp{%.5fcm}|%s>{%s}x{%.5fcm}|x{%.5fcm}|x{0.6cm}|x{0.75cm}]],
      seitenspalte, LINKSBUENDIG, name, probe, zfw, zusatz, wirkung, modspalte, KEINE_TRENNUNG, merkmale, rep)
  else
    name = name - mehr + gespart
    spec = string.format([[%s>{%s}p{%.5fcm}|x{%.5fcm}|x{%.5fcm}|x{0.6cm}|p{%.5fcm}|x{%.5fcm}|x{0.75cm}]],
      seitenspalte, LINKSBUENDIG, name, probe, zfw, merkmale, rep)
  end
  breiten = {name = name, probe = probe, wirkung = wirkung, merkmale = merkmale, mod = modbreite, tech = techbreite}
  tex.sprint([[\gdef\zlcols{]] .. spec .. "}")
end

-- Gibt die Kopfzeile der Tabelle aus (nach spalten).
function zauberliste.kopf()
  local spalten = {}
  if mit_seite then
    spalten[#spalten + 1] = {1, "c|", "Seite"}
  end
  for _, v in ipairs({"Name", {1, "c|", "Probe"}, {1, "c|", "ZfW"}}) do
    spalten[#spalten + 1] = v
  end
  if mit_wirkung then
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then spalten[#spalten + 1] = sp.kopf end
    end
    spalten[#spalten + 1] = "Wirkung"
    if mit_mod then spalten[#spalten + 1] = MOD_KOPF end
    if mit_tech then spalten[#spalten + 1] = "Technik" end
    for _, v in ipairs({"Merkmale", "Rep", "Komp", "Lern"}) do
      spalten[#spalten + 1] = v
    end
  else
    for _, v in ipairs({"Komp", "Merkmale", "Rep", "Lern"}) do
      spalten[#spalten + 1] = v
    end
  end
  common.header_row("scriptsize", "dsaSH", table.unpack(spalten))
end

-- Inhalte der Zellen, die mehrzeilig werden können
local function zelle_name(z)
  common.name_mit_spezialisierungen(z.Name, z.Spezialisierungen)
  if z.Hauszauber then
    tex.sprint([[\hfill\faHome]])
  end
end

-- Modifikationen/Varianten: jeder Eintrag der Liste ist eine "Marke" (abgerundetes Kästchen), die nie
-- umgebrochen wird; mehrere Marken stehen nebeneinander, solange die Spalte breit genug ist.
-- `parameter` sind die Zeichenparameter für common.marke; nil = nur messen (ohne Zeichnung).
function marken_setzen(wert, parameter)
  for j, zeile in ipairs(common.zeilen(wert)) do
    if j > 1 then
      tex.sprint([[\hskip 0pt\relax ]])
    end
    tex.sprint(parameter and string.format([[\zltag{%s}{]], parameter) or [[\zltagmess{]])
    tex.sprint(-2, zeile)
    tex.sprint("}")
  end
end

local function zelle_modifikationen(z, nr)
  local fuellung = (nr or 1) % 2 == 1 and MARKE.fuellung_auf_grau or MARKE.fuellung_auf_weiss
  marken_setzen(z.Modifikationen, string.format("\"%s\",%s,%s,%s,%s", fuellung, MARKE.rand, MARKE.randbreite, MARKE.radius, MARKE.einzug))
end

local function zelle_wirkung(z)
  common.zeilen_setzen(z.Wirkung)
end

function zelle_merkmale(z)
  common.merkmale_setzen(z.Merkmale)
end

-- Misst für jeden Zauber, wie viele Textzeilen seine mehrzeiligen Zellen (Name, Probe, Wirkung, Merkmale)
-- bei den aktuellen Spaltenbreiten belegen; die Zeile ist so hoch wie die höchste dieser Zellen.
-- Muss nach zauberliste.spalten() im Schriftkontext der Tabelle aufgerufen werden; die Ergebnisse stehen
-- erst nach dem Ende des \directlua-Aufrufs zur Verfügung.
function zauberliste.hoehen()
  zeilenhoehen = {}
  local function messen(i, breite, zentriert, zelle, vorspann)
    common.zeilen_messen(string.format("%.5fcm", breite), zentriert, zelle, "zauberliste.hoehe_setzen", i, vorspann)
  end
  for i, z in ipairs(data.Magie.Zauber) do
    messen(i, breiten.name, false, function() zelle_name(z) end, LINKSBUENDIG)
    messen(i, breiten.probe, true, function() common.probe_zelle(z) end)
    messen(i, breiten.merkmale, mit_wirkung, function() zelle_merkmale(z) end, mit_wirkung and KEINE_TRENNUNG or nil)
    if mit_wirkung then
      messen(i, breiten.wirkung, false, function() zelle_wirkung(z) end)
      if mit_mod then messen(i, breiten.mod, false, function() zelle_modifikationen(z, 1) end, LINKSBUENDIG) end
      if mit_tech then messen(i, breiten.tech, false, function() tex.sprint(-2, z.Technik) end, LINKSBUENDIG) end
      for _, sp in ipairs(ZUSATZ) do
        if sp.aktiv then
          messen(i, sp.breite, true, function() common.zeilen_setzen(z[sp.feld]) end,
            sp.keine_trennung and KEINE_TRENNUNG or nil)
        end
      end
    end
  end
end

function zauberliste.hoehe_setzen(i, zeilen)
  zeilenhoehen[i] = math.max(zeilenhoehen[i] or 1, zeilen)
end

-- Teilt die Zauber auf die Seiten auf. Eine Seite fasst zeilen_pro_seite() Textzeilen;
-- mehrzeilige Zauber belegen entsprechend mehr davon.
-- Gibt eine Liste von {erste = , letzte = , hoehe = } zurück (Index der Zauber, belegte Zeilen).
local function seitenaufteilung()
  local seiten = {}
  local aktuell
  for i, _ in ipairs(data.Magie.Zauber) do
    local h = zeilenhoehen[i] or 1
    if aktuell == nil or aktuell.hoehe + h > aktuell.pro_seite then
      aktuell = {erste = i, letzte = i - 1, hoehe = 0, pro_seite = zeilen_pro_seite(#seiten + 1)}
      seiten[#seiten + 1] = aktuell
    end
    aktuell.letzte = i
    aktuell.hoehe = aktuell.hoehe + h
  end
  return seiten
end

-- Gibt die Zeilen der Seite `seite` (ab 1) aus.
function zauberliste.seite_nr(seite)
  local seiten = seitenaufteilung()
  local s = seiten[seite] or {erste = 1, letzte = 0, hoehe = 0}
  -- leere Zeilen zum Auffüllen gibt es nur auf der letzten Seite der Zauberliste
  local leer = 0
  if seite >= #seiten then
    leer = zeilen_pro_seite(seite) - s.hoehe
  end
  zauberliste.seite(s.erste, s.letzte, leer)
end

-- Setzt \zlweiter, ob es eine Seite `seite` gibt. Die Aufteilung hängt von den gemessenen Zeilenhöhen ab,
-- die erst im Schriftkontext der Tabelle bekannt sind; daher werden die Seiten nacheinander erzeugt
-- (Schleife \zlseiten in dsa.cls, ohne Verschachtelung, damit die Seitenzahl nicht begrenzt ist).
function zauberliste.weiter(seite)
  tex.sprint(#seitenaufteilung() >= seite and [[\zlweitertrue]] or [[\zlweiterfalse]])
end

local function leere_zeile()
  local n = 6 + (mit_seite and 1 or 0) + (mit_wirkung and 1 or 0) + (mit_mod and 1 or 0) + (mit_tech and 1 or 0)
  for _, sp in ipairs(ZUSATZ) do
    if sp.aktiv then n = n + 1 end
  end
  for j = 1, n do
    tex.sprint("&")
  end
end

local function zauberzeile(z, nr)
  if mit_seite then
    tex.sprint(-2, z.Seite)
    tex.sprint("&")
  end
  zelle_name(z)
  tex.sprint("&")
  common.probe_zelle(z)
  tex.sprint("&")
  tex.sprint(-2, z.ZfW)
  tex.sprint("&")
  if mit_wirkung then
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then
        common.zeilen_setzen(z[sp.feld])
        tex.sprint("&")
      end
    end
    zelle_wirkung(z)
    tex.sprint("&")
    if mit_mod then
      zelle_modifikationen(z, nr)
      tex.sprint("&")
    end
    if mit_tech then
      tex.sprint(-2, z.Technik)
      tex.sprint("&")
    end
    zelle_merkmale(z)
    tex.sprint("&")
    tex.sprint(-2, z.Repraesentation)
    tex.sprint("&")
    tex.sprint(-2, z.Komplexitaet)
  else
    tex.sprint(-2, z.Komplexitaet)
    tex.sprint("&")
    zelle_merkmale(z)
    tex.sprint("&")
    tex.sprint(-2, z.Repraesentation)
  end
  tex.sprint("&")
  local lern = data:lernschwierigkeit(z)
  tex.sprint(-2, lern)
  if lern ~= "" then
    tex.sprint(common.faktor_tex(data:tgruppe_faktor("Zauber", z.Repraesentation)))
  end
end

-- Gibt die Zauber `erste` bis `letzte` aus, danach `leer` leere Zeilen.
function zauberliste.seite(erste, letzte, leer)
  local zauber = data.Magie.Zauber
  local erste_zeile = true
  local function trenner()
    if erste_zeile then
      erste_zeile = false
    else
      tex.sprint([[\\ \hline]])
    end
  end
  for i=erste,letzte do
    trenner()
    zauberzeile(zauber[i], i - erste + 1)
  end
  for i=1,leer do
    trenner()
    leere_zeile()
  end
end

-- Erzeugt alle Seiten (Schleife \zlseiten, beginnend bei Seite 1).
function zauberliste.render()
  tex.print([[\global\zlseite=1 \zlseiten]])
  tex.print("")
end

function zauberliste.quer()
  return ist_quer()
end

return zauberliste