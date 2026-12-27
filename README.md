# La Repubblica di Roma

Versione digitale in italiano di **The Republic of Rome** (Richard Berthold, Don Greenwood, Robert Haines; 2ª edizione Valley Games, regolamento Living Rules 1.07), fatta in Godot 4.7.

**Si gioca qui:** https://tannoiser2.github.io/Republic-of-Rome/

## Cosa c'è

- Scenario della **Repubblica Antica** con il gioco base completo: Mortalità, Rendite, Foro, Popolazione, Senato (consoli, dittatore, censore, processi, governatori, concessioni, leggi agrarie, eserciti, Console a vita, assassinii), Combattimento e Rivoluzione con la marcia su Roma. Nel mazzo entrano anche le 6 carte della Repubblica di Mezzo e la Fine dell'era, come da regolamento.
- Tutte le carte rifatte **in italiano sulla grafica originale** (senatori, statisti, guerre, capi, concessioni, intrighi, leggi, eventi su entrambi i lati, province non sviluppate e sviluppate).
- Da 3 a 6 fazioni con la **IA** nei posti vuoti, **solitario e due giocatori** contro le fazioni neutrali (Imperiali, Plutocrati, Conservatori, Populisti).
- **Trattative**: prima di ogni voto si offrono talenti in cambio di voti, con accordi pubblici (vincolanti) o privati (senza garanzie). Le fazioni IA hanno un carattere (leale, opportunista, vendicativo, prudente, ambizioso, mercante), ricordano favori e tradimenti, tradiscono gli accordi privati quando conviene, cooperano quando Roma è in pericolo e cercano di fermare chi si avvicina al Consolato a vita.
- **Tavolo sulla TV** con i telefoni via QR code, **partita online**, salvataggio su Firebase all'inizio di ogni fase (si riprende con il codice di 6 lettere).
- **Tutorial guidato** (pagine illustrate e una guida accanto a ogni decisione, con la scelta consigliata), **regolamento illustrato** in 16 pagine, pulsante Consiglio.

## Scelte dove il regolamento non decide

- Gli assassinii si tentano dopo l'elezione dei consoli, prima di un voto per il Console a vita e alla chiusura del Senato.
- Le fazioni votano a turno dopo chi propone; chi propone vota per ultimo.
- Niente scambio di carte fra giocatori nella Rivoluzione.
- Dopo dieci coppie di consoli respinte si nomina la coppia più influente; dopo sei proposte respinte per censore o governatore si nomina il primo candidato rimasto.
- Il grano in tempo di siccità si raddoppia solo se il senatore resta con Popolarità almeno 2.
- Nel solitario le neutrali usano il Senato normale (con voti e trattative) invece della Coalizione di governo delle schede ufficiali.
- Concussione, Assassinio di un Tribuno, Folla incitata e le leggi della Repubblica di Mezzo sono nel mazzo e si possono tenere in mano, ma per ora non si giocano.

## Com'è fatto

| Cartella | Contenuto |
| --- | --- |
| `scripts/motore.gd` | stato della partita, fasi, rendite, popolazione, combattimento, rivoluzione |
| `scripts/foro.gd`, `senato.gd`, `combattimento.gd` | fase del Foro (eventi, persuasioni), Senato, battaglie e guerra civile |
| `scripts/accordi.gd`, `ia.gd` | trattative e fazioni artificiali |
| `scripts/vista.gd` | quello che vedono tavolo e telefoni (mani e casse segrete) |
| `scripts/tavolo.gd`, `main.gd`, `ui.gd` | interfaccia |
| `scripts/guida.gd`, `regole.gd` | tutorial e regolamento |
| `web/` | pagina del gioco, telefono, collegamento a Firebase (`roma/`) |
| `assets/dati/carte.json` | dati delle carte |

Prove: `godot --headless --path . -s tests/partita.gd -- 8` (partite fra IA), `tests/foto.gd` (fotografie dell'interfaccia). Caratteri: `python3 tools/controlla_glifi.py`. Costruire: `tools/costruisci_web.sh godot`.

La pubblicazione parte da Actions, «Pubblica», oppure con un commit che contiene `[pubblica]`.
