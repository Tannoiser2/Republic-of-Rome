class_name Guida
## Il tutorial: pagine illustrate prima di cominciare, poi una spiegazione accanto a ogni decisione,
## con l'opzione consigliata evidenziata (la sceglie la IA esperta).

const INTRO := [
	{"t": "Benvenuto in Senato", "img": "senato.webp", "s": "Siamo nel [b]264 a.C.[/b]: Roma sta per affacciarsi sul Mediterraneo. Tu guidi una [b]fazione[/b] di famiglie senatorie e vuoi diventare la forza politica dominante della Repubblica.\n\nMa attenzione: il gioco stesso è un avversario. Guerre, carestie, rivolte del popolo e bancarotta possono far cadere Roma, e allora [b]perdono tutti[/b]. Bisogna collaborare quanto basta per salvare la Repubblica... e tradire al momento giusto per vincere."},
	{"t": "Come si vince", "img": "copertina.webp", "s": "• Alla [b]fine dell'era[/b] (quando esce la carta Fine dell'era) vince la fazione con più [b]Influenza[/b] totale.\n• Un senatore con almeno 21 Influenza può essere eletto [b]Console a vita[/b]: se sopravvive fino alla fine della fase di Rivoluzione, la sua fazione vince subito. Con 35 lo diventa da solo.\n• Un comandante vittorioso può [b]marciare su Roma[/b]: se il Senato non lo ferma, vince.\n\nSi perde tutti con [b]4 guerre attive[/b], con la [b]rivolta del popolo[/b] o con lo [b]Stato in bancarotta[/b]."},
	{"t": "I senatori", "img": "carte/er20.webp", "s": "Ogni senatore ha [b]Militare[/b] (MIL, comandare in guerra), [b]Oratoria[/b] (ORA, i voti in Senato), [b]Lealtà[/b] (LEA, resistere a chi vuole portarlo via), [b]Influenza[/b] (INF, i punti vittoria), [b]Popolarità[/b] (POP, il favore del popolo), [b]Cavalieri[/b] (un voto e un talento in più ciascuno) e i suoi [b]talenti[/b].\n\nGli [b]statisti[/b] (nome in rosso) sono personaggi famosi con poteri speciali: Scipione Africano annulla i disastri contro Cartagine, Fabio il Temporeggiatore dimezza le perdite."},
	{"t": "L'anno romano", "img": "tabellone.webp", "s": "Ogni turno è un anno in sette fasi:\n[b]1. Mortalità[/b]: un senatore può morire.\n[b]2. Rendite[/b]: i senatori incassano, lo Stato paga guerre ed eserciti.\n[b]3. Foro[/b]: ogni fazione pesca una carta (o un evento), può convincere senatori, attirare cavalieri, offrire giochi.\n[b]4. Popolazione[/b]: il discorso dell'HRAO calma o infiamma il popolo.\n[b]5. Senato[/b]: elezioni, processi, governatori, leggi, eserciti.\n[b]6. Combattimento[/b]: i consoli affrontano le guerre.\n[b]7. Rivoluzione[/b]: si giocano statisti e concessioni; chi ha vinto può ribellarsi."},
	{"t": "Il Senato e le trattative", "img": "senato.webp", "s": "Chi presiede (il magistrato più alto, l'[b]HRAO[/b]) fa le proposte, le fazioni votano con l'Oratoria e i Cavalieri dei senatori a Roma. Si possono [b]comprare voti[/b] con i talenti personali, porre il [b]veto con un Tribuno[/b], e soprattutto [b]trattare[/b]: prima di ogni voto puoi offrire talenti in cambio di un sì.\n\nUn accordo [b]pubblico[/b] è vincolante. Uno [b]privato[/b] no: le fazioni artificiali ricordano chi le ha tradite... e a volte tradiscono loro."},
	{"t": "Pronto?", "img": "battaglia.webp", "s": "Giocherai contro due fazioni artificiali, i Claudii e i Fabii. A ogni decisione, a destra, la [b]Guida[/b] ti spiega cosa stai scegliendo e l'opzione dorata è quella che consiglierebbe un senatore esperto: puoi seguirla o fare di testa tua.\n\nTocca un senatore per vedere la sua carta, una guerra per vedere la sua forza. In alto trovi il [b]Regolamento[/b] completo e il [b]Diario[/b] con tutto ciò che è successo.\n\nAve, senatore."}]

## Presentazione degli altri scenari, prima di cominciare
const _MEZZO := {"t": "La Repubblica di Mezzo", "img": "carte/mr13.webp", "s": "Siamo nel [b]146 a.C.[/b]: Cartagine e Corinto sono cadute e Roma domina il Mediterraneo. Ora i pericoli vengono dalle rivolte degli schiavi, dai pirati di Cilicia, da Giugurta e dai Cimbri, mentre in Senato i Gracchi agitano la questione agraria.\n\n• Ogni fazione ha [b]4 famiglie[/b] e tre carte fazione.\n• Ci sono [b]6 legioni[/b] e ognuno comincia con una [b]provincia[/b] governata da un suo senatore, lontano da Roma per 1-3 turni.\n• Le legioni seguono un ribelle già con [b]4[/b] sul dado.\n• Nel mazzo ci sono le [b]leggi[/b], che si promulgano all'inizio del Senato e cambiano le regole per sempre."}
const _TARDA := {"t": "La Repubblica Tarda", "img": "carte/lr34.webp", "s": "Siamo nell'[b]88 a.C.[/b]: Mario e Silla si contendono Roma, poi verranno Pompeo, Crasso, Cesare e Cicerone. Le guerre sono meno mortali per Roma, ma ogni vittoria rende un generale pericoloso.\n\n• Ogni fazione ha [b]5 famiglie[/b]; ci sono [b]8 legioni[/b] e undici province da governare.\n• Sono già in vigore la Legge Calpurnia, le Riforme militari (niente Console a vita con 35 Influenza) e La tradizione si erode (consoli rieleggibili).\n• Le legioni seguono un ribelle già con [b]3[/b] sul dado: tenete d'occhio chi torna vittorioso.\n• Cleopatra si tiene in mano e si gioca prima della battaglia contro la Guerra Alessandrina."}
const _ESTESA := {"t": "La partita lunga", "img": "tabellone.webp", "s": "Si gioca un mazzo dopo l'altro, senza fermarsi: quando si pesca la prima carta del mazzo successivo cambia l'era, con la sua [b]tabella degli eventi[/b] e la [b]fedeltà delle legioni[/b] ai ribelli (5, poi 4, poi 3 sul dado).\n\nLa carta Fine dell'era è fra le ultime dieci carte della Repubblica Tarda: è una partita di molte ore, che si salva da sola all'inizio di ogni fase e si riprende con il codice."}
const _ALT := {"t": "Storia alternativa", "img": "mappa.webp", "s": "I tre mazzi sono mescolati insieme: Cesare può comparire accanto ad Annibale, le leggi dei Gracchi durante le guerre puniche.\n\nL'era avanza da sola al [b]turno 8[/b] e al [b]turno 16[/b] (tabella degli eventi e fedeltà delle legioni). La Fine dell'era è fra le ultime dodici carte."}
const SCENARI := {"mezzo": [_MEZZO], "tarda": [_TARDA], "estesa": [_ESTESA, _MEZZO, _TARDA], "estesa_mezzo": [_ESTESA, _TARDA], "alternativa": [_ALT]}

const TESTI := {
	"capo": "Il [b]capo[/b] della fazione incassa 3 talenti invece di 1 e non può essere convinto a passare con altri. Di solito si sceglie il senatore con più Influenza e Oratoria, perché è il più prezioso da proteggere.",
	"carte": "Gli [b]statisti[/b] entrano nella tua fazione (se ne hai la famiglia, vanno sopra di lei). Le [b]concessioni[/b] danno talenti ogni turno: darle a un senatore lo rende però processabile. Conviene giocare subito gli statisti. Le [b]leggi[/b] si promulgano all'inizio del Senato e cambiano le regole per tutti; il [b]Traffico di influenze[/b] ti fa pescare una carta dalla mano di un avversario.",
	"spoglie": "Prendere le [b]spoglie[/b] della provincia dà talenti al governatore, ma lo marca come corrotto: al ritorno a Roma il Censore potrà processarlo. Se il risultato è negativo paga lo Stato.",
	"persuadi": "La [b]persuasione[/b]: il numero base è Oratoria + Influenza del tuo oratore meno Lealtà e talenti del bersaglio (e -7 se ha già una fazione). Devi fare quel numero o meno con 2d6, e 10 o più fallisce sempre. I senatori del Foro sono i più facili.",
	"persuasore": "Scegli chi parla: conta Oratoria + Influenza, e i suoi talenti personali serviranno per corrompere.",
	"corrompi": "Ogni talento aumenta di 1 il numero base, ma va comunque al bersaglio: se fallisci, lo renderai più difficile da convincere la prossima volta. Sopra 8 le probabilità sono buone.",
	"controcorrompi": "Puoi difendere un senatore spendendo la [b]cassa della fazione[/b]: ogni talento abbassa di 1 il numero base. I talenti vanno al senatore difeso. Conviene difendere i propri senatori e ostacolare chi è in testa.",
	"cavalieri": "Un [b]cavaliere[/b] vale un voto e un talento a turno per sempre. Si attira con 1d6 + talenti spesi ≥ 6. Spremere i cavalieri dà subito denaro ma li perdi.",
	"talenti_cav": "Serve 1d6 + talenti ≥ 6: con 2 talenti riesci con 4, 5 o 6 sul dado (metà delle volte), con 3 talenti due volte su tre.",
	"giochi": "I [b]giochi[/b] calmano il popolo e rendono popolare chi li offre: utile soprattutto per il Console di Roma, che fa il discorso alla popolazione.",
	"asta": "Con meno di sei fazioni le iniziative in più vanno all'asta: un'iniziativa vale una carta in più e un'altra persuasione.",
	"consoli": "Presiedi il Senato: proponi due [b]consoli[/b] (+5 Influenza ciascuno). Una coppia con un tuo senatore e uno di una fazione amica passa più facilmente. Una coppia respinta non si può ripresentare.",
	"roma_campo": "Il [b]Console di Roma[/b] presiede il Senato e fa il discorso al popolo (serve Popolarità); il [b]Console sul campo[/b] va in guerra per primo (serve Militare).",
	"dittatore": "Con 3 guerre attive o una molto forte si può nominare un [b]dittatore[/b]: +7 Influenza, porta in guerra il Maestro della cavalleria sommando i loro MIL, e le sue proposte non hanno veto.",
	"dittatore_ok": "Serve l'accordo di entrambi i consoli per nominare il dittatore.",
	"magister": "Il Maestro della cavalleria somma il suo MIL a quello del dittatore in battaglia.",
	"censore": "Il [b]Censore[/b] (un ex console) guadagna 5 Influenza e conduce i processi contro i corrotti.",
	"processo": "Un [b]processo minore[/b] toglie 5 Influenza, 5 Popolarità e le concessioni; un [b]processo maggiore[/b] (contro chi ha avuto una carica) manda a morte. L'accusato aggiunge la sua Influenza ai voti contro. Processa gli avversari quando hai i voti.",
	"accusatore": "L'accusatore guadagna metà dell'Influenza persa dall'accusato. Deve accettare.",
	"accusa_ok": "Fare da accusatore fa guadagnare Influenza, ma crea nemici.",
	"appello": "L'[b]appello al popolo[/b]: 2d6 + Popolarità. Con un risultato alto l'accusato guadagna voti o viene liberato; con 2 o meno la folla lo lincia.",
	"voto": "Ogni senatore a Roma vota con Oratoria + Cavalieri. Puoi votare sì, no, astenerti, comprare voti con i talenti personali o porre il [b]veto[/b] con un Tribuno. Pensa sia al tuo tornaconto sia alla salvezza di Roma: se la Repubblica cade, perdi anche tu.",
	"compra": "Ogni talento dei tuoi senatori a Roma vale un voto per questa votazione.",
	"governatore": "Il [b]governatore[/b] lascia Roma per 3 turni: niente voti in Senato, ma può prendere le spoglie della provincia. Mandare via un senatore avversario pesante è un classico.",
	"affari": "Gli [b]altri affari[/b]: prima pensa alle guerre attive (arruola e manda il Console sul campo con forze sufficienti, almeno 4-5 sopra la forza nemica), poi concessioni e leggi agrarie. Mandare in guerra chi presiede chiude il Senato.",
	"tribuno_proposta": "Hai un Tribuno: puoi usarlo per fare tu una proposta prima che il Senato chiuda.",
	"invia_leg": "La forza romana è legioni (le veterane contano doppio) + MIL del comandante, che non può superare le legioni. Si tirano 3d6 + differenza con il nemico: 14 o più è vittoria, 8-13 pareggio, 7 o meno sconfitta. Meglio avere almeno +5.",
	"invia_flo": "Servono almeno le [b]flotte di appoggio[/b] indicate sulla guerra. Se la guerra ha una flotta nemica, prima si combatte in mare con le flotte.",
	"rinforzo_leg": "Rinforzare un proconsole aumenta la sua forza per la prossima battaglia.",
	"rinforzo_flo": "Le flotte servono per l'appoggio e le battaglie navali.",
	"arruola_leg": "Ogni unità costa 10 talenti (di più con la carenza di uomini) e 2 a turno di mantenimento. Ogni guerra attiva costa 20 talenti a turno: non lasciare il tesoro vuoto, la bancarotta fa perdere tutti.",
	"arruola_flo": "Le flotte servono contro Cartagine e per appoggiare le spedizioni oltremare.",
	"conc_a": "La concessione si vota una sola volta per turno: dalla a un tuo senatore se hai i voti, o offrila a una fazione in cambio di appoggio.",
	"promotori": "Una [b]legge agraria[/b] calma il popolo e rende popolari i promotori; chi vota contro perde Popolarità. Due promotori della stessa fazione rischiano l'assassinio.",
	"promotore_ok": "Promuovere una legge agraria dà Popolarità.",
	"consenso": "Le forze proposte sono inferiori al nemico: il tuo senatore può rifiutare di partire.",
	"assassinio": "L'[b]assassinio[/b] è rischioso: con 2 o meno l'assassino è preso, muore e il tuo capo rischia un processo speciale. Serve soprattutto a fermare chi sta per diventare Console a vita.",
	"assassino": "Scegli un senatore sacrificabile.",
	"scarta": "Puoi tenere al massimo 5 carte in mano.",
	"riscatto": "Se non paghi, il prigioniero muore quando la guerra finisce.",
	"ribellione": "Ribellarsi è la via più audace: le legioni ti seguono con 5 o 6 sul dado (le veterane fedeli sempre). Se il Senato non ti manda contro nessuno, vinci; se perdi la guerra civile, la tua fazione perde i ribelli.",
	"offerta": "Una fazione ti offre talenti per il tuo voto. Se l'accordo è privato potrebbe non pagare...",
	"richiesta": "Una fazione artificiale ti chiede talenti per votare la tua proposta.",
	"tratta": "Prima del voto puoi trattare: scegli una fazione e offrile talenti per il suo sì. Le fazioni artificiali dicono se sono favorevoli, contrarie o incerte.",
	"tratta_t": "Un'offerta vicina a quanto la fazione perde con la proposta viene accettata.",
	"tratta_pub": "Pubblico: vincolante per tutti. Privato: nessuna garanzia, ma puoi non pagare...",
	"paga_privato": "Gli accordi privati non sono vincolanti: ma chi tradisce viene ricordato.",
	"tesoro": "La [b]redistribuzione[/b]: sposta i talenti fra i senatori e la cassa della fazione. La cassa difende dalle persuasioni e non si perde se muore un senatore. Puoi anche donare allo Stato: 10 talenti = +1 Influenza, 25 = +3, 50 = +7.",
	"alleanza": "Scegli la guerra che chiede la pace: di solito la più pericolosa.",
	"capomuore": "Scegli il capo nemico più pericoloso.",
	"abroga_chi": "Chi propone l'abrogazione perde Popolarità.",
	"contro_tribuno": "Un Tribuno ti ha bloccato? Con la [b]Concussione[/b] paghi 1d6 talenti e lo annulli; con l'[b]Assassinio di un Tribuno[/b] serve un pari sul dado e il tuo senatore perde Popolarità. Attento: chi ha la Folla incitata può vendicarsi.",
	"folla": "La [b]Folla incitata[/b] colpisce i senatori a Roma di chi ha appena eliminato un Tribuno: tanti gettoni quanti 1d6 più l'Oratoria del tuo miglior oratore.",
	"catilina": "Nomini la fazione colpevole della congiura: i suoi senatori rischiano la morte, ma il tuo HRAO perde Popolarità e quella fazione non lo dimenticherà.",
	"calpurnia": "La Legge Calpurnia permette di multare un governatore corrotto tornato a Roma: 1d6 talenti dal suo tesoro alla Banca.",
	"legato": "Con la Legge Vatinia il governatore può restare a Roma e votare in Senato, mentre un legato amministra la provincia.",
	"proscrizione": "Eliminare i cavalieri arricchisce il tuo HRAO, ma la tua fazione non potrà più attirarne e le altre avranno +1.",
	"gabinia": "Con la Legge Gabinia il comandante arruola legioni con i suoi talenti, subito prima della battaglia.",
	"scambio": "Nella Rivoluzione le carte si possono vendere: uno statista di una famiglia che hai un altro, o che solo un'altra fazione può giocare, vale talenti veri per chi lo compra.",
	"scambio_prezzo": "Chiedi abbastanza da guadagnarci, ma non più di quanto la carta valga per loro: altrimenti rifiutano.",
	"scambio_ok": "Compra se la carta ti serve davvero: uno statista della tua famiglia, una concessione redditizia, un Tribuno.",
	"coalizione": "Chi governa si divide cariche, concessioni e province. Restare fuori ti lascia senza spoglie, ma a volte serve per non far crescere un rivale.",
	"spoglia": "Scegli una spoglia a turno. Le cariche danno Influenza; puoi anche darle a un senatore di un'altra fazione, per esempio per far diventare Censore un rivale minore del capofila.",
	"assassinio_cfl": "Se riesce fermi il Console a vita; se l'assassino è preso il tuo capo rischia la vita.",
	"gov_ribelle": "Un governatore ribelle porta con sé guarnigione e forze provinciali. È una scommessa: se perde muore e la provincia torna nel Foro.",
	"gov_marcia": "Marciando su Roma puoi vincere battendo il Senato. Restando nella provincia sei più forte, ma vinci solo se il popolo si ribella o lo Stato fallisce.",
	"avvocato_ok": "Fare l'avvocato rende 3 Influenza se l'accusato è assolto e ne costa 3 se è condannato.",
	"prov_eserciti": "Gli eserciti difendono la provincia sulla terra; le flotte servono contro le guerre con forza navale.",
	"richiama_vet_n": "Le legioni sciolte tornano in servizio fedeli al loro generale: costano 10 talenti l'una e un punto di Oratoria e di Influenza.",
	"cleopatra": "Cleopatra con il comandante romano gli dà +3 Militare e 50 talenti, ma lo scandalo gli costa 5 Popolarità. Con l'Egitto rende la guerra più dura: conviene solo per frenare un rivale.",
	"manilia": "Con la Legge Manilia il comandante vittorioso può portare l'esercito contro un'altra guerra senza chiedere al Senato. Conviene solo se è nettamente più forte del nemico."}

static func testo(p: Dictionary) -> String:
	return TESTI.get(str(p.get("q", "")), "Leggi la domanda e scegli. Il pulsante [b]Consiglio[/b] evidenzia la scelta di un senatore esperto.")
