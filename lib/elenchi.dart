import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'comuni.dart';

/// Pagina comune a Veicoli e Utenti.
class Elenco extends StatefulWidget {
  const Elenco({super.key, required this.utenti, required this.menu});
  final bool utenti;
  final Widget menu;
  @override
  State<Elenco> createState() => _ElencoState();
}

class _ElencoState extends State<Elenco> {
  List righe = [];
  bool mostra = false;
  String get tipo => widget.utenti ? 'utenti' : 'veicoli';

  @override
  void initState() {
    super.initState();
    carica();
  }

  Future<void> carica() async {
    try {
      final r = await api.chiama('GET', '/$tipo?eliminati=$mostra') as List;
      if (mounted) setState(() => righe = r);
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  List<Campo> get _campiVeicolo => const [
        Campo('descrizione', 'Descrizione'),
        Campo('targa', 'Targa'),
        Campo('carburante', 'Alimentazione',
            iniziale: 'Benzina', scelte: ['Benzina', 'Gasolio', 'Ibrida']),
      ];

  Future<void> nuovo() async {
    final campi = widget.utenti
        ? const [
            Campo('username', 'Nome utente'),
            Campo('password', 'Password (almeno 8 caratteri)', tipo: Tipo.password),
            Campo('ruolo', 'Ruolo', iniziale: 'user', scelte: ['user', 'admin']),
          ]
        : _campiVeicolo;
    final ok = await modulo(context, widget.utenti ? 'Nuovo utente' : 'Nuovo veicolo', campi,
        (v) async => api.chiama('POST', '/$tipo', v));
    if (ok) await carica();
  }

  Future<void> modifica(Map r) async {
    // solo per veicoli
    final campi = [
      Campo('descrizione', 'Descrizione', iniziale: r['descrizione'] ?? ''),
      Campo('targa', 'Targa', iniziale: r['targa'] ?? ''),
      Campo('carburante', 'Alimentazione',
          iniziale: r['carburante'] ?? 'Benzina',
          scelte: const ['Benzina', 'Gasolio', 'Ibrida']),
    ];
    final ok = await modulo(context, 'Modifica veicolo', campi,
        (v) async => api.chiama('PUT', '/veicoli/${r['id']}', v));
    if (ok) await carica();
  }

  Future<void> imposta(Map r, bool elimina) async {
    if (elimina && !await conferma(context, 'Confermi l\'eliminazione?')) return;
    try {
      await api.chiama(elimina ? 'DELETE' : 'POST',
          '/$tipo/${r['id']}${elimina ? '' : '/ripristina'}');
      await carica();
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  void apri(Map r) => dettaglio(context, {
        'ID': '${r['id']}',
        if (widget.utenti) ...{
          'Nome utente': r['username'],
          'Ruolo': r['ruolo'],
        } else ...{
          'Targa': r['targa'],
          'Descrizione': r['descrizione'],
          'Alimentazione': r['carburante'],
        },
      }, {
        if (api.admin && !widget.utenti && r['eliminato'] != true)
          'Modifica': () => modifica(r),
        if (api.admin && r['eliminato'] != true) 'Elimina': () => imposta(r, true),
        if (api.admin && r['eliminato'] == true) 'Ripristina': () => imposta(r, false),
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.utenti ? 'Utenti' : 'Veicoli'), actions: [
          if (api.admin) IconButton(icon: const Icon(Icons.add), onPressed: nuovo),
          widget.menu,
        ]),
        body: Column(children: [
          if (api.admin)
            SwitchListTile(
                dense: true,
                title: const Text('Vedi eliminati'),
                value: mostra,
                onChanged: (v) {
                  setState(() => mostra = v);
                  carica();
                }),
          Expanded(
            child: Tabella(
              colonne: widget.utenti
                  ? [
                      Col('Nome', 180, 0, (r) => r['username']),
                      Col('Ruolo', 100, 1, (r) => r['ruolo']),
                    ]
                  : [
                      Col('Targa', 90, 0, (r) => r['targa']),
                      Col('Descrizione', 160, 1, (r) => r['descrizione']),
                      Col('Alimentazione', 110, 2, (r) => r['carburante']),
                    ],
              righe: righe,
              onTocco: apri,
              onAggiorna: carica,
            ),
          ),
        ]),
      );
}
