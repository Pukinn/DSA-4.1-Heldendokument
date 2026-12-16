require("stdext")
local data = require("data")
local schema = require("schema")

local common = {}

function common.p(fstr, ...)
  tex.sprint(string.format(string.gsub(fstr, "\n", ""), unpack({...})))
end

-- Probe eines Zaubers oder Rituals: bis zu drei Eigenschaften und ein optionaler Zusatz (z.B. "+MR").
-- Liefert die Liste der Eigenschaften und den Zusatz (String, "" wenn keiner). Ist das Feld Probe angegeben,
-- gilt jeder String darin, der keine Eigenschaft ist, als Zusatz. Sonst werden Probe1 bis Probe3 benutzt.
local eigenschaften = {MU = true, KL = true, IN = true, CH = true, FF = true, GE = true, KO = true, KK = true, ["**"] = true}
function common.probe(x)
  local attrs, zusatz = {}, {}
  local probe = x.Probe
  if #probe > 0 then
    for _, s in ipairs(probe) do
      if eigenschaften[s] then
        attrs[#attrs + 1] = s
      else
        zusatz[#zusatz + 1] = s
      end
    end
  else
    for i = 1, 3 do
      local s = x["Probe" .. i]
      if s ~= nil and s ~= "" then
        attrs[#attrs + 1] = s
      end
    end
  end
  return attrs, table.concat(zusatz, " ")
end

-- Gibt den Inhalt einer Probe-Zelle aus: die Eigenschaften mit Punkten dazwischen (nur zwischen
-- tatsächlich vorhandenen Eigenschaften), dahinter getrennt durch ein Leerzeichen der Zusatz.
function common.probe_zelle(x)
  local attrs, zusatz = common.probe(x)
  for i, a in ipairs(attrs) do
    if i > 1 then
      tex.sprint([[\textbullet{}]])
    end
    tex.sprint(-2, a)
  end
  if zusatz ~= "" then
    if #attrs > 0 then
      tex.sprint(" ")
    end
    tex.sprint(-2, zusatz)
  end
end

function common.row(output_funcs, ...)
  for i, s in ipairs({...}) do
    if i ~= 1 then
      tex.print([[& ]])
    end
    if output_funcs ~= nil and output_funcs[i] ~= nil then
      output_funcs[i](s)
    else
      tex.sprint(-2, s)
    end
  end
end

-- Zerlegt einen Wert, der ein String oder eine Liste von Strings sein kann (Typ Zeilentext), in eine Liste
-- von Zeilen. Ein leerer String ergibt eine leere Liste.
function common.zeilen(wert)
  local zeilen = {}
  if type(wert) == "string" then
    if wert ~= "" then
      zeilen[1] = wert
    end
  elseif wert ~= nil then
    for _, v in ipairs(wert) do
      zeilen[#zeilen + 1] = tostring(v)
    end
  end
  return zeilen
end

-- Gibt true zurück, wenn der Wert (String oder Liste von Strings) mindestens eine nicht leere Zeile enthält.
function common.zeilen_belegt(wert)
  for _, zeile in ipairs(common.zeilen(wert)) do
    if zeile:match("%S") then
      return true
    end
  end
  return false
end

-- Setzt einen String oder eine Liste von Strings; jeder Eintrag der Liste bildet eine eigene Zeile.
function common.zeilen_setzen(wert)
  for j, zeile in ipairs(common.zeilen(wert)) do
    if j > 1 then
      tex.sprint([[\newline ]])
    end
    tex.sprint(-2, zeile)
  end
end

-- Zeichnet das Hintergrundkästchen einer Marke (siehe \\zltag in dsa.cls): abgerundetes Rechteck der Breite `wd`,
-- Höhe `ht` und Tiefe `dp` (in sp), relativ zur aktuellen Position (Grundlinie links).
--   fuellung  Füllfarbe als Text: ein Grauwert (0 = schwarz, 1 = weiß) oder drei RGB-Werte, z.B. "0.8" oder "0.8 0.9 1"
--   rand      Grauwert des Randes oder -1 für keinen Rand
--   randbreite Linienstärke des Randes in pt
--   radius    Eckenradius in pt (wird auf die halbe Höhe begrenzt)
--   einzug    Abstand des Kästchens zur Zeilenhöhe oben und unten in pt
function common.marke(wd, ht, dp, fuellung, rand, randbreite, radius, einzug)
  local bp = 65781.76
  local d = rand >= 0 and randbreite / 2 or 0
  local x0, x1 = d, wd / bp - d
  local y0, y1 = -dp / bp + einzug + d, ht / bp - einzug - d
  local r = math.max(0, math.min(radius, (y1 - y0) / 2, (x1 - x0) / 2))
  local k = r * 0.5523
  local function f(x) return string.format("%.3f", x) end
  local function pt(x, y) return f(x) .. " " .. f(y) end
  local pfad = {
    pt(x0 + r, y0) .. " m",
    pt(x1 - r, y0) .. " l",
    pt(x1 - r + k, y0) .. " " .. pt(x1, y0 + r - k) .. " " .. pt(x1, y0 + r) .. " c",
    pt(x1, y1 - r) .. " l",
    pt(x1, y1 - r + k) .. " " .. pt(x1 - r + k, y1) .. " " .. pt(x1 - r, y1) .. " c",
    pt(x0 + r, y1) .. " l",
    pt(x0 + r - k, y1) .. " " .. pt(x0, y1 - r + k) .. " " .. pt(x0, y1 - r) .. " c",
    pt(x0, y0 + r) .. " l",
    pt(x0, y0 + r - k) .. " " .. pt(x0 + r - k, y0) .. " " .. pt(x0 + r, y0) .. " c",
    "h",
  }
  local _, leerzeichen = fuellung:gsub("%s+", " ")
  local farben = fuellung .. (leerzeichen >= 2 and " rg " or " g ")
  local op = "f"
  if rand >= 0 then
    farben = farben .. tostring(rand) .. " G " .. f(randbreite) .. " w "
    op = "B"
  end
  tex.sprint(string.format("\\pdfextension literal{q %s%s %s Q}", farben, table.concat(pfad, " "), op))
end

-- Misst den Inhalt, den inhalt() ausgibt, und setzt die TeX-Länge `laenge` (Name mit Backslash, z.B. "\\zlmodmess")
-- auf dessen Breite, falls der Inhalt breiter ist. Muss im Schriftkontext der Tabelle aufgerufen werden;
-- das Ergebnis steht erst nach dem Ende des \directlua-Aufrufs zur Verfügung.
function common.breite_max(laenge, inhalt)
  tex.sprint([[\settowidth{\zlmesstmp}{]])
  inhalt()
  tex.sprint([[}\ifdim\zlmesstmp>]] .. laenge .. [[ ]] .. laenge .. [[=\zlmesstmp\fi]])
end

-- Wie breite_max für einen einfachen Text.
function common.text_breite_max(laenge, text)
  common.breite_max(laenge, function() tex.sprint(-2, text) end)
end

-- Misst, wie viele Textzeilen der von zelle() ausgegebene Inhalt in einer Spalte der Breite `breite`
-- (TeX-Länge als String, z.B. "3cm" oder "\\ritualnamew") belegt, und ruft danach
-- <setter>(index, zeilen) auf (setter ist der Name einer Lua-Funktion als String).
-- `vorspann` ist optionaler TeX-Code vor dem Absatz (z.B. Trennungen verbieten).
-- Die Ergebnisse stehen erst nach dem Ende des \directlua-Aufrufs zur Verfügung.
function common.zeilen_messen(breite, zentriert, zelle, setter, index, vorspann)
  tex.sprint(string.format([[\setbox\zlbox\vbox{\hsize=%s\parindent=0pt %s%s\noindent ]],
    breite, zentriert and [[\centering]] or "", vorspann or ""))
  zelle()
  tex.sprint(string.format([[\par\directlua{%s(%d,\the\prevgraf)}}]], setter, index))
end

-- Zerlegt einen Namen mit Spezialisierungen in die Textstücke, die jeweils in einer Zeile stehen.
-- Leere Einträge ({}) in der Liste der Spezialisierungen erzwingen einen Zeilenumbruch; ist der erste
-- Eintrag {}, wird direkt nach dem Namen umgebrochen (zweiter Rückgabewert true).
function common.spezialisierungen_zeilen(name, spez)
  local zeilen = {name}
  local direkt = false
  if #spez > 0 then
    local j = 1
    if type(spez[j]) == "table" then
      direkt = true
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
  return zeilen, direkt
end

-- Gibt den Namen mit seinen Spezialisierungen in Klammern aus.
function common.name_mit_spezialisierungen(name, spez)
  local zeilen, direkt = common.spezialisierungen_zeilen(name, spez)
  for k, zeile in ipairs(zeilen) do
    if k > 1 then
      tex.sprint([[\newline]])
      if k == 2 and direkt then
        tex.sprint([[\hspace*{-4pt}]])
      end
    end
    tex.sprint(-2, zeile)
  end
end

-- Kurzschreibweise der Merkmale (Spalte "Merkmale" auf Zauberliste und Zauberdokument).
local merkmal_kurz = {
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

-- Ein leerer Eintrag {} in einer Merkmalliste ist ein Zeilenumbruch.
local function ist_umbruch(m)
  return type(m) == "table" and getmetatable(m) == nil
end
common.merkmal_ist_umbruch = ist_umbruch

-- Gibt true zurück, wenn die Merkmalliste mindestens ein Merkmal enthält (Zeilenumbrüche zählen nicht).
function common.merkmale_belegt(liste)
  for _, m in ipairs(liste) do
    if not ist_umbruch(m) then
      return true
    end
  end
  return false
end

-- Zerlegt eine Merkmalliste in die Textzeilen, wie sie gesetzt werden: die Merkmale sind durch Kommas
-- getrennt, jeder Eintrag {} beginnt eine neue Zeile (das Komma bleibt am Ende der vorigen Zeile).
function common.merkmale_zeilen(liste)
  local zeilen = {""}
  local erstes = true
  local umbrueche = 0
  for _, m in ipairs(liste) do
    if ist_umbruch(m) then
      umbrueche = umbrueche + 1
    else
      if not erstes then
        zeilen[#zeilen] = zeilen[#zeilen] .. ", "
      end
      for _ = 1, umbrueche do
        zeilen[#zeilen + 1] = ""
      end
      umbrueche = 0
      erstes = false
      local mt = getmetatable(m)
      local text
      if mt ~= nil and (mt.name == "Daemonisch" or mt.name == "Elementar") then
        text = mt.name == "Daemonisch" and "Dämon" or "Element"
        if #m > 0 then
          local namen = {}
          for _, v in ipairs(m) do
            namen[#namen + 1] = merkmal_kurz[v] or v
          end
          text = text .. " (" .. table.concat(namen, ", ") .. ")"
        end
      else
        text = merkmal_kurz[m] or m
      end
      zeilen[#zeilen] = zeilen[#zeilen] .. text
    end
  end
  return zeilen
end

-- Gibt eine Merkmalliste aus (Zeilen mit \newline getrennt).
function common.merkmale_setzen(liste)
  for j, zeile in ipairs(common.merkmale_zeilen(liste)) do
    if j > 1 then
      tex.sprint([[\newline ]])
    end
    tex.sprint(-2, zeile)
  end
end

function common.fixed_length_row(l, prepend_empty)
  return function(output_funcs, v)
    desired_num = prepend_empty and l - 1 or l
    -- Leere optionale Werte sind nil; Lücken müssen mit "" gefüllt werden,
    -- sonst gehen nachfolgende Spalten verloren.
    local values = {}
    for i=1,desired_num do
      local item = v[i]
      if item == nil then item = "" end
      values[i] = item
    end
    if prepend_empty then
      common.row(output_funcs, "", unpack(values))
    else
      common.row(output_funcs, unpack(values))
    end
  end
end

function common.header_row(height, font, ...)
  tex.sprint(string.format([[\setarstrut{\%s}]], height, height))
  for i, v in ipairs({...}) do
    if i ~= 1 then
      tex.sprint("&")
    end

    local raw = type(v) == "table" and v.raw
    if raw then
      -- Eintrag {raw = "<TeX-Code>"}: wird unverändert gesetzt
      content = v.raw
    elseif type(v) == "table" then
      tex.sprint(string.format([[\multicolumn{%s}{%s}{]], v[1], v[2]))
      content = v[3]
    else
      content = v
    end
    tex.sprint("\\" .. font .. "{}")
    if raw then
      tex.sprint(content)
    else
      tex.sprint(-2, content)
    end
    if type(v) == "table" and not raw then
      tex.sprint("}")
    end
  end
  tex.sprint([[\\ \restorearstrut]])
end

local function pad_value(t, i)
  tex.sprint([[\parbox[c][1.67em]{\textwidth-\tabcolsep}{\normalfont ]])
  if i <= #t then
    tex.sprint(-2, t[i])
  end
  tex.sprint[[}]]
end

function common.padded_values(t, max_items, name)
  local items = {unpack(t, 1, max_items)}
  if #items + #t.Magisch <= max_items then
    for i,v in ipairs(t.Magisch) do
      table.insert(items, v)
    end
  end
  for i=1,max_items do
    if i ~= 1 then
      tex.sprint([[\\ \hline]])
    end
    pad_value(items, i)
  end
end

function common.inner_rows(v, num_items, num_rows, output_funcs)
  if num_rows == nil then
    num_rows = #v
  end
  if num_rows > 0 then
    local my_row = num_items > 1 and common.fixed_length_row(num_items, false) or common.row
    for i=1,num_rows do
      if i > #v then
        for j=2,num_items do
          tex.sprint("&")
        end
      else
        my_row(output_funcs, v[i])
      end
      if i ~= num_rows then
        tex.sprint([[\\ \hline\relax]])
      end
    end
  end
end

function common.segnungen(items)
  local first = true
  for _, s in ipairs(items) do
    if getmetatable(s).name == "Segnung" then
      if first then
        first = false
      else
        tex.sprint(-2, ", ")
      end
      tex.sprint(-2, s.Name)
      if s.Seite ~= "" then
        tex.sprint([[ {\tiny ]])
        tex.sprint(-2, tostring(s.Seite))
        tex.sprint("}")
      end
    end
  end
end

local grad_disp = {"0", "I", "II", "III", "IV", "V", "VI"}

function common.liturgien(items, num_rows)
  local actual_rows = 0
  for _, l in ipairs(items) do
    if getmetatable(l).name == "Liturgie" then
      actual_rows = actual_rows + 1
    end
  end

  local printed = 0
  for _, l in ipairs(items) do
    if getmetatable(l).name ~= "Liturgie" then
      goto continue
    end
    printed = printed + 1
    tex.sprint(-2, l.Seite)
    tex.sprint("&")
    tex.sprint(-2, l.Name)
    tex.sprint("&")
    for j, g in ipairs(l.Grade) do
      if j > 1 then
        tex.sprint(-2, ", ")
      end
      tex.sprint(-2, grad_disp[g + 1])
    end
    if printed ~= actual_rows then
      tex.sprint([[\\ \hline]])
    end
    ::continue::
  end
  for i = actual_rows + 1, num_rows do
    tex.sprint([[\\ \hline &&]])
  end
end

-- spec = {
--   name="whatev", rows = 23, cols = 42, col="", baselinestretch=1.35,
--   preamble="", hspace="10pt", fontsize={8,12}
-- }
function common.multiline_content(spec, ...)
  if spec.cols ~= nil and spec.cols > 1 then
    tex.sprint([[\multicolumn{]])
    tex.sprint(spec.cols)
    tex.sprint("}{")
    tex.sprint(spec.col)
    tex.sprint("}{")
  end
  if spec.rows > 1 then
    tex.sprint([[\multirow[t]{]])
    tex.sprint(spec.rows)
    tex.sprint([[}{=}{\renewcommand{\baselinestretch}{]])
    tex.sprint(spec.baselinestretch)
    tex.sprint([[}\normalfont]])
  end
  if spec.fontsize ~= nil then
    tex.sprint([[\normalfont\fontsize{]])
    tex.sprint(spec.fontsize[1])
    tex.sprint([[}{]])
    tex.sprint(spec.fontsize[2])
    tex.sprint([[}\selectfont]])
  end
  if spec.preamble ~= nil and spec.preamble ~= "" then
    tex.sprint([[\textmansontt{\textbf{]])
    tex.sprint(spec.preamble)
    tex.sprint([[}}\hspace{]])
    tex.sprint(spec.hspace)
    tex.sprint("}")
  end

  local first = true
  local seen_empty = false
  for _, values in ipairs {...} do
    if type(values) == "table" then
      for i,container in ipairs(values.value) do
        local v = container:get()
        local is_table = type(v) == "table"
        if is_table and getmetatable(v) == nil then
          if #v ~= 0 then
            tex.error("nested table in '" .. spec.name .. "' is not empty!")
          end
          if seen_empty or first then
            tex.sprint([[\newline]])
          else
            seen_empty = true
          end
        elseif (not is_table) or (not v.skip) then
          if not first then
            if seen_empty then
              tex.sprint([[\newline]])
            else
              tex.sprint(", ")
            end
          end
          first = (v == "")
          seen_empty = false
          if (not is_table) and getmetatable(container) ~= values.inner then
            tex.sprint(-2, container.label or container.name)
            tex.sprint(" ")
          end
          tex.sprint(-2, tostring(v))
        end
      end
    elseif values ~= nil then
      if not first then
        tex.sprint(", ")
      end
      first = (values == "")
      tex.sprint(-2, values)
    end
  end
  if spec.rows > 1 then tex.sprint("}") end
  if spec.cols ~= nil and spec.cols > 1 then tex.sprint("}") end
  for i=2,spec.rows do
    tex.sprint([[\\\hline ]])
    tex.sprint(empty_line)
  end
  tex.sprint([[\\]])
end

function common.checkbox(checked)
  tex.sprint(checked and [[$\boxtimes$]] or [[$\square$]])
end

-- Kästchen mit Beschriftung und einem Wert auf einer Linie dahinter, z.B. "[x] Astralmacht _5_".
-- Ist `value` nil, bleibt das Kästchen leer und die Linie frei zum Ausfüllen.
function common.checkbox_mit_wert(value, label)
  common.checkbox(value ~= nil)
  tex.sprint(-2, " " .. label .. " ")
  tex.sprint([[\underline{\makebox[0.5cm]{]])
  if value ~= nil then
    tex.sprint(-2, tostring(value))
  end
  tex.sprint([[}}]])
end

function common.checkboxlist(items)
  for i, item in ipairs(items) do
    if type(item[1]) == "table" then
      for j = 1, #item[1] do
        common.checkbox(item[2][j])
        tex.sprint(-2, " " .. item[1][j])
        if j ~= #item[1] then
          tex.sprint("/ ")
        end
      end
    else
      common.checkbox(item[2])
      tex.sprint(-2, " " .. item[1])
    end
    if i ~= #items then
      tex.sprint([[,\hspace{5pt}]])
    end
  end
end

-- TeX-Code für den kleinen Faktor ("×" und ein gestapelter Bruch), der den Gedächtnis-Faktor neben
-- einer Steigerungsspalte anzeigt. Er erbt die Farbe der Spaltenschrift und beeinflusst die Zeilenhöhe
-- nicht. Bei Faktor 1 (kein Vorteil, der die Kosten senkt) bleibt er leer.
function common.faktor_tex(faktor)
  if faktor == nil or faktor[2] == "1" then
    return ""
  end
  local zaehler, nenner = faktor[2]:match("^(%d+)/(%d+)$")
  return [[\kern1pt\raisebox{0pt}[0pt][0pt]{$\scriptstyle\times\frac{]] .. zaehler .. "}{" .. nenner .. [[}$}]]
end

function common.ritualkenntnis(items, count)
  local faktor = common.faktor_tex(data:ritualkenntnis_faktor())
  tex.sprint([[{\normalfont\normalsize\setlength{\arrayrulewidth}{1pt}
    \begin{NiceTabular}{p{3.7cm}@{(}x{2.95cm}@{):\hspace{2pt}}x{0.7cm}x{0.75cm}}]])
  for i,v in ipairs(items) do
    tex.sprint(string.format([[\large\mansontt\bfseries Ritualkenntnis & %s & %s & \mbox{\color{gray}\bfseries %s%s} \\ \cline{3-3} ]], v.Name, v.Wert, v.Steigerung, faktor))
    if i ~= count then
      tex.sprint([[\multicolumn{3}{c}{}\\[-12pt] ]])
    end
  end
  for i=#items+1,count do
    tex.sprint([[\large\mansontt\bfseries Ritualkenntnis & & & \\ \cline{3-3} ]])
    if i ~= count then
      tex.sprint([[\multicolumn{3}{c}{}\\[-9pt] ]])
    end
  end
  tex.sprint([[\end{NiceTabular}}]])
end

local value_line = {
  labels = {
    AT = "AT-Basiswert", PA = "PA-Basiswert", FK = "FK-Basiswert",
    eGS = "Effektive GS", BE = "BE",
    AP_Gesamt = {"Gesamt", data.AP.Gesamt},
    AP_Eingesetzt = {"Eingesetzt", data.AP.Eingesetzt},
    AP_Guthaben = {"Guthaben", data:cur("AP")}
  }
}

setmetatable(value_line.labels, {
  __call = function(self, name)
    res = self[name]
    return res ~= nil and res or name
  end
})

-- hspace = "fill": Einträge werden gleichmäßig auf die Zeilenbreite (\linewidth) verteilt,
-- der Abstand zwischen den Einträgen ist überall gleich groß.
local function value_line_fill(self, items, v_len)
  tex.sprint([[\bgroup\noindent\hbox to \linewidth{]])
  for i, p in ipairs(items) do
    if i ~= 1 then
      tex.sprint([[\hfill]])
    end
    tex.sprint([[\textmansontt{\bfseries ]])
    local info = self.labels(p)
    local label = type(info) == "table" and info[1] or info
    tex.sprint(-2, label)
    tex.sprint([[:}\makebox[]] .. v_len .. [[][c]{\strut ]])
    if type(info) == "table" then
      tex.sprint(-2, info[2])
    else
      tex.sprint(-2, data:cur(p))
    end
    tex.sprint("}")
  end
  tex.print([[}\egroup]])
end

function value_line.render(self, items, hspace, v_len)
  if v_len == nil then
    v_len = "1cm"
  end
  if hspace == "fill" then
    return value_line_fill(self, items, v_len)
  end
  tex.sprint([[\bgroup\setlength{\tabcolsep}{0pt}\begin{tabular}{]])
  for i=1,#items do
    tex.sprint("lx{" .. v_len .. "}")
  end
  tex.sprint("}")
  for i, p in ipairs(items) do
    if i ~= 1 then
      tex.sprint([[&\hspace{]] .. hspace .. "}")
    end
    tex.sprint([[\textmansontt{\bfseries ]])
    local info = self.labels(p)
    local label = type(info) == "table" and info[1] or info

    tex.sprint(-2, label)
    tex.sprint(":} &")
    if type(info) == "table" then
      tex.sprint(-2, info[2])
    else
      tex.sprint(-2, data:cur(p))
    end
  end
  tex.print([[\end{tabular}\egroup]])
end

common.value_line = value_line

local pages_source = {
  Deckblatt         = "deckblatt.tex",
  Front             = "frontseite.tex",
  Talentliste       = "talentbogen.tex",
  Kampfbogen        = "kampfbogen.tex",
  Ausruestungsbogen = "ausruestung.tex",
  Liturgiebogen     = "liturgien.tex",
  Zauberdokument    = "zauberdokument.tex",
  ZauberdokumentQuer = "zauberdokument.tex",
  Zauberliste       = "zauberliste.tex",
  ZauberlisteQuer   = "zauberliste.tex",
  Ereignisliste     = "ereignisse.tex",
}

-- Verbindet die Einträge eines Multivalue (oder einen String) mit dem Trenner zu einem String.
function common.verbinden(werte, trenner)
  local teile = {}
  if type(werte) == "table" then
    for _, w in ipairs(werte) do teile[#teile + 1] = tostring(w) end
  elseif werte ~= nil then
    teile[1] = tostring(werte)
  end
  return table.concat(teile, trenner)
end

function common.pages()
  for i,p in ipairs(data.Layout.value) do
    local pKind = getmetatable(p).name
    tex.print([[\directlua{common.current_page = data.Layout[]] .. tostring(i) .. [[]; common.current_kind = "]] .. pKind .. [["}]])
    tex.print((pKind == "ZauberdokumentQuer" or pKind == "ZauberlisteQuer") and [[\dsaquertrue]] or [[\dsaquerfalse]])
    tex.print("\\input{" .. pages_source[pKind] .. "}")
  end
end

function common.render_delta(input)
  if type(input) == "number" then
    local sign
    if input >= 0.5 then
      sign = "+"
    elseif input <= -0.5 then
      sign = "−"
    else
      sign = ""
    end
    input = string.format("%s%d", sign, math.round(math.abs(input)))
  end
  tex.sprint(-2, input)
end

-- Gibt ein Gewicht in Stein nach Größe gerundet mit Komma aus:
-- < 0.1: 3 Nachkommastellen, < 1: 2, < 10: 1, sonst 0. Nachkommanullen entfallen.
function common.format_gewicht(v)
  if type(v) ~= "number" then
    return v
  end
  local a = math.abs(v)
  local decimals = a < 0.1 and 3 or a < 1 and 2 or a < 10 and 1 or 0
  -- kaufmännisch runden (string.format rundet bei exakten Hälften zur geraden Ziffer)
  local factor = 10 ^ decimals
  local rounded = (v < 0 and -math.floor(-v * factor + 0.5) or math.floor(v * factor + 0.5)) / factor
  local s = string.format("%." .. decimals .. "f", rounded)
  if decimals > 0 then
    s = s:gsub("0+$", ""):gsub("%.$", "")
  end
  if v > 0 and tonumber(s) == 0 then
    return "<0,001"
  end
  return (s:gsub("%.", ","))
end

function common.render_gewicht(v)
  tex.sprint(-2, common.format_gewicht(v))
end

-- Gibt eine Gesamtsumme in Stein mit höchstens einer Nachkommastelle (ab 1 Stein) mit Komma aus.
-- Kleinere Summen werden wie einzelne Gewichte genauer angegeben. Nachkommanullen entfallen.
function common.format_summe(v)
  local a = math.abs(v)
  local decimals = a < 0.1 and 3 or a < 1 and 2 or 1
  local factor = 10 ^ decimals
  local rounded = (v < 0 and -math.floor(-v * factor + 0.5) or math.floor(v * factor + 0.5)) / factor
  local s = string.format("%." .. decimals .. "f", rounded)
  if decimals > 0 then
    s = s:gsub("0+$", ""):gsub("%.$", "")
  end
  return (s:gsub("%.", ","))
end

-- Summenzeile am Ende der Ausrüstungstabelle (Spalten: Name, Gewicht, Wo getragen): "Gesamt:" steht
-- rechtsbündig in der Namensspalte, die Summe in Stein direkt dahinter und darf in die Spalte
-- "Wo getragen" ragen. In der Zeile gibt es keine senkrechten Linien. `num_rows` ist die Zahl der
-- Tabellenzeilen davor; ohne Zeilen entfällt der Zeilenumbruch.
function common.ausruestung_summe(num_rows)
  local summe = 0
  for _, gegenstand in ipairs(data.Ausruestung) do
    local gewicht = gegenstand.Gewicht
    if type(gewicht) == "number" then
      summe = summe + gewicht
    end
  end
  if num_rows == nil or num_rows > 0 then
    tex.sprint([[\\ \hline]])
  end
  -- eine einzige Zelle über alle drei Spalten, damit keine senkrechten Linien übrig bleiben; die Box
  -- hat die Breite der Namensspalte (5,5 cm), der Abstand danach gleicht Spaltenrand und Linie aus
  tex.sprint([[\multicolumn{3}{l}{\makebox[5.5cm][r]{Gesamt:\hspace{5pt}}\hspace{\dimexpr2\tabcolsep+\arrayrulewidth\relax}]])
  tex.sprint(-2, common.format_summe(summe) .. " Stein")
  tex.sprint("}")
end

function common.merkmalliste(input, zauber)
  local first = true
  local ret = ""
  if zauber ~= nil then
    for _, v in ipairs(zauber) do
      if first then
        first = false
      else
        ret = ret .. ", "
      end
      ret = ret .. v
    end
  end
  for _, v in ipairs(input) do
    if first then
      first = false
    else
      ret = ret .. ", "
    end
    local mt = getmetatable(v)
    if mt.name == "Daemonisch" or mt.name == "Elementar" then
      ret = ret .. (mt.name == "Daemonisch" and "Dämonisch" or "Elementar")
      if #v > 0 then
        ret = ret .. " ("
        local f = true
        for _, s in ipairs(v) do
          if f then f = false else ret = ret .. ", " end
          ret = ret .. s
        end
        ret = ret .. ")"
      end
    else
      ret = ret .. v
    end
  end
  return ret
end

local function merge(l, d)
  for i=1,2 do
    if d ~= nil and #d >= i then
        table.insert(l, d[i])
    else
        table.insert(l, "")
    end
  end
end

function common.proviant_vermoegen()
  local content = {}
  for i=1,common.current_page.ProviantVermoegen.Gezaehlt do
      local l = {}
      merge(l, data.Proviant[i])
      merge(l, data.Vermoegen[i])
      table.insert(content, l)
  end

  common.inner_rows(content, 4)
end

-- Truncating integer division
function common.div_trunc(numerator, denominator)
  local quotient = numerator // denominator
  if quotient < 0 and numerator % denominator ~= 0 then
    quotient = quotient + 1
  end
  return quotient
end


common.schaden = {}

function common.schaden.parse(input)
  local orig = input
  local n_start, n_end = string.find(input, "^[0-9]+")
  local num = nil
  if n_start ~= nil then
    num = string.sub(input, n_start, n_end)
    input = string.sub(input, n_end + 1)
  end
  if string.len(input) == 0 then
    if num == nil then
      return {num = 0}
    else
      return {num = num}
    end
  end
  local ret = {dice = num}
  local first = string.sub(input, 1, 1)
  if first == "W" or first == "w" then
    input = string.sub(input, 2)
    n_start, n_end = string.find(input, "^[0-9]+")
    if n_start == nil then
      ret.die = 6
    else
      ret.die = tonumber(string.sub(input, n_start, n_end))
      input = string.sub(input, n_end + 1)
    end
  else
    tex.error("ungültige TP: '" .. orig .. "' (W/w erwartet bei '" .. first .. "')")
  end
  if #input == 0 then
    ret.num = 0
    return ret
  end
  first = string.sub(input, 1, 1)
  if first ~= "+" and first ~= "-" then
    tex.error("ungültige TP: '" .. orig .. "' (+/- erwartet bei '" .. first .. "')")
  end
  ret.num = tonumber(input)
  if ret.num == nil then
    tex.error("ungültige TP: '" .. orig .. "' (ungültiger Summand: '" .. input .. "')")
  end
  return ret
end

function common.schaden.render(tp)
  if tp.dice ~= nil then
    tex.sprint(-2, tp.dice)
  end
  if tp.die ~= nil then
    if tp.die == 6 then
      tex.sprint([[\hspace{1pt}\faDiceD6\hspace{1pt}]])
    elseif tp.die == 20 then
      tex.sprint([[\hspace{1pt}\faDiceD20\hspace{1pt}]])
    else
      tex.sprint(-2, "W" .. tp.die)
    end
  end
  if tp.num ~= 0 then
    if tp.num < 0 then
      tex.sprint(-2, "−")
    elseif tp.die ~= nil then
      tex.sprint(-2, "+")
    end
    tex.sprint(-2, math.round(math.abs(tp.num)))
  end
end

function common.schaden.mod(tp, schwelle, schritt)
  local cur_kk = data:cur("KK")
  if cur_kk == "" then
    return nil
  end
  if schwelle ~= nil and schritt ~= nil and schritt > 0 then
    tp.num = tp.num + common.div_trunc(cur_kk - schwelle, schritt)
  end
  return tp
end

return common
