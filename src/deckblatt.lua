local data = require("data")
local common = require("common")

-- Deckblatt: Name, Profession, Herkunft und Bild des Helden.
local deckblatt = {}

local ERLAUBTE_ENDUNGEN = {jpg = true, jpeg = true, png = true}

local function warnung(text)
  texio.write_nl("term and log", "[Deckblatt] Warnung: " .. text)
end

local function ist_absolut(pfad)
  return pfad:find("^/") ~= nil
end

local function verzeichnis(pfad)
  local i = pfad:find("/[^/]*$")
  if i == nil then return "." end
  if i == 1 then return "/" end
  return pfad:sub(1, i - 1)
end

local function existiert(pfad)
  local f = io.open(pfad, "rb")
  if f == nil then return false end
  f:close()
  return true
end

local gewaehlt, geprueft = nil, false

-- Pfad des Bildes oder nil, wenn es keines gibt. Ein Bild, das auf der Kommandozeile oder im Webinterface
-- angegeben wurde (Umgebungsvariable DSA_BILD), hat Vorrang vor Held.Bild (relativ zur Heldendatei).
-- Ein fehlendes oder nicht unterstütztes Bild führt nur zu einer Warnung; das Deckblatt entsteht dann ohne Bild.
function deckblatt.bildpfad()
  if geprueft then return gewaehlt end
  geprueft = true
  local pfad, quelle
  local aufruf = os.getenv("DSA_BILD")
  if aufruf ~= nil and aufruf ~= "" then
    pfad, quelle = aufruf, "angegebene Bild"
  elseif data.Held.Bild ~= "" then
    local bild = data.Held.Bild
    if ist_absolut(bild) then
      pfad = bild
    else
      pfad = verzeichnis(data.heldendatei or ".") .. "/" .. bild
    end
    quelle = "in Held.Bild angegebene Bild"
  else
    return nil
  end
  local ende = pfad:match("%.([^./]+)$")
  if ende == nil or not ERLAUBTE_ENDUNGEN[ende:lower()] then
    warnung("das " .. quelle .. " '" .. pfad .. "' hat kein unterstütztes Format (JPG oder PNG). Das Deckblatt wird ohne Bild erzeugt.")
  elseif not existiert(pfad) then
    warnung("das " .. quelle .. " '" .. pfad .. "' wurde nicht gefunden. Das Deckblatt wird ohne Bild erzeugt.")
  else
    gewaehlt = pfad
  end
  return gewaehlt
end

-- Name des Helden, groß; zu lange Namen werden auf die Textbreite verkleinert
function deckblatt.name()
  local name = data.Held.Name
  if name == "" then return end
  tex.sprint([[\sbox{\dsadeckbox}{\fontsize{38}{44}\selectfont\mansontt\bfseries\shadowtext{]])
  tex.sprint(-2, name)
  tex.sprint([[}}\ifdim\wd\dsadeckbox>\textwidth\resizebox{\textwidth}{!}{\usebox{\dsadeckbox}}\else\usebox{\dsadeckbox}\fi\par]])
end

-- Profession, jeder Eintrag in einer eigenen Zeile; die erste Zeile ist größer
function deckblatt.profession()
  for i, zeile in ipairs(data.Held.Profession) do
    if i == 1 then
      tex.sprint([[\vspace{1.2cm}{\fontsize{22}{26}\selectfont\mansontt\bfseries ]])
    else
      tex.sprint([[\vspace{.2cm}{\fontsize{15}{19}\selectfont\mansontt\bfseries ]])
    end
    tex.sprint(-2, zeile)
    tex.sprint([[\par}]])
  end
end

function deckblatt.herkunft()
  local herkunft = data.Held.Herkunft
  if herkunft == "" then return end
  tex.sprint([[\vspace{.9cm}{\fontsize{14}{18}\selectfont\mansontt\bfseries ]])
  tex.sprint(-2, "aus " .. herkunft)
  tex.sprint([[\par}]])
end

-- Bild im schwarzen Rahmen der Bögen; so groß wie möglich bei erhaltenem Seitenverhältnis
function deckblatt.bild()
  local pfad = deckblatt.bildpfad()
  if pfad == nil then return end
  tex.sprint([[\vspace{1.2cm}]])
  -- verfügbare Höhe: Seite abzüglich Rand oben (1,8 cm), Kopfblock, Abstand (1,2 cm), Rahmen und Rand unten (1,2 cm)
  tex.sprint([[\setlength{\dsadeckhoehe}{\dimexpr\textheight-1.8cm-\ht\dsadeckkopf-\dp\dsadeckkopf-1.2cm-2\fboxsep-1.2cm\relax}]])
  tex.sprint([[\sbox{\dsadeckbox}{\includegraphics[keepaspectratio,width=\dimexpr\textwidth-2\fboxsep\relax,height=\dsadeckhoehe]{{]])
  tex.sprint(-2, pfad)
  tex.sprint([[}}}]])
  tex.sprint([[\setlength{\dsadeckbreite}{\dimexpr\wd\dsadeckbox+2\fboxsep\relax}]])
  tex.sprint([[\begingroup\centering\begin{dsaSheetBox}[\dsadeckbreite]\leavevmode\usebox{\dsadeckbox}\par\vspace{.34\fboxsep}\end{dsaSheetBox}\par\endgroup]])
end

return deckblatt
