# Färgväljare och färgfångare – beslut och förslag

Uppdaterad 2026-12-26. Klickbar skiss: https://claude.ai/artifact/A64yuya8nvkiN7RDbRTx17

## Beslutat
- Ersätter bara popupen när man klickar på en befintlig color box. Resten av gränssnittet behålls.
- Fristående funktion som kan användas i andra projekt. Anroparen skickar in startfärg och, valfritt, extra färger med egen rubrik (t.ex. "I knappen") och namngiven opacitet.
- Två verktyg: färgväljaren (en färg) och färgfångaren (flera färger från en bild eller ett skärmområde).
- Med i omfattningen: pipett med förstoring, fånga skärmområde, förslag på roller från fångad knapp (användaren godkänner), senaste och använda färger, urklipp.
- Utanför omfattningen: palettfiler och palettlänkar, harmonier, hämtning från webbadress, kontrastkontroll, transparent (T).
- Lägen: färgyta (standard) och reglage. Reglagen bygger på OKLCH, med färgstyrka 0–100 % av det som går att visa, så att inga omöjliga färger kan väljas.
- LabVIEW 2020 är lägsta version.
- WebView2 är huvudspåret, utan VIPM-paketet. Första gaten är en prototyp som testas i verkligheten: se `claude/webview2-gate-prompt.md`.
- LabVIEW-kod får genereras med labview-mcp (Zuehlke). Stöd för .NET-noder är inte bekräftat, så gaten har en manuell bygganvisning som reserv.

## Bra att veta
- Färger som beräknas med procent från en annan färg (punkt 2 i backloggen) är inte implementerade ännu.
- Punkt 2 anger CIE LCH. Väljaren använder OKLCH, så modellen behöver samordnas innan punkt 2 skickas.

## Föreslaget, ej beslutat
- Gränssnitt och logik i HTML/JavaScript. En liten egen .NET-DLL äger fönstret på en egen tråd. LabVIEW anropar bara Open, Poll, Close och Dispose, med JSON åt båda hållen. Ingen .NET-container och inga callbacks i LabVIEW.
- Pipett via EyeDropper, skärmområde via Win+Shift+S och Ctrl+V, bildanalys i JavaScript.
- Reserv 1: samma HTML i ett separat litet värdprogram. Reserv 2: WebView2 i en .NET-container i LabVIEW. Reserv 3: LabVIEW-gränssnitt med Windows API:er.
