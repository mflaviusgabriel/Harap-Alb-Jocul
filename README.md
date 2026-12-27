# Harap-Alb — Drumul încercărilor

Parcurge drumul lui Harap-Alb de la casa craiului până la nuntă. Alege ce observi la fiecare încercare, urmărește consecințele și strânge în jurnal dovezi pentru un argument despre basmul lui Ion Creangă.

*A Romanian-language visual novel based on Ion Creangă’s fairy tale. Follow Harap-Alb through his trials and use your journal to develop an argument about the original story.*

## Joacă pe Windows x64

Deschide `Installer.exe` și pornește **Harap-Alb** din meniul Start. Pentru ediția portabilă, extrage arhiva și deschide `Harap-Alb.exe`. Vezi [instrucțiunile de pornire](distributie/Pornire.md) pentru comenzi, salvări și dezinstalare.

Poiana încheie primul capitol. Poți recapitula acolo sau poți continua spre Gerilă. După nuntă, răspunde la 12 întrebări și încearcă Atelierul BAC. Argument, Basm, Personaj și Relație au ciorne separate. Poți redacta fără model sau poți studia cele trei eseuri de peste 400 de cuvinte. La închidere, jocul salvează automat progresul. Dacă o ciornă veche nu are o cerință identificabilă, o poți recupera în atelier.

## Capturi din v1.0.0

![Meniul principal al jocului, în fața curții împărătești](distributie/capturi/meniu.png)

![Evaluarea de după nuntă, cu selectorul de cerință, modul de lucru și ciorna](distributie/capturi/evaluare.png)

## Dezvoltare și licențiere

Importă `game/project.godot` în Godot 4.6.3 Standard, cu GL Compatibility, apoi pornește proiectul cu F5. Exportul Windows x64 folosește profilul **Windows Desktop** și template-urile aceleiași versiuni Godot.

Dintr-un checkout curat, cu Python 3.11+, Godot portabil cu șablonul Windows x64 în editor_data și rcedit-x64 din pachetul npm rcedit 4.0.1, rulează în PowerShell cu un director nou de ieșire

```powershell
python -B distributie/verify.py $Godot $Rcedit $Output --intro-voice $V9
```

Comanda importă proiectul din HEAD, rulează testele, exportă și compară inventarul PCK cu MEDIA.csv, distributie/runtime.txt și resursa de voce autorizată. `$V9` indică masterul original v0.9.6, furnizat separat. Scriptul îi verifică hashul înainte de a-l copia în checkout-ul temporar. Pentru testare internă cu subtitrări, `--preview` omite fișierul. Presetul exclude vocile de scenă, testele, uneltele și materialele private. Masterul V9 rămâne în afara Git.

Pentru installer și arhiva portabilă, rulează `python distributie/pack.py --help`. Scriptul verifică hashul executabilului și folosește NSIS 3. Pachetele sunt nesemnate.

Vezi [creditele și licențele resurselor](CREDITS.md) și [licența motorului Godot](Godot-LICENSE.txt). Proiectul nu are o licență open-source generală.
