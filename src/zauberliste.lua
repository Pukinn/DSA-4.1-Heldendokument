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

local merkmale = {
  kurz = {
    Antimagie         = "Anti",
    Geisterwesen      = "Geist",
    Metamagie         = "Meta",
    Blakharaz         = "BLK",
    Belhalhar         = "BLH",
    Charyptoroth      = "CPT",
    Lolgramoth        = "LGM",
    Thargunitoth      = "TGT",
    Amazeroth         = "AMZ",
    Belshirash        = "BLS",
    Asfaloth          = "ASF",
    Tasfarelel        = "TSF",
    Belzhorash        = "BLZ",
    Agrimoth          = "AGM",
    Belkelel          = "BLL",
  }
}

setmetatable(merkmale.kurz, {
  __call = function(self, name)
    res = self[name]
    return res ~= nil and res or name
  end
})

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

local function ist_quer()
  -- current_page ist für Seiten ohne Parameter (void) nicht gesetzt, daher der Seitentyp separat
  return common.current_kind == "ZauberlisteQuer"
end

local function zeilen_pro_seite()
  return ist_quer() and ZEILEN_QUER or ZEILEN_HOCH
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
-- ein Anteil (MERKMALE_ANTEIL_QUER) seiner sonstigen Breite. Der Name bekommt die Breite
-- des breitesten Namens, mindestens NAME_MIN_QUER und höchstens NAME_MAX_QUER der Breite, die er sonst
-- hätte (größere Namen brechen um). Die Wirkung bekommt die übrige Breite.
local NAME_BASIS_QUER = 0.5
local NAME_MIN_QUER = 0.6 * 0.6 * NAME_BASIS_QUER
local NAME_MAX_QUER = 1.2 * NAME_BASIS_QUER
local MERKMALE_ANTEIL_QUER = 0.4
local WIRKUNG_PAD = 0.1552 -- cm, Platzbedarf der Spalte neben ihrer Breite (2 x tabcolsep + Trennlinie)
local NAME_RESERVE = 0.5   -- pt, kleine Reserve, damit der längste Name sicher nicht umbricht
-- Die Probenspalte ersetzt die frühere Gruppe aus drei Zellen à 0,55 cm mit zwei Punkten dazwischen.
-- Sie wächst bis zur Breite von "XX•XX•XX +Mod." mit dem breitesten Eintrag und ist nie schmaler als vorher.
local PROBE_BASIS = 1.65   -- cm, drei Zellen (ohne die Breite der beiden Punkte)
local PROBE_RESERVE = 0.5  -- pt, kleine Reserve, damit der breiteste Eintrag sicher nicht umbricht
-- Im Querformat gibt es außerdem die optionalen Spalten "Dauer" und "Kosten" zwischen ZfW und Wirkung; sie
-- erscheinen nur, wenn mindestens ein Zauber einen Wert hat. Dauer ist mindestens so breit wie "XX Aktionen"
-- und höchstens 150 % davon, Kosten mindestens so breit wie "XX AsP" und höchstens wie "XX AsP / XX Aktionen";
-- dazwischen richtet sich die Breite nach dem breitesten Eintrag, danach bricht der Text um.
-- Außerdem steht Komp im Querformat hinter Rep.
-- Dahinter folgen die optionalen Spalten "WD" (Wirkungsdauer) und "Reichw." (Reichweite) mit denselben Regeln;
-- sie sind mindestens so breit wie der Text "Reichw." der Überschrift und höchstens so breit wie Dauer maximal.
-- Danach folgt "Ziel": mindestens so breit wie die Überschrift, höchstens 130 % von "(Einzelobjekt)".
-- Hinter der Wirkung steht die optionale Spalte "Modifikationen / Varianten" (Zeilen wie bei der Wirkung):
-- mindestens so breit wie "Modifikationen /" der Überschrift, höchstens 120 % von
-- "KL bei Vertraute/Reit/Haustiere +3 - +5".
local ZIEL_MAX_FAKTOR = 1.3
local MOD_MAX_FAKTOR = 1.2
-- Davor steht die optionale Spalte "Technik" (vor Merkmale): mindestens so breit wie die Überschrift,
-- höchstens das Dreifache davon.
local TECHNIK_MAX_FAKTOR = 3
local MOD_KOPF = {raw = [[\raggedright\arraybackslash Modifikationen~/ \mbox{Varianten}]]} -- Umbruch nur hinter dem "/", "Varianten" nicht getrennt
local WIRKUNG_MIN = 3 -- cm; reicht der Platz nicht, werden zuerst Modifikationen, dann Merkmale schmaler
local DAUER_MAX_FAKTOR = 1.5
local SPALTE_RESERVE = 0.5 -- pt, kleine Reserve, damit der breiteste Eintrag sicher nicht umbricht
local mit_wirkung = false
local mit_mod = false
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
  {feld = "Dauer", kopf = "Dauer", mess = "zldauermess",
    min = function() return tex.dimen.zldauermin / cm end,
    max = function() return tex.dimen.zldauermin / cm * DAUER_MAX_FAKTOR end},
  {feld = "Kosten", kopf = "Kosten", mess = "zlkostenmess",
    min = function() return tex.dimen.zlkostenmin / cm end,
    max = function() return tex.dimen.zlkostenmax / cm end},
  {feld = "Wirkungsdauer", kopf = "WD", mess = "zlwdmess",
    min = function() return (tex.dimen.zlwdmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zldauermin / cm * DAUER_MAX_FAKTOR end},
  {feld = "Reichweite", kopf = "Reichw.", mess = "zlreichmess",
    min = function() return (tex.dimen.zlwdmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zldauermin / cm * DAUER_MAX_FAKTOR end},
  {feld = "Ziel", kopf = "Ziel", mess = "zlzielmess",
    min = function() return (tex.dimen.zlzielmin + SPALTE_RESERVE * 65536) / cm end,
    max = function() return tex.dimen.zlzielmax / cm * ZIEL_MAX_FAKTOR end},
}

local function irgendwo_belegt(feld)
  for _, z in ipairs(data.Magie.Zauber) do
    if z[feld] ~= nil and z[feld] ~= "" then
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

-- Zerlegt Name und Spezialisierungen eines Zaubers in die Textstücke, die jeweils in einer Zeile stehen
-- (Umbrüche durch leere Tabellen in den Spezialisierungen trennen die Stücke).
local function name_zeilen(z)
  local zeilen = {z.Name}
  local spez = z.Spezialisierungen
  if #spez > 0 then
    local j = 1
    if type(spez[j]) == "table" then
      zeilen[#zeilen + 1] = ""
      j = j + 1
    else
      zeilen[#zeilen] = zeilen[#zeilen] .. " "
    end
    zeilen[#zeilen] = zeilen[#zeilen] .. "("
    local first = true
    while j <= #spez do
      if first then first = false else zeilen[#zeilen] = zeilen[#zeilen] .. ", " end
      while type(spez[j]) == "table" do
        zeilen[#zeilen + 1] = ""
        j = j + 1
      end
      if j > #spez then break end
      zeilen[#zeilen] = zeilen[#zeilen] .. tostring(spez[j])
      j = j + 1
    end
    zeilen[#zeilen] = zeilen[#zeilen] .. ")"
  end
  return zeilen
end

local zelle_merkmale, zelle_modifikationen -- siehe unten

-- Misst in der Schrift der Tabelle die Breite des breitesten Namens (inklusive Spezialisierungen und
-- Hauszauber-Symbol, nur im Querformat) in \zlmess, die des breitesten Probe-Eintrags in \zlprobemess sowie
-- die Referenzbreiten der Probe "XX•XX•XX" (\zlprobemin) und "XX•XX•XX +Mod." (\zlprobemax) und die Breite
-- eines Punktes (\zlbul). Muss im Schriftkontext der Tabelle aufgerufen werden; die Ergebnisse stehen erst
-- nach dem Ende des \directlua-Aufrufs zur Verfügung.
function zauberliste.messen()
  tex.sprint([[\settowidth{\zlbul}{\textbullet}]])
  tex.sprint([[\settowidth{\zlprobemin}{XX\textbullet{}XX\textbullet{}XX}]])
  tex.sprint([[\settowidth{\zlprobemax}{XX\textbullet{}XX\textbullet{}XX +Mod.}\zlprobemess=0pt \zlmess=0pt ]])
  tex.sprint([[\settowidth{\zldauermin}{XX Aktionen}\settowidth{\zlkostenmin}{XX AsP}]])
  tex.sprint([[\settowidth{\zlkostenmax}{XX AsP / XX Aktionen}\zldauermess=0pt \zlkostenmess=0pt ]])
  tex.sprint([[\settowidth{\zlwdmin}{\scriptsize\dsaSH{}Reichw.}\zlwdmess=0pt \zlreichmess=0pt ]])
  tex.sprint([[\settowidth{\zlzielmin}{\scriptsize\dsaSH{}Ziel}\settowidth{\zlzielmax}{(Einzelobjekt)}\zlzielmess=0pt ]])
  tex.sprint([[\settowidth{\zlmodmin}{\scriptsize\dsaSH{}Modifikationen~/}]])
  tex.sprint([[\settowidth{\zlmodmax}{KL bei Vertraute/Reit/Haustiere +3 - +5}\zlmodmess=0pt ]])
  tex.sprint([[\settowidth{\zltechmin}{\scriptsize\dsaSH{}Technik}\zltechmess=0pt ]])
  tex.sprint([[\settowidth{\zlmerkmin}{\scriptsize\dsaSH{}Merkmale}\zlmerkmess=0pt ]])
  for _, z in ipairs(data.Magie.Zauber) do
    if ist_quer() then
      for _, sp in ipairs(ZUSATZ) do
        local wert = z[sp.feld]
        if wert ~= nil and wert ~= "" then
          tex.sprint([[\settowidth{\zlmesstmp}{]])
          tex.sprint(-2, wert)
          tex.sprint([[}\ifdim\zlmesstmp>\]] .. sp.mess .. [[ \]] .. sp.mess .. [[=\zlmesstmp\fi]])
        end
      end
    end
    if ist_quer() then
      if z.Technik ~= "" then
        tex.sprint([[\settowidth{\zlmesstmp}{]])
        tex.sprint(-2, z.Technik)
        tex.sprint([[}\ifdim\zlmesstmp>\zltechmess \zltechmess=\zlmesstmp\fi]])
      end
      for _, zeile in ipairs(z.Modifikationen) do
        tex.sprint([[\settowidth{\zlmesstmp}{]])
        tex.sprint(-2, zeile)
        tex.sprint([[}\ifdim\zlmesstmp>\zlmodmess \zlmodmess=\zlmesstmp\fi]])
      end
      tex.sprint([[\settowidth{\zlmesstmp}{]])
      zelle_merkmale(z)
      tex.sprint([[}\ifdim\zlmesstmp>\zlmerkmess \zlmerkmess=\zlmesstmp\fi]])
    end
    tex.sprint([[\settowidth{\zlmesstmp}{]])
    common.probe_zelle(z)
    tex.sprint([[}\ifdim\zlmesstmp>\zlprobemess \zlprobemess=\zlmesstmp\fi]])
    if ist_quer() then
      local zeilen = name_zeilen(z)
      for i, zeile in ipairs(zeilen) do
        tex.sprint([[\settowidth{\zlmesstmp}{]])
        tex.sprint(-2, zeile)
        if i == #zeilen and z.Hauszauber then
          tex.sprint([[ \faHome]])
        end
        tex.sprint([[}\ifdim\zlmesstmp>\zlmess \zlmess=\zlmesstmp\fi]])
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
  local probe_min = math.max(probe_alt, tex.dimen.zlprobemin / cm)
  local probe_max = math.max(probe_min, tex.dimen.zlprobemax / cm)
  local probe_gemessen = (tex.dimen.zlprobemess + PROBE_RESERVE * 65536) / cm
  local probe = math.max(probe_min, math.min(probe_max, probe_gemessen))
  local mehr = probe - probe_alt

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
    -- Breite, die Name und Merkmale sonst zusammen hätten, plus die der Wirkung, abzüglich der Spalten,
    -- die tatsächlich belegt werden; der Rest ist die Wirkung
    local gesamt = name + merkmale - WIRKUNG_PAD - mehr
    local gemessen = (tex.dimen.zlmess + NAME_RESERVE * 65536) / cm
    local neu = math.max(name * NAME_MIN_QUER, math.min(name * NAME_MAX_QUER, gemessen))
    name = neu
    local merk_max = merkmale * MERKMALE_ANTEIL_QUER
    local merk_min = (tex.dimen.zlmerkmin + SPALTE_RESERVE * 65536) / cm
    local merk_neu = math.max(merk_min, math.min(merk_max, (tex.dimen.zlmerkmess + SPALTE_RESERVE * 65536) / cm))
    merkmale = merk_neu
    gesamt = gesamt - neu - merk_neu
    local zusatz = ""
    for _, sp in ipairs(ZUSATZ) do
      if sp.aktiv then
        local gemessen_sp = (tex.dimen[sp.mess] + SPALTE_RESERVE * 65536) / cm
        local sp_min = sp.min()
        sp.breite = math.max(sp_min, math.min(math.max(sp_min, sp.max()), gemessen_sp))
        gesamt = gesamt - sp.breite - WIRKUNG_PAD
        zusatz = zusatz .. string.format([[x{%.5fcm}|]], sp.breite)
      end
    end
    -- linksbündige Spalten zwischen Wirkung und Merkmale: Modifikationen und Technik
    mit_mod = mod_belegt()
    mit_tech = irgendwo_belegt("Technik")
    local flex = {
      {aktiv = mit_mod, mess = "zlmodmess",
        min = (tex.dimen.zlmodmin + SPALTE_RESERVE * 65536) / cm,
        max = tex.dimen.zlmodmax / cm * MOD_MAX_FAKTOR},
      {aktiv = mit_tech, mess = "zltechmess",
        min = (tex.dimen.zltechmin + SPALTE_RESERVE * 65536) / cm,
        max = tex.dimen.zltechmin / cm * TECHNIK_MAX_FAKTOR},
    }
    local rest = gesamt
    for _, f in ipairs(flex) do
      if f.aktiv then
        f.breite = math.max(f.min, math.min(math.max(f.min, f.max), (tex.dimen[f.mess] + SPALTE_RESERVE * 65536) / cm))
        rest = rest - f.breite - WIRKUNG_PAD
      end
    end
    -- zu wenig Platz für die Wirkung: erst Modifikationen und Technik, dann Merkmale bis zur
    -- Überschriftenbreite verkleinern
    for _, f in ipairs(flex) do
      if f.aktiv and rest < WIRKUNG_MIN then
        local abzug = math.min(WIRKUNG_MIN - rest, f.breite - f.min)
        f.breite = f.breite - abzug
        rest = rest + abzug
      end
    end
    if rest < WIRKUNG_MIN then
      local abzug = math.min(WIRKUNG_MIN - rest, merkmale - merk_min)
      if abzug > 0 then
        merkmale = merkmale - abzug
        rest = rest + abzug
      end
    end
    wirkung = math.max(rest, 1)
    local modspalte = ""
    for _, f in ipairs(flex) do
      if f.aktiv then
        modspalte = modspalte .. string.format([[p{%.5fcm}|]], f.breite)
      end
    end
    modbreite = flex[1].aktiv and flex[1].breite or 0
    techbreite = flex[2].aktiv and flex[2].breite or 0
    spec = string.format([[%sp{%.5fcm}|x{%.5fcm}|x{0.65cm}|%sp{%.5fcm}|%sp{%.5fcm}|x{0.8cm}|x{0.6cm}|x{0.75cm}]],
      seitenspalte, name, probe, zusatz, wirkung, modspalte, merkmale)
  else
    name = name - mehr
    spec = string.format([[%sp{%.5fcm}|x{%.5fcm}|x{0.65cm}|x{0.6cm}|p{%.5fcm}|x{0.8cm}|x{0.75cm}]],
      seitenspalte, name, probe, merkmale)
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
  tex.sprint(-2, z.Name)
  if #z.Spezialisierungen > 0 then
    local j = 1
    if type(z.Spezialisierungen[j]) == "table" then
      tex.sprint([[\newline\hspace*{-4pt}]])
      j = j + 1
    else
      tex.sprint(" ")
    end
    tex.sprint("(")
    local first = true
    while j <= #z.Spezialisierungen do
      if first then first = false else tex.sprint(", ") end
      while type(z.Spezialisierungen[j]) == "table" do
        tex.sprint([[\newline]])
        j = j + 1
      end
      if j > #z.Spezialisierungen then break end
      tex.sprint(-2, z.Spezialisierungen[j])
      j = j + 1
    end
    tex.sprint(-2, ")")
  end
  if z.Hauszauber then
    tex.sprint([[\hfill\faHome]])
  end
end

function zelle_modifikationen(z)
  -- jeder Eintrag der Modifikationen ist eine eigene Zeile
  for j, zeile in ipairs(z.Modifikationen) do
    if j > 1 then
      tex.sprint([[\newline]])
    end
    tex.sprint(-2, zeile)
  end
end

local function zelle_wirkung(z)
  -- jeder Eintrag der Wirkung ist eine eigene Zeile
  for j, zeile in ipairs(z.Wirkung) do
    if j > 1 then
      tex.sprint([[\newline]])
    end
    tex.sprint(-2, zeile)
  end
end

function zelle_merkmale(z)
  local first = true
  for j, m in ipairs(z.Merkmale) do
    if first then
      first = false
    else
      tex.sprint(-2, ", ")
    end
    local mt = getmetatable(m)
    if mt.name == "Daemonisch" or mt.name == "Elementar" then
      tex.sprint(mt.name == "Daemonisch" and "Dämon" or "Element")
      if #m > 0 then
        tex.sprint(" (")
        local f = true
        for _, v in ipairs(m) do
          if f then f = false else tex.sprint(", ") end
          tex.sprint(-2, merkmale.kurz(v))
        end
        tex.sprint(")")
      end
    else
      tex.sprint(-2, merkmale.kurz(m))
    end
  end
end

-- Misst für jeden Zauber, wie viele Textzeilen seine mehrzeiligen Zellen (Name, Probe, Wirkung, Merkmale)
-- bei den aktuellen Spaltenbreiten belegen; die Zeile ist so hoch wie die höchste dieser Zellen.
-- Muss nach zauberliste.spalten() im Schriftkontext der Tabelle aufgerufen werden; die Ergebnisse stehen
-- erst nach dem Ende des \directlua-Aufrufs zur Verfügung.
function zauberliste.hoehen()
  zeilenhoehen = {}
  local function messen(i, breite, zentriert, zelle)
    tex.sprint(string.format([[\setbox\zlbox\vbox{\hsize=%.5fcm\parindent=0pt %s\noindent ]],
      breite, zentriert and [[\centering]] or ""))
    zelle()
    tex.sprint(string.format([[\par\directlua{zauberliste.hoehe_setzen(%d,\the\prevgraf)}}]], i))
  end
  for i, z in ipairs(data.Magie.Zauber) do
    messen(i, breiten.name, false, function() zelle_name(z) end)
    messen(i, breiten.probe, true, function() common.probe_zelle(z) end)
    messen(i, breiten.merkmale, false, function() zelle_merkmale(z) end)
    if mit_wirkung then
      messen(i, breiten.wirkung, false, function() zelle_wirkung(z) end)
      if mit_mod then messen(i, breiten.mod, false, function() zelle_modifikationen(z) end) end
      if mit_tech then messen(i, breiten.tech, false, function() tex.sprint(-2, z.Technik) end) end
      for _, sp in ipairs(ZUSATZ) do
        if sp.aktiv then messen(i, sp.breite, true, function() tex.sprint(-2, z[sp.feld]) end) end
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
  local pro_seite = zeilen_pro_seite()
  local seiten = {}
  local aktuell
  for i, _ in ipairs(data.Magie.Zauber) do
    local h = zeilenhoehen[i] or 1
    if aktuell == nil or aktuell.hoehe + h > pro_seite then
      aktuell = {erste = i, letzte = i - 1, hoehe = 0}
      seiten[#seiten + 1] = aktuell
    end
    aktuell.letzte = i
    aktuell.hoehe = aktuell.hoehe + h
  end
  return seiten
end

-- Gibt die Zeilen der Seite `seite` (ab 1) aus.
function zauberliste.seite_nr(seite)
  local s = seitenaufteilung()[seite] or {erste = 1, letzte = 0, hoehe = 0}
  zauberliste.seite(s.erste, s.letzte, zeilen_pro_seite() - s.hoehe)
end

-- Erzeugt die Seite nach `seite`, falls es eine gibt. Die Aufteilung hängt von den gemessenen Zeilenhöhen ab,
-- die erst im Schriftkontext der Tabelle bekannt sind; daher werden die Seiten nacheinander erzeugt.
function zauberliste.weiter(seite)
  if #seitenaufteilung() > seite then
    tex.print(string.format([[\Zauberliste{%d}]], seite + 1))
  end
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

local function zauberzeile(z)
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
        tex.sprint(-2, z[sp.feld])
        tex.sprint("&")
      end
    end
    zelle_wirkung(z)
    tex.sprint("&")
    if mit_mod then
      zelle_modifikationen(z)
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
    zauberzeile(zauber[i])
  end
  for i=1,leer do
    trenner()
    leere_zeile()
  end
end

-- Erzeugt die erste Seite; weitere folgen über zauberliste.weiter.
function zauberliste.render()
  tex.print([[\Zauberliste{1}]])
  tex.print("")
end

function zauberliste.quer()
  return ist_quer()
end

return zauberliste