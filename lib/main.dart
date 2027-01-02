import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'comuni.dart';
import 'dashboard.dart';
import 'elenchi.dart';
import 'storico.dart';

final _navigatore = GlobalKey<NavigatorState>();

void main() => runApp(MaterialApp(
      title: 'Garage',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatore,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2457D6)),
      darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF2457D6), brightness: Brightness.dark),
      home: const Radice(),
    ));

class Radice extends StatefulWidget {
  const Radice({super.key});
  @override
  State<Radice> createState() => _RadiceState();
}

class _RadiceState extends State<Radice> {
  bool attesa = true, dentro = false;
  int pagina = 0;
  final utente = TextEditingController(), password = TextEditingController();

  @override
  void initState() {
    super.initState();
    api.onScaduta = () {
      _navigatore.currentState?.popUntil((r) => r.isFirst);
      if (mounted) setState(() => dentro = false);
    };
    esegui(() async => dentro = await api.avvia());
  }

  Future<void> esegui(Future<void> Function() azione) async {
    setState(() => attesa = true);
    try {
      await azione();
    } catch (e) {
      if (mounted) avviso(context, e);
    }
    if (mounted) setState(() => attesa = false);
  }

  Future<void> account(String scelta) async {
    if (scelta == 'esci') {
      await api.esci();
      setState(() {
        dentro = false;
        pagina = 0;
      });
      return;
    }
    await modulo(context, 'Cambia password', const [
      Campo('attuale', 'Password attuale', tipo: Tipo.password),
      Campo('nuova', 'Nuova password', tipo: Tipo.password),
    ], (v) async => api.chiama('PUT', '/password', v));
  }

  @override
  Widget build(BuildContext context) {
    if (attesa) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!dentro) return _schermatAccesso();

    final menu = PopupMenuButton<String>(
      icon: const Icon(Icons.account_circle),
      onSelected: account,
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'password', child: Text('Cambia password')),
        PopupMenuItem(value: 'esci', child: Text('Esci')),
      ],
    );

    // indici delle destinazioni (admin ha Utenti in più)
    // 0=Dashboard, 1=Storico, 2=Veicoli, 3=Utenti(solo admin)
    final destinations = [
      const NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
      const NavigationDestination(icon: Icon(Icons.local_gas_station_outlined), selectedIcon: Icon(Icons.local_gas_station), label: 'Storico'),
      const NavigationDestination(icon: Icon(Icons.directions_car_outlined), selectedIcon: Icon(Icons.directions_car), label: 'Veicoli'),
      if (api.admin)
        const NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group), label: 'Utenti'),
    ];

    final corpo = switch (pagina) {
      0 => Dashboard(menu: menu),
      1 => Storico(menu: menu),
      2 => Elenco(key: const ValueKey('v'), utenti: false, menu: menu),
      _ => Elenco(key: const ValueKey('u'), utenti: true, menu: menu),
    };

    // su tablet/desktop usa NavigationRail laterale
    final larghezza = MediaQuery.of(context).size.width;
    if (larghezza >= 600) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: pagina,
              onDestinationSelected: (i) => setState(() => pagina = i),
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selectedIcon ?? d.icon,
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: corpo),
          ],
        ),
      );
    }

    return Scaffold(
      body: corpo,
      bottomNavigationBar: NavigationBar(
        selectedIndex: pagina,
        onDestinationSelected: (i) => setState(() => pagina = i),
        destinations: destinations,
      ),
    );
  }

  Widget _schermatAccesso() => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(children: [
                const Icon(Icons.directions_car, size: 72),
                const SizedBox(height: 24),
                AutofillGroup(
                  child: Column(children: [
                    TextField(
                      controller: utente,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(labelText: 'Nome utente'),
                    ),
                    TextField(
                      controller: password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                  ]),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => esegui(() async {
                    TextInput.finishAutofillContext();
                    await api.accedi(utente.text.trim(), password.text);
                    password.clear();
                    pagina = 0;
                    dentro = true;
                  }),
                  child: const Text('Accedi'),
                ),
              ]),
            ),
          ),
        ),
      );
}
