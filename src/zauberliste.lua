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

-- Setzt die Längen \zlextra (Mehrbreite gegenüber dem Hochformat), \zlnamew und \zlmerkw sowie
-- die Spaltendefinition \zlcols.
-- Die Mehrbreite im Querformat geht je zur Hälfte an die Spalten Name und Merkmale.
-- Entfällt die Spalte "Seite", bekommt der Name ihre Breite.
function zauberliste.spalten(linewidth_sp)
  mit_seite = irgendwo_seite()
  local extra_sp = linewidth_sp - tex.sp(BREITE_HOCH .. "cm")
  local extra = extra_sp / tex.sp("1cm")
  local name = NAME_HOCH + extra / 2
  local seitenspalte = [[y{]] .. SEITE_BREITE .. [[cm}|]]
  if not mit_seite then
    name = name + SEITE_BREITE + SEITE_PAD
    seitenspalte = ""
  end
  tex.sprint(string.format([[\global\zlextra=%dsp\global\zlnamew=%.5fcm\global\zlmerkw=%.5fcm]],
    extra_sp, name, MERKMALE_HOCH + extra / 2 - UEBERSTAND))
  tex.sprint([[\gdef\zlcols{]] .. seitenspalte
    .. [[p{\zlnamew}|x{0.55cm}@{\dotsep}x{0.55cm}@{\dotsep}x{0.55cm}|y{0.65cm}|x{0.6cm}|p{\zlmerkw}|x{0.8cm}|x{0.55cm}}]])
end

-- Gibt die Kopfzeile der Tabelle aus (nach spalten).
function zauberliste.kopf()
  local spalten = {}
  if mit_seite then
    spalten[#spalten + 1] = {1, "c|", "Seite"}
  end
  for _, v in ipairs({"Name", {3, "c|", "Probe"}, {1, "c|", "ZfW"}, "Komp", "Merkmale", "Rep", "Lern"}) do
    spalten[#spalten + 1] = v
  end
  common.header_row("scriptsize", "dsaSH", table.unpack(spalten))
end

-- Gibt die Zeilen der Seite `seite` (ab 1) aus.
function zauberliste.seite_nr(seite)
  local n = zeilen_pro_seite()
  zauberliste.seite((seite - 1) * n + 1, n)
end

function zauberliste.seite(start, n)
  n = n or ZEILEN_HOCH
  local zauber = data.Magie.Zauber
  for i=start,start+n-1 do
    local z = zauber[i]
    if z == nil then
      for j=1,(mit_seite and 9 or 8) do
        tex.sprint("&")
      end
    else
      if mit_seite then
        tex.sprint(-2, z.Seite)
        tex.sprint("&")
      end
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
      tex.sprint("&")
      for j=3,7 do
        tex.sprint(-2, z[j])
        tex.sprint("&")
      end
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
      tex.sprint("&")
      tex.sprint(-2, z.Repraesentation)
      tex.sprint("&")
      tex.sprint(-2, data:lernschwierigkeit(z))
    end
    if i ~= start+n-1 then
      tex.sprint([[\\ \hline]])
    end
  end
end

function zauberliste.render()
  local n = zeilen_pro_seite()
  local num = 1
  repeat
    tex.print(string.format([[\Zauberliste{%d}]], (num-1)/n + 1))
    tex.print("")
    num = num + n
  until num > #data.Magie.Zauber
end

function zauberliste.quer()
  return ist_quer()
end

return zauberliste