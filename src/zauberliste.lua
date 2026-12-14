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

local function ist_quer()
  -- current_page ist für Seiten ohne Parameter (void) nicht gesetzt, daher der Seitentyp separat
  return common.current_kind == "ZauberlisteQuer"
end

local function zeilen_pro_seite()
  return ist_quer() and ZEILEN_QUER or ZEILEN_HOCH
end

-- Setzt die Längen \zlextra (Mehrbreite gegenüber dem Hochformat), \zlnamew und \zlmerkw.
-- Die Mehrbreite im Querformat geht je zur Hälfte an die Spalten Name und Merkmale.
function zauberliste.spalten(linewidth_sp)
  local extra_sp = linewidth_sp - tex.sp(BREITE_HOCH .. "cm")
  local extra = extra_sp / tex.sp("1cm")
  tex.sprint(string.format([[\global\zlextra=%dsp\global\zlnamew=%.5fcm\global\zlmerkw=%.5fcm]],
    extra_sp, NAME_HOCH + extra / 2, MERKMALE_HOCH + extra / 2))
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
      for j=1,9 do
        tex.sprint("&")
      end
    else
      tex.sprint(-2, z.Seite)
      tex.sprint("&")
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