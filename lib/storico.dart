import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'comuni.dart';

String _num(dynamic v, [int? decimali]) => v == null
    ? '–'
    : (decimali != null ? (v as num).toStringAsFixed(decimali) : '$v'.replaceAll(RegExp(r'\.0$'), ''))
        .replaceAll('.', ',');

String _data(String iso) => '${iso.substring(8)}/${iso.substring(5, 7)}/${iso.substring(2, 4)}';

String _reale(Map r) =>
    r['autonomia'] == null ? '–' : _num(r['autonomia'] - (r['riserva'] ?? 0));

final _colonne = [
  Col('Data', 80, 0, (r) => _data(r['data'])),
  Col('Euro', 55, 1, (r) => _num(r['euro'])),
  Col('€/l', 60, 5, (r) => _num(r['prezzo'], 3)),
  Col('Litri', 60, 6, (r) => _num(r['litri'], 2)),
  Col('Auton.', 65, 7, (r) => _num(r['autonomia'])),
  Col('Riserva', 65, 8, (r) => _num(r['riserva'])),
  Col('Reale', 60, 9, _reale),
  Col('Km', 55, 2, (r) => _num(r['km'])),
  Col('Delta', 60, 3, (r) => r['delta'] == null ? 'corso' : _num(r['delta']),
      colore: (r) => r['delta'] == null ? null : (r['delta'] < 0 ? Colors.red : Colors.green)),
  Col('L/100', 60, 4, (r) => _num(r['consumo'])),
  Col('Note', 120, 10, (r) => r['note']),
];

class Storico extends StatefulWidget {
  const Storico({super.key, required this.menu});
  final Widget menu;
  @override
  State<Storico> createState() => _StoricoState();
}

class _StoricoState extends State<Storico> {
  List veicoli = [], righe = [];
  int? scelto;
  bool mostra = false;

  String _spesa(String periodo) {
    final ora = DateTime.now();
    final totale = righe
        .where((r) => r['eliminato'] != true)
        .where((r) {
          final d = DateTime.parse(r['data']);
          return periodo == 'mese'
              ? d.year == ora.year && d.month == ora.month
              : d.year == ora.year;
        })
        .fold<double>(0, (s, r) => s + ((r['euro'] as num?) ?? 0).toDouble());
    return totale == 0 ? '–' : totale.toStringAsFixed(2).replaceAll('.', ',');
  }

  Map? get veicolo => veicoli.where((v) => v['id'] == scelto).firstOrNull;
  bool get veicoloVia => veicolo?['eliminato'] == true;

  @override
  void initState() {
    super.initState();
    carica();
  }

  Future<void> carica() async {
    try {
      final q = '?eliminati=$mostra';
      final v = await api.chiama('GET', '/veicoli$q') as List;
      var id = scelto;
      if (!v.any((x) => x['id'] == id)) id = v.isEmpty ? null : v.first['id'];
      final r = id == null ? [] : await api.chiama('GET', '/veicoli/$id/rifornimenti$q') as List;
      if (mounted) setState(() { veicoli = v; scelto = id; righe = r.reversed.toList(); });
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  Future<void> scheda([Map? r]) async {
    // righe è dalla più recente: il pieno da chiudere è la prima non eliminata
    final ultimo = r == null ? righe.where((x) => x['eliminato'] != true).firstOrNull : null;
    final chiudi = ultimo != null && ultimo['km'] == null;
    String t(String k, [String vuoto = '']) => r?[k] == null ? vuoto : _num(r![k]);
    Campo n(String k, String e, [String vuoto = '']) =>
        Campo(k, e, tipo: Tipo.numero, iniziale: t(k, vuoto));
    final salvato = await modulo(context,
        '${r == null ? 'Rifornimento' : 'Modifica'} ${veicolo!['targa']}', [
      if (chiudi) const Campo('kmPrecedente', 'Km fatti col pieno precedente', tipo: Tipo.numero),
      if (chiudi) const Campo('consumoPrecedente', 'L/100 km del pieno precedente', tipo: Tipo.numero),
      Campo('data', 'Data', tipo: Tipo.data,
          iniziale: r?['data'] ?? DateTime.now().toIso8601String().substring(0, 10)),
      n('euro', 'Euro', '50'),
      n('prezzo', '€/litro'),
      n('autonomia', 'Autonomia'),
      n('riserva', 'Riserva'),
      if (r != null) n('km', 'Km fatti'),
      if (r != null) n('consumo', 'L/100 km'),
      Campo('note', 'Note', iniziale: r?['note'] ?? ''),
    ], (v) async {
      final corpo = {
        'veicoloId': scelto,
        'data': v['data'],
        'note': v['note'],
        'euro': numero(v['euro']!) ?? 0,
        'prezzo': numero(v['prezzo']!) ?? 0,
        for (final k in ['autonomia', 'riserva', 'km', 'consumo', 'kmPrecedente', 'consumoPrecedente'])
          k: numero(v[k] ?? ''),
      };
      await api.chiama(r == null ? 'POST' : 'PUT',
          r == null ? '/rifornimenti' : '/rifornimenti/${r['id']}', corpo);
    });
    if (salvato) await carica();
  }

  Future<void> imposta(Map r, bool elimina) async {
    if (elimina && !await conferma(context, 'Eliminare il rifornimento?')) return;
    try {
      await api.chiama(elimina ? 'DELETE' : 'POST',
          '/rifornimenti/${r['id']}${elimina ? '' : '/ripristina'}');
      await carica();
    } catch (e) {
      if (mounted) avviso(context, e);
    }
  }

  void apri(Map r) => dettaglio(context, {
        'Data': _data(r['data']),
        'Euro': _num(r['euro'], 2),
        '€/litro': _num(r['prezzo'], 3),
        'Litri': _num(r['litri'], 2),
        'Autonomia': _num(r['autonomia']),
        'Riserva': _num(r['riserva']),
        'Autonomia reale': _reale(r),
        'Km fatti': _num(r['km']),
        'Delta': r['delta'] == null ? 'in corso' : _num(r['delta']),
        'L/100 km': _num(r['consumo']),
        'Note': r['note'],
      }, {
        if (api.admin && !veicoloVia && r['eliminato'] != true) 'Modifica': () => scheda(r),
        if (api.admin && !veicoloVia && r['eliminato'] != true) 'Elimina': () => imposta(r, true),
        if (api.admin && !veicoloVia && r['eliminato'] == true) 'Ripristina': () => imposta(r, false),
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Storico'), actions: [
          if (veicolo != null && !veicoloVia)
            IconButton(icon: const Icon(Icons.add), tooltip: 'Ho fatto rifornimento', onPressed: scheda),
          widget.menu,
        ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButton<int>(
              isExpanded: true,
              value: scelto,
              hint: const Text('Nessun veicolo'),
              items: [
                for (final v in veicoli)
                  DropdownMenuItem(value: v['id'] as int, child: Text(
                      '${v['targa']}, ${v['descrizione']}${v['eliminato'] ? ' (eliminato)' : ''}',
                      overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (id) { setState(() { scelto = id; righe = []; }); carica(); },
            ),
          ),
          if (api.admin)
            SwitchListTile(dense: true, title: const Text('Vedi eliminati'), value: mostra,
                onChanged: (v) { setState(() => mostra = v); carica(); }),
          if (righe.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LayoutBuilder(builder: (context, c) {
                // su schermi larghi metti le statistiche in fila, su piccoli wrap
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: c.maxWidth >= 400
                          ? (c.maxWidth - 8) / 2
                          : c.maxWidth,
                      child: _Statistica('Questo mese', '${_spesa('mese')} €'),
                    ),
                    SizedBox(
                      width: c.maxWidth >= 400
                          ? (c.maxWidth - 8) / 2
                          : c.maxWidth,
                      child: _Statistica("Quest'anno", '${_spesa('anno')} €'),
                    ),
                  ],
                );
              }),
            ),
          Expanded(
            child: Tabella(colonne: _colonne, righe: righe, onTocco: apri, onAggiorna: carica,
                eliminata: (r) => veicoloVia || r['eliminato'] == true),
          ),
        ]),
      );
}

class _Statistica extends StatelessWidget {
  const _Statistica(this.etichetta, this.valore);
  final String etichetta, valore;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(etichetta, style: TextStyle(fontSize: 11, color: cs.onPrimaryContainer)),
          Text(valore, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
        ]),
      ),
    );
  }
}
