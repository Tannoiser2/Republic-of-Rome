# La Repubblica di Roma

Versione digitale in italiano di **The Republic of Rome** (Richard Berthold, Don Greenwood, Robert Haines; 2ª edizione Valley Games, regolamento Living Rules 1.07), fatta in Godot 4.7.

**Si gioca qui:** https://tannoiser2.github.io/Republic-of-Rome/

## Cosa c'è

- Le partite lunghe (dall'Antica alla Tarda, dalla Mezzo alla Tarda) e la storia alternativa, come nel regolamento (3.04, 3.05).
- Tutte le regole avanzate, attivabili: Pontefice Massimo con sacerdoti e revoca, avvocati nei processi, leggi votate, guerre provinciali con forze locali e guarnigioni (con battaglia navale), governatori ribelli, scioglimento e richiamo delle legioni veterane, eventi Incursioni barbariche, Disordini interni e Pretendente.
- Scambio di carte fra fazioni nella Rivoluzione (in cambio di talenti della cassa); Cleopatra VII si tiene in mano e si gioca prima della battaglia contro la Guerra Alessandrina.
- I tre scenari del regolamento: **Repubblica Antica** (264 a.C.), **Repubblica di Mezzo** (146 a.C.) e **Repubblica Tarda** (88 a.C.), ognuno con il suo mazzo, le famiglie, le legioni, le province iniziali, la tabella degli eventi e la fedeltà delle legioni ai ribelli.
- Il gioco base completo: Mortalità, Rendite, Foro, Popolazione, Senato (consoli, dittatore, censore, processi, governatori, concessioni, leggi agrarie, eserciti, Console a vita, assassinii), Combattimento e Rivoluzione con la marcia su Roma.
- Tutte le carte si giocano: leggi (Calpurnia, Acilia, Servilia, Riforme militari, La tradizione si erode, Gabinia, Manilia, Vatinia, Giulia, Plauzia Papiria), intrighi (Tribuno, Assassino, Guardie del corpo, Concussione, Assassinio di un Tribuno, Folla incitata, Traffico di influenze, Seduzione, Ricatto, Proscrizione), lasciti di Pergamo, Bitinia e Tolomeo Apione, Congiura di Catilina.
- Tutte le carte rifatte **in italiano sulla grafica originale** (senatori, statisti, guerre, capi, concessioni, intrighi, leggi, eventi su entrambi i lati, province non sviluppate e sviluppate).
- Da 3 a 6 fazioni con la **IA** nei posti vuoti, **solitario e due giocatori** con le regole ufficiali del capitolo IV: le neutrali (Imperiali, Plutocrati, Conservatori, Populisti) seguono le loro schede, il Senato è quello della coalizione di governo con la divisione delle spoglie e il piano militare automatico.
- **Piano di guerra su più turni**: a ogni Senato le fazioni IA guardano tutte le guerre, decidono quali attaccare subito e con quali forze, quanto arruolare senza rischiare la bancarotta l'anno dopo, e quale guerra preparare per il turno successivo comprando già le unità mancanti. Con tre guerre aperte chiudono prima le più facili.
- **Trattative**: prima di ogni voto si offrono talenti in cambio di voti, con accordi pubblici (vincolanti) o privati (senza garanzie). Le fazioni IA hanno un carattere (leale, opportunista, vendicativo, prudente, ambizioso, mercante), ricordano favori e tradimenti, tradiscono gli accordi privati quando conviene, cooperano quando Roma è in pericolo e cercano di fermare chi si avvicina al Consolato a vita.
- **Tavolo sulla TV** con i telefoni via QR code, **partita online**, salvataggio su Firebase all'inizio di ogni fase (si riprende con il codice di 6 lettere).
- **Tutorial guidato** (pagine illustrate e una guida accanto a ogni decisione, con la scelta consigliata), **regolamento illustrato** in 17 pagine, pulsante Consiglio.

## Scelte dove il regolamento non decide

- Gli assassinii si tentano dopo l'elezione dei consoli, prima di un voto per il Console a vita e alla chiusura del Senato.
- Le fazioni votano a turno dopo chi propone; chi propone vota per ultimo.
- Lo scambio di carte nella Rivoluzione è una vendita: una carta della mano per talenti della cassa di chi la compra.
- Dopo dieci coppie di consoli respinte si nomina la coppia più influente; dopo sei proposte respinte per censore o governatore si nomina il primo candidato rimasto.
- Il grano in tempo di siccità si raddoppia solo se il senatore resta con Popolarità almeno 2.
- Nel solitario le decisioni che le schede lasciano al «giocatore dominante» (chi comanda quale guerra, le unità in più) sono automatiche; i Tribuni non si usano nella divisione delle spoglie.
- Le leggi si promulgano all'inizio del Senato (il regolamento dice «in qualsiasi momento del Senato»).
- Nelle preparazioni della Mezzo e della Tarda le province iniziali vanno al senatore meno influente di ogni fazione, con una durata a caso fra 1 e 3 turni.
- Governatori ribelli in forma semplificata: niente intercettazioni navali e rinforzi dalle province secondarie, un solo ribelle alla volta, le forze provinciali non costano mantenimento.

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

Prove: `godot --headless --path . -s tests/partita.gd -- 8 tarda` (partite fra IA con semi fissi, per confrontare due versioni; scenario `antica`, `mezzo` o `tarda`), `tests/foto.gd` (fotografie dell'interfaccia). Caratteri: `python3 tools/controlla_glifi.py`. Costruire: `tools/costruisci_web.sh godot`.

La pubblicazione parte da Actions, «Pubblica», oppure con un commit che contiene `[pubblica]`.
