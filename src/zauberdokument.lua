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

-- Ritualtabelle: Spaltenbreiten und optionale Spalte "Wirkungsdauer".
local RIT_DAUER = 2.0      -- cm, Breite der Dauer-Spalte ohne Wirkungsdauer
local RIT_NAME_WIRKUNG = 11.9  -- cm, Gesamtbreite von Name + Wirkung ohne Wirkungsdauer (Hochformat)
local RIT_BREITE_HOCH = 18.4   -- cm, Breite des Tabelleninhalts im Hochformat; Mehrbreite geht an die Wirkung
local RIT_NAME_MAX = 4.0   -- cm, Maximalbreite der Namensspalte

local ritual_mit_wirkungsdauer = false

local function nicht_leer(s)
  return type(s) == "string" and s:match("%S") ~= nil
end

-- Das Feld Wirkungsdauer steht hinten (Index 9), damit bestehende positionale Einträge gültig bleiben.
local RIT_WIRKUNGSDAUER = 9

-- Setzt die Spaltendefinition \ritualcols und die Längen \ritualnamew (Name) und
-- \ritualwirkw (Wirkung / Anmerkung). Der Name ist so breit wie der längste angezeigte
-- Name (höchstens RIT_NAME_MAX). Gibt es mindestens ein angezeigtes Ritual mit Wirkungsdauer,
-- erscheint eine zweite Dauer-Spalte; beide Dauer-Spalten sind 2/3 der normalen Breite,
-- die fehlende Breite wird der Wirkung abgezogen. Muss im Schriftkontext der Tabelle
-- aufgerufen werden.
function zauberdokument.ritual_spalten(num_rows, linewidth_sp)
  local rituale = data.Magie.Rituale
  local anzahl = math.min(num_rows, #rituale)

  ritual_mit_wirkungsdauer = false
  for i = 1, anzahl do
    if nicht_leer(rituale[i][RIT_WIRKUNGSDAUER]) then
      ritual_mit_wirkungsdauer = true
      break
    end
  end

  tex.sprint([[\settowidth{\ritualnamew}{\scriptsize\textbf{Ritualname}}]])
  for i = 1, anzahl do
    tex.sprint([[\settowidth{\rituallen}{]])
    tex.sprint(-2, rituale[i][1])
    tex.sprint([[}\ifdim\rituallen>\ritualnamew\ritualnamew=\rituallen\fi]])
  end
  -- kleine Reserve, damit der längste Name sicher nicht umbricht
  tex.sprint(string.format(
    [[\addtolength{\ritualnamew}{0.5pt}\ifdim\ritualnamew>%.5fcm\ritualnamew=%.5fcm\fi]],
    RIT_NAME_MAX, RIT_NAME_MAX))

  -- Im Querformat ist die Box breiter; die zusätzliche Breite bekommt die Wirkung.
  local extra = (linewidth_sp - tex.sp(RIT_BREITE_HOCH .. "cm")) / tex.sp("1cm")
  local name_wirkung = RIT_NAME_WIRKUNG + extra

  local dauer, total, dauerspalten, wdkopf
  if ritual_mit_wirkungsdauer then
    dauer = RIT_DAUER * 2 / 3
    total = name_wirkung - (2 * dauer - RIT_DAUER)
    dauerspalten = [[|x{\ritualdauerw}]]
    wdkopf = [[\scriptsize\textbf{WD} &]]
  else
    dauer = RIT_DAUER
    total = name_wirkung
    dauerspalten = ""
    wdkopf = ""
  end
  tex.sprint(string.format([[\ritualdauerw=%.5fcm\ritualwirkw=\dimexpr %.5fcm-\ritualnamew\relax]], dauer, total))
  tex.sprint([[\def\ritualcols{p{\ritualnamew}|x{0.55cm}@{\dotsep}x{0.55cm}@{\dotsep}x{0.55cm}|x{\ritualdauerw}]]
    .. dauerspalten .. [[|x{2cm}|p{\ritualwirkw}}]])
  tex.sprint([[\def\ritualwdkopf{]] .. wdkopf .. [[}]])
end

-- Gibt die Zeilen der Ritualtabelle aus (nach ritual_spalten).
function zauberdokument.ritual_zeilen(num_rows)
  local zeilen = {}
  for i, r in ipairs(data.Magie.Rituale) do
    if ritual_mit_wirkungsdauer then
      zeilen[i] = {r[1], r[2], r[3], r[4], r[5], r[RIT_WIRKUNGSDAUER], r[6], r[7]}
    else
      zeilen[i] = {r[1], r[2], r[3], r[4], r[5], r[6], r[7]}
    end
  end
  common.inner_rows(zeilen, ritual_mit_wirkungsdauer and 8 or 7, num_rows)
end

return zauberdokument
