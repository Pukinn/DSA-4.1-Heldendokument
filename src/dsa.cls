%% dsa.cls
%% Copyright 2014-2021 Felix Krause <contact@flyx.org>
%
% This work may be distributed and/or modified under the
% conditions of the LaTeX Project Public License, either version 1.3
% of this license or (at your option) any later version.
% The latest version of this license is in
%   http://www.latex-project.org/lppl.txt
% and version 1.3 or later is part of all distributions of LaTeX
% version 2005/12/01 or later.

\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{dsa}[2016/06/27 v0.2.1]

\usepackage{iftex}
\ifLuaTeX
  \RequirePackage{luatex85}
\fi
\newif\ifbgwallpaper
\bgwallpapertrue

\DeclareOption{weiss}{\bgwallpaperfalse}

\DeclareOption*{
  \PassOptionsToClass{\CurrentOption}{scrartcl}
}

\ProcessOptions

\LoadClass[a4paper, fontsize=11pt]{scrartcl}

\usepackage[top=1.0cm, bottom=0.5cm, left=1cm, right=1cm]{geometry}

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Package imports
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% language stuff

\usepackage{polyglossia}
\setdefaultlanguage{german}

% font stuff
% Note: If math packages are ever required, fontspec should
%       be loaded after them in order to load fonts correctly.
\usepackage{amssymb}
\usepackage{fontspec}
\usepackage{fontawesome5}

\setlength{\parindent}{0pt}
\setlength{\parskip}{7pt}

% coloring, drawing, picturing

\usepackage[table]{xcolor}
\usepackage{pgf}
\ifbgwallpaper \usepackage{wallpaper} \fi
\usepackage{graphicx}

% misc

\usepackage{shadowtext}
\usepackage{environ}
\usepackage{multicol}

% tabulars

\usepackage{makecell}
\usepackage{multirow}
\usepackage{array}
\usepackage{nicematrix}
\newcolumntype{x}[1]{>{\centering\arraybackslash\hspace{0pt}}p{#1}}
\newcolumntype{y}[1]{>{\raggedleft\arraybackslash\hspace{0pt}}p{#1}}
\newcolumntype{I}{!{\vrule}}

% graphics

\usepackage{tikz}
\usepackage{calc}
\usetikzlibrary{positioning,fit,calc,backgrounds}

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% font selection
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

\newfontfamily{\mansontt}[
  Path=fonts/,
  Extension = .ttf,
  UprightFont = Carita-Bold,
  Scale = 0.9125
]{Carita}
\DeclareTextFontCommand{\textmansontt}{\mansontt}
\setmainfont{NewG8}[
  Path           = fonts/,
  Extension      = .otf,
  UprightFont    = NewG8-Reg,
  BoldFont       = NewG8-Bol,
  BoldItalicFont = NewG8-BolIta,
  ItalicFont     = NewG8-Ita
]
\setmonofont{Copse}[
  Path           = fonts/,
  Extension      = .ttf,
  UprightFont    = Copse-Regular
]

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% environments
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

\newlength\dsaOldParindent
\newlength\dsaOldTextheight
\newsavebox\dsadeckbox
\newsavebox\dsadeckkopf
\newlength\dsadeckhoehe
\newlength\dsadeckbreite
\newlength\ritualnamew
\newlength\ritualprobew
\newlength\ritualwirkw
\newlength\ritualdauerw
\newlength\ritualreichw
\newlength\ritualtechw
\newlength\ritualmerkw
\newlength\zlextra
\newlength\zlnamew
\newlength\zlmerkw
\newlength\zlwirkw
\newdimen\zlmess
\newdimen\zlmesstmp
% Zauberliste: Seiten nacheinander erzeugen, ohne dass die Aufrufe ineinander verschachtelt werden
% (jede Verschachtelung belegt eine Eingabeebene, TeX erlaubt nur wenige)
\newcount\zlseite
\newif\ifzlweiter
\def\zlseiten{%
  \Zauberliste{\the\zlseite}%
  \global\advance\zlseite by 1\relax
  \directlua{zauberliste.weiter(\the\zlseite)}%
  \ifzlweiter\expandafter\zlseiten\fi
}
\newdimen\zlbul
\newdimen\zlprobemin
\newdimen\zlprobemax
\newdimen\zlprobemess
\newdimen\zldauermin
\newdimen\zldauermess
\newdimen\zlkostenmin
\newdimen\zlnamemax
\newdimen\zlmerkmax
\newdimen\zldauerkopf
\newdimen\zlkostenkopf
\newdimen\zldauerwort
\newdimen\zlkostenwort
\newdimen\zlwdwort
\newdimen\zlreichwort
\newdimen\zlzielwort
\newdimen\zlmodwort
\newdimen\zltechwort
\newdimen\zlmerkwort
\newdimen\zlzfwmin
\newdimen\zlzfwmess
\newdimen\zlrepmin
\newdimen\zlrepmess
\newdimen\zlkostenmess
\newdimen\zlwdmin
\newdimen\zlwdmess
\newdimen\zlreichmess
\newdimen\zlzielmin
\newdimen\zlzielmax
\newdimen\zlzielmess
\newdimen\zlmodmin
\newdimen\zlmodmax
\newdimen\zlmodmess
\newdimen\zlmerkmin
\newdimen\zlmerkmess
\newdimen\zltechmin
\newdimen\zltechmess
\newbox\zlbox
\newbox\zltagbox
\newdimen\zltagpad \zltagpad=3pt
\newdimen\zltaggap \zltaggap=3pt
% Marke ("Tag") mit abgerundeten Ecken und Hintergrundfarbe: \zltag{Zeichenparameter}{Text} (Parameter siehe
% common.marke); \zltagmess{Text} nur zum Messen. Der Abstand zur nächsten Marke (\zltaggap) steckt in der Marke
% selbst; zwischen Marken steht ein umbrechbarer \hskip0pt.
\newcommand{\zltagmess}[1]{\hbox{\kern\zltagpad #1\kern\zltagpad\kern\zltaggap}}
\newcommand{\zltag}[2]{%
  \setbox\zltagbox\hbox{\kern\zltagpad\vrule width0pt height\ht\strutbox depth\dp\strutbox #2\kern\zltagpad}%
  \hbox{\directlua{common.marke(\number\wd\zltagbox,\number\ht\zltagbox,\number\dp\zltagbox,#1)}\box\zltagbox\kern\zltaggap}}
% Querformat: wird vor \input der Seite gesetzt (siehe common.pages)
\newif\ifdsaquer
\newif\ifdsaquerseite
\newenvironment{dsaCharacterSheet}{
  \pagebreak
  \ifdsaquer
    \dsaquerseitetrue
    % geometry kann die Papiergröße nicht ändern (\newgeometry); daher Seitengröße und Satzspiegel
    % von Hand umstellen. Die Zuweisungen sind lokal zur Umgebung und gelten am Ende wieder
    % automatisch im Hochformat. Die Ränder bleiben identisch zum Hochformat.
    \clearpage
    \setlength{\dsaOldTextheight}{\textheight}%
    \setlength{\paperwidth}{297mm}%
    \setlength{\paperheight}{210mm}%
    \setlength{\pagewidth}{\paperwidth}%
    \setlength{\pageheight}{\paperheight}%
    \addtolength{\textwidth}{87mm}%
    \addtolength{\textheight}{-87mm}%
    \makeatletter
    \setlength{\columnwidth}{\textwidth}%
    \setlength{\linewidth}{\textwidth}%
    \setlength{\hsize}{\textwidth}%
    \setlength{\@colht}{\textheight}%
    \setlength{\@colroom}{\textheight}%
    \setlength{\vsize}{\textheight}%
    \makeatother
  \else
    \dsaquerseitefalse
  \fi
  \setlength{\dsaOldParindent}{\parindent}
  \setlength{\parindent}{0pt}
  \ifbgwallpaper
    \ClearWallPaper
    \ifdsaquerseite
      \setlength{\wpXoffset}{-0.3cm}%
      \setlength{\wpYoffset}{-0.1cm}%
      \ThisCenterWallPaper{1.0275}{img/wallpaper-quer.jpg}%
    \else
      \setlength{\wpXoffset}{-0.3cm}%
      \setlength{\wpYoffset}{-0.1cm}%
      \ThisCenterWallPaper{1.0275}{img/wallpaper.jpg}%
    \fi
  \fi
}{
  \setlength{\parindent}{\dsaOldParindent}
  \ifdsaquerseite
    \clearpage
    % Beim Ausgeben der Querseite setzt LaTeX die Spaltenhöhe der Folgeseite global auf die
    % Querformat-Werte. Ohne diese Korrektur wäre die erste Hochformatseite danach um die
    % abgezogenen 87 mm zu kurz, und Inhalte würden zu früh auf die nächste Seite rutschen.
    \makeatletter
    \global\@colht\dsaOldTextheight
    \global\@colroom\dsaOldTextheight
    \global\vsize\dsaOldTextheight
    \makeatother
    \dsaquerseitefalse
  \fi
}

% Set default value for border spacing within character sheet boxes
\setlength{\fboxsep}{3mm}

\newsavebox\blockbox
\NewEnviron{dsaSheetBox}[1][\textwidth]{%
  \begin{lrbox}{\blockbox}%
    \noindent\hspace{\fboxsep}\begin{minipage}{#1-2\fboxsep}
      \vspace{\fboxsep}%
      \BODY%
      \vspace{.66\fboxsep}%
    \end{minipage}%
  \end{lrbox}
  \noindent
  \begin{tikzpicture}
    \node[text width=#1,fill=white,fill opacity=0.4,text opacity=1,outer sep=0pt,inner sep=0pt](textwidth){\usebox\blockbox};
    % Rahmen oben
    \fill[black!60] (textwidth.north west) -- ($(textwidth.north west) + (0.02,-0.02)$) -- ($(textwidth.north east) - (0.02,0.02)$) -- (textwidth.north east) -- cycle;
    \fill[black!80] ($(textwidth.north west) + (0.02,-0.02)$) -- ($(textwidth.north west) + (0.08, -0.08)$) -- ($(textwidth.north east) - (0.08, 0.08)$) -- ($(textwidth.north east) - (0.02, 0.02)$) -- cycle;
    \fill[black!90] ($(textwidth.north west) + (0.08,-0.08)$) -- ($(textwidth.north west) + (0.1, -0.1)$) -- ($(textwidth.north east) - (0.1, 0.1)$) -- ($(textwidth.north east) - (0.08, 0.08)$) -- cycle;
    % Rahmen links
    \fill[black!60] (textwidth.north west) -- ($(textwidth.north west) + (0.02,-0.02)$) -- ($(textwidth.south west) + (0.02,0.02)$) -- (textwidth.south west) -- cycle;
    \fill[black!80] ($(textwidth.north west) + (0.02,-0.02)$) -- ($(textwidth.north west) + (0.08, -0.08)$) -- ($(textwidth.south west) + (0.08, 0.08)$) -- ($(textwidth.south west) + (0.02, 0.02)$) -- cycle;
    \fill[black!90] ($(textwidth.north west) + (0.08,-0.08)$) -- ($(textwidth.north west) + (0.1, -0.1)$) -- ($(textwidth.south west) + (0.1, 0.1)$) -- ($(textwidth.south west) + (0.08, 0.08)$) -- cycle;
    % Rahmen rechts
    \fill[black!90] (textwidth.south east) -- ($(textwidth.south east) - (0.02,-0.02)$) -- ($(textwidth.north east) - (0.02,0.02)$) -- (textwidth.north east) -- cycle;
    \fill[black!80] ($(textwidth.south east) - (0.02,-0.02)$) -- ($(textwidth.south east) - (0.08, -0.08)$) -- ($(textwidth.north east) - (0.08, 0.08)$) -- ($(textwidth.north east) - (0.02, 0.02)$) -- cycle;
    \fill[black!60] ($(textwidth.south east) - (0.08,-0.08)$) -- ($(textwidth.south east) - (0.1, -0.1)$) -- ($(textwidth.north east) - (0.1, 0.1)$) -- ($(textwidth.north east) - (0.08, 0.08)$) -- cycle;
    % Rahmen unten
    \fill[black!90] (textwidth.south east) -- ($(textwidth.south east) - (0.02,-0.02)$) -- ($(textwidth.south west) + (0.02,0.02)$) -- (textwidth.south west) -- cycle;
    \fill[black!80] ($(textwidth.south east) - (0.02,-0.02)$) -- ($(textwidth.south east) - (0.08, -0.08)$) -- ($(textwidth.south west) + (0.08, 0.08)$) -- ($(textwidth.south west) + (0.02, 0.02)$) -- cycle;
    \fill[black!60] ($(textwidth.south east) - (0.08,-0.08)$) -- ($(textwidth.south east) - (0.1, -0.1)$) -- ($(textwidth.south west) + (0.1, 0.1)$) -- ($(textwidth.south west) + (0.08, 0.08)$) -- cycle;
  \end{tikzpicture}
}

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Character sheet macros
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Internal - for making tiny rows in tables
\makeatletter
\newsavebox\saved@arstrutbox
\newcommand*{\setarstrut}[1]{%
  \noalign{%
    \begingroup
      \global\setbox\saved@arstrutbox\copy\@arstrutbox
      #1%
      \global\setbox\@arstrutbox\hbox{%
        \vrule \@height\arraystretch\ht\strutbox
               \@depth\arraystretch \dp\strutbox
               \@width\z@
      }%
    \endgroup
  }%
}
\newcommand*{\restorearstrut}{%
  \noalign{%
    \global\setbox\@arstrutbox\copy\saved@arstrutbox
  }%
}
\makeatother

\newcommand{\dsaRow}[3]{\setarstrut{#1}\rowfont{#2}#3\\ \restorearstrut}
