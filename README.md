# Harap-Alb — Drumul încercărilor

![Harap-Alb, Drumul încercărilor](imagini/Banner-1600x480.png)

[**Descarcă pe itch.io**](https://flaviusgabriel.itch.io/harap-alb) · [Versiunea Windows v1.0.0 și SHA-256](https://github.com/mflaviusgabriel/Harap-Alb-Jocul/releases/tag/v1.0.0)

La fântână poți alege ce verifici înainte să faci următorul pas. Mai târziu, detaliile adunate în jurnal îți servesc la evaluare și la atelierul de redactare. Jocul urmărește basmul lui Ion Creangă până la deznodământ și este în română.

![Alegerea de la fântână](imagini/01-fantana.png)

## Pentru jucători

Descarcă pachetul portabil, extrage-l într-un dosar din Documente și pornește `Harap-Alb.exe`. Dacă preferi o scurtătură în Start, rulează `Installer.exe`. Poți dezinstala jocul din **Setări → Aplicații → Aplicații instalate**. Ambele pachete sunt pentru Windows x64.

Mouse sau Tab și Enter pentru alegeri. Săgeata la stânga recitește cadrele vizitate. F5 salvează rapid, F9 încarcă salvarea rapidă, iar F11 comută ecranul complet. Găsești Fullscreen și în Setări.

Installerul este nesemnat. Compară `Get-FileHash -Algorithm SHA256 -LiteralPath '.\Installer.exe'` cu `SHA256SUMS.txt` de la versiunea v1.0.0. Dacă suma diferă sau Defender detectează o amenințare, nu rula fișierul și raportează problema.

## Cum a început proiectul

![Sigla originală Filament Studios](imagini/Filament-Studios.png)

Proiectul a pornit la liceu, pentru Educație antreprenorială, cu predarea pe 16 decembrie 2026. **Filament Studios** era studioul fictiv creat pentru temă. Jocul a continuat după predare pentru a deveni o piesă de portofoliu care poate fi jucată de la început până la final.

Într-o versiune veche, testele treceau, dar traseul jucabil se încheia în Poiana albinelor. Gerilă și ceilalți patru tovarăși urmau încă în plan. Revizia literară pentru BAC a pus episoadele rămase în ordine. În v1.0.0 poți trece din Poiană la Gerilă și continua până la nuntă și evaluare.

Am recuperat replica V9 din materialele originale v0.9.6. Se aude când se deschide cartea, pe sincronizarea păstrată din acea versiune. Secvența trece apoi în meniul interactiv.

![Harap-Alb îl întâlnește pe Gerilă](imagini/03-gerila.png)

## Pentru dezvoltatori

Jocul folosește Godot 4.6.3, randare GL Compatibility și distribuție Windows x64. Proiectul Godot se află în folderul game. Vezi RELUARE.md pentru pornirea din sursă. Vocea V9 este inclusă în pachetele de joc. Proiectul nu are o licență generală open-source.

## Credite și licențe

După *Povestea lui Harap-Alb* de Ion Creangă. Muzică de Kevin MacLeod, CC BY 4.0. Resurse audio CC0 de Kenney și Thimras. Ilustrații realizate cu ImageGen și voce sintetică realizată cu Supertonic 3 și ZONOS3-Mini. Pachetele includ lista pieselor, creditele și notificările Godot.

[Creditele complete și licențele](CREDITS.md).
