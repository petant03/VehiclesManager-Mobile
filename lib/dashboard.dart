import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'comuni.dart';

String _fmt(dynamic v, {int? dec, String suffisso = ''}) {
  if (v == null) return '–';
  final n = (v as num).toDouble();
  final s = dec != null ? n.toStringAsFixed(dec) : n.toStringAsFixed(0);
  return '${s.replaceAll('.', ',')}$suffisso';
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key, required this.menu});
  final Widget menu;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  List _veicoli = [];
  int? _scelto; // null = tutti
  Map<String, dynamic> _dati = {};
  bool _caricamento = true;

  @override
  void initState() {
    super.initState();
    _inizializza();
  }

  Future<void> _inizializza() async {
    try {
      final v = await api.chiama('GET', '/veicoli') as List;
      if (mounted) {
        setState(() => _veicoli = v);
        await _carica();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _caricamento = false);
        avviso(context, e);
      }
    }
  }

  Future<void> _carica() async {
    setState(() => _caricamento = true);
    try {
      final qs = _scelto == null ? '' : '?veicoloId=$_scelto';
      final d = (await api.chiama('GET', '/dashboard$qs') as Map).cast<String, dynamic>();
      if (mounted) setState(() { _dati = d; _caricamento = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _caricamento = false);
        avviso(context, e);
      }
    }
  }

  void _seleziona(int? id) {
    setState(() => _scelto = id);
    _carica();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final larghezza = MediaQuery.of(context).size.width;
    // 2 colonne su schermi larghi (tablet/desktop), 1 su phone stretto
    final colonneKpi = larghezza >= 600 ? 3 : 2;

    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard'), actions: [widget.menu]),
      body: RefreshIndicator(
        onRefresh: _carica,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ── filtro veicolo ──────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ChipVeicolo(
                        label: 'Tutti',
                        attivo: _scelto == null,
                        onTap: () => _seleziona(null),
                      ),
                      for (final v in _veicoli.where((v) => v['eliminato'] != true))
                        _ChipVeicolo(
                          label: v['targa'] as String,
                          attivo: _scelto == v['id'],
                          onTap: () => _seleziona(v['id'] as int),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            if (_caricamento)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              // ── riga 1: spesa ───────────────────────────────────────
              _SliverTitoloSezione('Spesa (€)'),
              _SliverGrigliaTre(
                colonne: colonneKpi,
                voci: [
                  _Kpi('Questo mese', _fmt(_dati['spesaMese'], dec: 0, suffisso: ' €'), cs),
                  _Kpi("Quest'anno",  _fmt(_dati['spesaAnno'],  dec: 0, suffisso: ' €'), cs),
                  _Kpi('Totale storico', _fmt(_dati['spesaTotale'], dec: 0, suffisso: ' €'), cs),
                ],
              ),

              // ── riga 2: litri ───────────────────────────────────────
              _SliverTitoloSezione('Litri'),
              _SliverGrigliaTre(
                colonne: colonneKpi,
                voci: [
                  _Kpi('Questo mese', _fmt(_dati['litriMese'],   dec: 0, suffisso: ' L'), cs),
                  _Kpi("Quest'anno",  _fmt(_dati['litriAnno'],   dec: 0, suffisso: ' L'), cs),
                  _Kpi('Totale storico', _fmt(_dati['litriTotali'], dec: 0, suffisso: ' L'), cs),
                ],
              ),

              // ── riga 3: medie ───────────────────────────────────────
              _SliverTitoloSezione('Medie (totale storico)'),
              _SliverGrigliaTre(
                colonne: colonneKpi,
                voci: [
                  _Kpi('L/100 km',   _fmt(_dati['consumoMedio'], dec: 1), cs),
                  _Kpi('€/litro',    _fmt(_dati['prezzoMedio'],  dec: 3, suffisso: ' €'), cs),
                  _Kpi('Km per rifornimento', _fmt(_dati['kmMedi'], dec: 0, suffisso: ' km'), cs),
                ],
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── widget interni ────────────────────────────────────────────────────────────

class _ChipVeicolo extends StatelessWidget {
  const _ChipVeicolo({required this.label, required this.attivo, required this.onTap});
  final String label;
  final bool attivo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: attivo,
        onSelected: (_) => onTap(),
        selectedColor: cs.primaryContainer,
        checkmarkColor: cs.onPrimaryContainer,
        labelStyle: TextStyle(
          fontWeight: attivo ? FontWeight.bold : FontWeight.normal,
          color: attivo ? cs.onPrimaryContainer : null,
        ),
      ),
    );
  }
}

Widget _SliverTitoloSezione(String titolo) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(titolo,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );

class _SliverGrigliaTre extends StatelessWidget {
  const _SliverGrigliaTre({required this.voci, required this.colonne});
  final List<Widget> voci;
  final int colonne;

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: colonne,
            mainAxisExtent: 80,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          delegate: SliverChildListDelegate(voci),
        ),
      );
}

Widget _Kpi(String etichetta, String valore, ColorScheme cs) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(etichetta,
              style: TextStyle(fontSize: 11, color: cs.onPrimaryContainer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(valore,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: cs.onPrimaryContainer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
