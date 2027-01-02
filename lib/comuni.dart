import 'package:material_ui/material_ui.dart';
import 'api.dart';

const rossoSfondo = Color(0xFFF8D7DA), rossoTesto = Color(0xFF842029);

class Col {
  const Col(this.titolo, this.larghezza, this.priorita, this.valore, {this.colore});
  final String titolo;
  final double larghezza;
  final int priorita;
  final String Function(Map r) valore;
  final Color? Function(Map r)? colore;
}

/// Intestazione fissa, righe scorrevoli, colonne in base alla larghezza.
class Tabella extends StatelessWidget {
  const Tabella({super.key, required this.colonne, required this.righe,
      required this.onTocco, required this.onAggiorna, this.eliminata});
  final List<Col> colonne;
  final List righe;
  final void Function(Map r) onTocco;
  final Future<void> Function() onAggiorna;
  final bool Function(Map r)? eliminata;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, spazio) {
        var usata = 0.0;
        final scelte = <Col>{};
        for (final c in [...colonne]..sort((a, b) => a.priorita - b.priorita)) {
          if (usata + c.larghezza > spazio.maxWidth && scelte.isNotEmpty) break;
          usata += c.larghezza;
          scelte.add(c);
        }
        final visibili = colonne.where(scelte.contains).toList();
        final tema = Theme.of(context).colorScheme;

        Widget riga(String Function(Col c) testo, Color? sfondo, TextStyle? Function(Col c) stile) =>
            Container(
              decoration: BoxDecoration(color: sfondo,
                  border: Border(bottom: BorderSide(color: tema.outlineVariant))),
              child: Row(children: [
                for (final c in visibili)
                  Expanded(
                    flex: c.larghezza.round(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                      child: FittedBox(fit: BoxFit.scaleDown,
                          child: Text(testo(c), style: stile(c))),
                    ),
                  ),
              ]),
            );

        return Column(children: [
          riga((c) => c.titolo, tema.primaryContainer,
              (c) => TextStyle(fontWeight: FontWeight.bold, color: tema.onPrimaryContainer)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: onAggiorna,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: righe.length,
                itemBuilder: (context, i) {
                  final Map r = righe[i];
                  final via = eliminata?.call(r) ?? r['eliminato'] == true;
                  return InkWell(
                    onTap: () => onTocco(r),
                    child: riga((c) => c.valore(r), via ? rossoSfondo : null,
                        (c) => TextStyle(color: via ? rossoTesto : c.colore?.call(r))),
                  );
                },
              ),
            ),
          ),
        ]);
      });
}

void avviso(BuildContext context, Object e) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messaggio(e))));

Future<bool> conferma(BuildContext context, String domanda) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text(domanda), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Conferma')),
      ]),
    ) ?? false;

/// Scheda di dettaglio con eventuali azioni.
void dettaglio(BuildContext context, Map<String, String> voci, Map<String, VoidCallback> azioni) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
      for (final v in voci.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(v.key)),
            Flexible(child: Text(v.value, style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
        ),
      for (final a in azioni.entries)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FilledButton.tonal(
              onPressed: () { Navigator.pop(c); a.value(); }, child: Text(a.key)),
        ),
    ]),
  );
}

enum Tipo { testo, numero, password, data }

class Campo {
  const Campo(this.chiave, this.etichetta, {this.tipo = Tipo.testo, this.iniziale = '', this.scelte});
  final String chiave, etichetta, iniziale;
  final Tipo tipo;
  final List<String>? scelte;
}

/// Modulo generico. Restituisce true se ha salvato.
Future<bool> modulo(BuildContext context, String titolo, List<Campo> campi,
        Future<void> Function(Map<String, String> v) salva) async =>
    await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _Modulo(titolo, campi, salva))) ?? false;

double? numero(String s) {
  if (s.trim().isEmpty) return null;
  return double.tryParse(s.trim().replaceAll(',', '.')) ?? (throw Errore('Numero non valido: $s'));
}

class _Modulo extends StatefulWidget {
  const _Modulo(this.titolo, this.campi, this.salva);
  final String titolo;
  final List<Campo> campi;
  final Future<void> Function(Map<String, String>) salva;
  @override
  State<_Modulo> createState() => _ModuloState();
}

class _ModuloState extends State<_Modulo> {
  late final valori = {for (final c in widget.campi) c.chiave: TextEditingController(text: c.iniziale)};
  bool occupato = false;

  @override
  void dispose() {
    for (final c in valori.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> invia() async {
    setState(() => occupato = true);
    try {
      await widget.salva({for (final e in valori.entries) e.key: e.value.text});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => occupato = false);
      avviso(context, e);
    }
  }

  Widget campo(Campo c) {
    final ctrl = valori[c.chiave]!;
    final stile = InputDecoration(labelText: c.etichetta, border: const OutlineInputBorder());
    if (c.scelte != null) {
      return DropdownButtonFormField<String>(
        initialValue: ctrl.text,
        decoration: stile,
        items: [for (final s in c.scelte!) DropdownMenuItem(value: s, child: Text(s))],
        onChanged: (v) => ctrl.text = v!,
      );
    }
    return TextField(
      controller: ctrl,
      decoration: stile,
      obscureText: c.tipo == Tipo.password,
      readOnly: c.tipo == Tipo.data,
      keyboardType: c.tipo == Tipo.numero
          ? const TextInputType.numberWithOptions(decimal: true) : null,
      onTap: c.tipo != Tipo.data ? null : () async {
        final d = await showDatePicker(context: context,
            initialDate: DateTime.parse(ctrl.text),
            firstDate: DateTime(2000), lastDate: DateTime(2100));
        if (d != null) ctrl.text = d.toIso8601String().substring(0, 10);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titolo)),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            for (final c in widget.campi)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: campo(c)),
            FilledButton(onPressed: occupato ? null : invia, child: const Text('Salva')),
          ]),
        ),
      );
}
