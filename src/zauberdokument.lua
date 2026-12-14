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

local ritual_mit_wirkungsdauer = false
local ritual_mit_reichweite = false
local ritual_mit_technik = false

local function nicht_leer(s)
  return type(s) == "string" and s:match("%S") ~= nil
end

local function irgendwo_belegt(rituale, anzahl, index)
  for i = 1, anzahl do
    if nicht_leer(rituale[i][index]) then
      return true
    end
  end
  return false
end

-- Misst die natürliche Breite der Spalte mit Kopfzelle `kopf` und Werten aus Feld `index`
-- der angezeigten Rituale und legt sie in der TeX-Länge `laenge` ab (höchstens max_cm,
-- plus kleine Reserve, damit der längste Eintrag sicher nicht umbricht).
local function spaltenbreite_messen(laenge, kopf, rituale, anzahl, index, max_cm)
  tex.sprint([[\settowidth{]] .. laenge .. [[}{\scriptsize\textbf{]] .. kopf .. [[}}]])
  for i = 1, anzahl do
    local v = rituale[i][index]
    if type(v) == "string" and v ~= "" then
      tex.sprint([[\settowidth{\rituallen}{]])
      tex.sprint(-2, v)
      tex.sprint([[}\ifdim\rituallen>]] .. laenge .. [[ ]] .. laenge .. [[=\rituallen\fi]])
    end
  end
  tex.sprint(string.format(
    [[\addtolength{%s}{0.5pt}\ifdim%s>%.5fcm %s=%.5fcm\fi]], laenge, laenge, max_cm, laenge, max_cm))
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

  spaltenbreite_messen([[\ritualnamew]], "Ritualname", rituale, anzahl, 1, RIT_NAME_MAX)
  if ritual_mit_technik then
    spaltenbreite_messen([[\ritualtechw]], "Technik", rituale, anzahl, RIT_TECHNIK, RIT_TECHNIK_MAX)
  end

  -- Im Querformat ist die Box breiter; die zusätzliche Breite bekommt die Wirkung.
  local extra = (linewidth_sp - tex.sp(RIT_BREITE_HOCH .. "cm")) / tex.sp("1cm")
  local total = RIT_NAME_WIRKUNG + extra - RIT_UEBERSTAND  -- cm für Name + Wirkung (+ Technik)

  local dauer = RIT_DAUER
  local dauerspalten, wdkopf, reichspalte, reichkopf, techspalte, techkopf = "", "", "", "", "", ""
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

  -- Breite der Wirkung = übrige Breite - Name (- Technik)
  if ritual_mit_technik then
    tex.sprint(string.format([[\ritualwirkw=\dimexpr %.5fcm-\ritualnamew-\ritualtechw-%.5fcm\relax]], total, RIT_SPALTE_PAD))
    techspalte = [[|p{\ritualtechw}]]
    techkopf = [[& \scriptsize\textbf{Technik}]]
  else
    tex.sprint(string.format([[\ritualwirkw=\dimexpr %.5fcm-\ritualnamew\relax]], total))
  end

  tex.sprint([[\def\ritualcols{p{\ritualnamew}|x{0.55cm}@{\dotsep}x{0.55cm}@{\dotsep}x{0.55cm}|x{\ritualdauerw}]]
    .. dauerspalten .. [[|x{2cm}]] .. reichspalte .. [[|p{\ritualwirkw}]] .. techspalte .. "}")
  tex.sprint([[\def\ritualwdkopf{]] .. wdkopf .. [[}\def\ritualreichkopf{]] .. reichkopf
    .. [[}\def\ritualtechkopf{]] .. techkopf .. [[}]])
end

-- Gibt die Zeilen der Ritualtabelle aus (nach ritual_spalten).
function zauberdokument.ritual_zeilen(num_rows)
  local anzahl_spalten = 7
  if ritual_mit_wirkungsdauer then anzahl_spalten = anzahl_spalten + 1 end
  if ritual_mit_reichweite then anzahl_spalten = anzahl_spalten + 1 end
  if ritual_mit_technik then anzahl_spalten = anzahl_spalten + 1 end

  local zeilen = {}
  for i, r in ipairs(data.Magie.Rituale) do
    -- Reihenfolge: Name, Proben, Dauer, [WD], Kosten, [Reichweite], Wirkung, [Technik]
    local z = {r[1], r[2], r[3], r[4], r[5]}
    local n = 5
    local function add(v) n = n + 1; z[n] = v end
    if ritual_mit_wirkungsdauer then add(r[RIT_WIRKUNGSDAUER]) end
    add(r[6])
    if ritual_mit_reichweite then add(r[RIT_REICHWEITE]) end
    add(r[7])
    if ritual_mit_technik then add(r[RIT_TECHNIK]) end
    zeilen[i] = z
  end
  common.inner_rows(zeilen, anzahl_spalten, num_rows)
end

return zauberdokument
