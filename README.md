# Harap-Alb — Drumul încercărilor

Parcurge drumul lui Harap-Alb de la casa craiului până la nuntă. Alege ce observi la fiecare încercare, urmărește consecințele și strânge în jurnal dovezi pentru un argument despre basmul lui Ion Creangă.

*A Romanian-language visual novel based on Ion Creangă’s fairy tale. Follow Harap-Alb through his trials and use your journal to develop an argument about the original story.*

## Joacă pe Windows x64

Deschide `Installer.exe` și pornește **Harap-Alb** din meniul Start. Pentru ediția portabilă, extrage arhiva și deschide `Harap-Alb.exe`. Vezi [instrucțiunile de pornire](distributie/Pornire.md) pentru comenzi, salvări și dezinstalare.

Poiana încheie primul capitol. Poți recapitula acolo sau poți continua spre Gerilă. Evaluarea finală se deschide după nuntă. Rezultatele păstrează răspunsurile și argumentul scris.

## Capturi din v1.0.0

![Meniul principal al jocului, în fața curții împărătești](distributie/capturi/meniu.png)

![Evaluarea de după nuntă, cu selectorul de cerință, modul de lucru și ciorna](distributie/capturi/evaluare.png)

## Dezvoltare și licențiere

Importă `game/project.godot` în Godot 4.6.3 Standard, cu GL Compatibility, apoi pornește proiectul cu F5. Exportul Windows x64 folosește profilul **Windows Desktop** și template-urile aceleiași versiuni Godot.

Pentru a construi installerul și arhiva portabilă dintr-un export auditat, rulează `python distributie/pack.py --help`. Scriptul verifică hashul executabilului și folosește NSIS 3 pentru installer.

Vezi [creditele și licențele resurselor](CREDITS.md) și [licența motorului Godot](Godot-LICENSE.txt). Proiectul nu are o licență open-source generală.
