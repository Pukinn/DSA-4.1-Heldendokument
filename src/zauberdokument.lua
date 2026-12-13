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

-- Setzt die Spaltenbreiten \ritualnamew (Ritualname) und \ritualwirkw (Wirkung / Anmerkung).
-- Der Name ist so breit wie der längste angezeigte Name (höchstens max_name), die
-- Gesamtbreite beider Spalten (total) bleibt konstant. Muss im Schriftkontext der
-- Tabelle aufgerufen werden.
function zauberdokument.ritual_spalten(num_rows, max_name, total)
  tex.sprint([[\settowidth{\ritualnamew}{\scriptsize\textbf{Ritualname}}]])
  local rituale = data.Magie.Rituale
  for i = 1, math.min(num_rows, #rituale) do
    tex.sprint([[\settowidth{\rituallen}{]])
    tex.sprint(-2, rituale[i][1])
    tex.sprint([[}\ifdim\rituallen>\ritualnamew\ritualnamew=\rituallen\fi]])
  end
  -- kleine Reserve, damit der längste Name sicher nicht umbricht
  tex.sprint(string.format(
    [[\addtolength{\ritualnamew}{0.5pt}\ifdim\ritualnamew>%s\ritualnamew=%s\fi]], max_name, max_name))
  tex.sprint(string.format([[\ritualwirkw=\dimexpr %s-\ritualnamew\relax]], total))
end

return zauberdokument
