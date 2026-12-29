import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class Errore implements Exception {
  Errore(this.testo);
  final String testo;
}

String messaggio(Object e) => e is Errore ? e.testo : 'Server non raggiungibile.';

final api = Api();

class Api {
  static const base = String.fromEnvironment('API',
      defaultValue: 'https://vehicles.antoninimatteo.it');
  final _cassetto = const FlutterSecureStorage();
  String? _access, _refresh;
  bool admin = false;
  void Function()? onScaduta;

  Future<http.Response> _invia(String metodo, String path, Object? corpo) async {
    final r = http.Request(metodo, Uri.parse('$base/api$path'));
    if (_access != null) r.headers['Authorization'] = 'Bearer $_access';
    if (corpo != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(corpo);
    }
    final risposta = await r.send().timeout(const Duration(seconds: 15));
    return http.Response.fromStream(risposta);
  }

  Future<dynamic> chiama(String metodo, String path, [Object? corpo]) async {
    var r = await _invia(metodo, path, corpo);
    if (r.statusCode == 401 && path != '/login') {
      if (await _rinnova()) r = await _invia(metodo, path, corpo);
      if (r.statusCode == 401) {
        await esci();
        onScaduta?.call();
      }
    }
    if (r.statusCode == 429) throw Errore('Troppi tentativi, riprova tra qualche minuto.');
    dynamic json;
    if (r.bodyBytes.isNotEmpty) {
      try {
        json = jsonDecode(utf8.decode(r.bodyBytes));
      } on FormatException {
        throw Errore('Risposta inattesa dal server (${r.statusCode}). Controlla Cloudflare Access.');
      }
    }
    if (r.statusCode >= 300) {
      throw Errore(json is Map && json['errore'] != null ? json['errore'] : 'Errore ${r.statusCode}');
    }
    return json;
  }

  Future<void> _salva(dynamic j) async {
    _access = j['accessToken'];
    _refresh = j['refreshToken'];
    await _cassetto.write(key: 'refresh', value: _refresh);
  }

  Future<bool> _rinnova() async {
    if (_refresh == null) return false;
    _access = null;
    final r = await _invia('POST', '/refresh', {'refreshToken': _refresh});
    if (r.statusCode == 401) return false;
    if (r.statusCode != 200) throw Errore('Server non disponibile (${r.statusCode}).');
    await _salva(jsonDecode(r.body));
    return true;
  }

  Future<void> _chiSono() async => admin = (await chiama('GET', '/me'))['ruolo'] == 'admin';

  Future<bool> avvia() async {
    _refresh = await _cassetto.read(key: 'refresh');
    if (!await _rinnova()) return false;
    await _chiSono();
    return true;
  }

  Future<void> accedi(String utente, String password) async {
    _access = null;
    await _salva(await chiama('POST', '/login', {'username': utente, 'password': password}));
    await _chiSono();
  }

  Future<void> esci() async {
    _access = _refresh = null;
    await _cassetto.delete(key: 'refresh');
  }
}
