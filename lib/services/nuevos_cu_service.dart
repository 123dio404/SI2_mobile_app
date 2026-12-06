import 'dart:convert';
import 'package:http/http.dart' as http;
import 'mock_auth_service.dart';

class NuevosCuService {
  Map<String, String> _headers() {
    final token = AuthService.tokenJWT;
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  String _extractError(http.Response res, String fallback) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return '$fallback (${res.statusCode})';
  }

  // CU-N1: Transferencias a terceros y QR
  Future<Map<String, dynamic>> getMiCuentaQr(int cuentaId) async {
    final res = await http.get(
      Uri.parse('${AuthService.baseUrl}/ahorros/cuentas/$cuentaId/qr'),
      headers: _headers(),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al generar QR'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> buscarDestinatario(String numero) async {
    final uri = Uri.parse('${AuthService.baseUrl}/ahorros/destinatario/buscar')
        .replace(queryParameters: {'numero': numero.trim()});
    final res = await http.get(uri, headers: _headers());
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Cuenta destino no encontrada'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> transferirATercero({
    required int cuentaOrigenId,
    required String numeroCuentaDestino,
    required double monto,
    String? glosa,
  }) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/ahorros/transferencias/terceros'),
      headers: _headers(),
      body: jsonEncode({
        'cuenta_origen_id': cuentaOrigenId,
        'numero_cuenta_destino': numeroCuentaDestino.trim(),
        'monto': monto,
        if (glosa != null && glosa.trim().isNotEmpty) 'glosa': glosa.trim(),
      }),
    );
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(_extractError(res, 'No se pudo realizar la transferencia'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // CU-N2: Metas de ahorro
  Future<List<Map<String, dynamic>>> listarMetas() async {
    final res = await http.get(
      Uri.parse('${AuthService.baseUrl}/socio/metas-ahorro'),
      headers: _headers(),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al listar metas'));
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> crearMeta({
    required int cuentaAhorroId,
    required String nombre,
    required String categoria,
    required double montoObjetivo,
    required double aportePeriodico,
    required String frecuencia,
    required String fechaObjetivo,
  }) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/socio/metas-ahorro'),
      headers: _headers(),
      body: jsonEncode({
        'cuenta_ahorro_id': cuentaAhorroId,
        'nombre': nombre,
        'categoria': categoria,
        'monto_objetivo': montoObjetivo,
        'aporte_periodico': aportePeriodico,
        'frecuencia': frecuencia,
        'fecha_objetivo': fechaObjetivo,
      }),
    );
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al crear meta'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> aportarMeta(int metaId, double monto) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/socio/metas-ahorro/$metaId/aportar'),
      headers: _headers(),
      body: jsonEncode({'monto': monto}),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al aportar a la meta'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> liberarMeta(int metaId) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/socio/metas-ahorro/$metaId/liberar'),
      headers: _headers(),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al liberar fondos'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // CU-N3: Turnos digitales con QR
  Future<List<Map<String, dynamic>>> listarTurnos() async {
    final res = await http.get(
      Uri.parse('${AuthService.baseUrl}/socio/turnos'),
      headers: _headers(),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al cargar turnos'));
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> reservarTurno({
    required String area,
    required String motivo,
  }) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/socio/turnos'),
      headers: _headers(),
      body: jsonEncode({'area': area, 'motivo': motivo}),
    );
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al reservar turno'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> cancelarTurno(int turnoId) async {
    final res = await http.post(
      Uri.parse('${AuthService.baseUrl}/socio/turnos/$turnoId/cancelar'),
      headers: _headers(),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Error al cancelar turno'));
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
