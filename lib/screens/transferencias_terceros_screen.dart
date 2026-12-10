import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/theme_provider.dart';
import '../models/cuenta_ahorro_model.dart';
import '../services/cuentas_service.dart';
import '../services/nuevos_cu_service.dart';

class TransferenciasTercerosScreen extends StatefulWidget {
  const TransferenciasTercerosScreen({super.key});

  @override
  State<TransferenciasTercerosScreen> createState() =>
      _TransferenciasTercerosScreenState();
}

class _TransferenciasTercerosScreenState
    extends State<TransferenciasTercerosScreen> {
  final _cuentasService = CuentasService();
  final _api = NuevosCuService();
  final _destinoCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  final _glosaCtrl = TextEditingController();

  List<CuentaAhorro> _cuentas = [];
  int? _cuentaOrigenId;
  Map<String, dynamic>? _destinatario;
  Map<String, dynamic>? _miQr;
  Map<String, dynamic>? _comprobante;
  bool _loading = true;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarCuentas();
  }

  Future<void> _cargarCuentas() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _cuentasService.listarMisCuentas();
    if (!mounted) return;
    if (res.success) {
      final activas = res.cuentas.where((c) => c.status == 'ACTIVA').toList();
      setState(() {
        _cuentas = activas;
        _cuentaOrigenId =
            activas.isNotEmpty ? (_cuentaOrigenId ?? activas.first.id) : null;
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? 'No se pudieron cargar tus cuentas';
        _loading = false;
      });
    }
  }

  Future<void> _buscarDestinatario([String? numOverride]) async {
    final numero = (numOverride ?? _destinoCtrl.text).trim();
    if (numero.isEmpty) return;
    setState(() {
      _error = null;
      _destinatario = null;
    });
    try {
      final info = await _api.buscarDestinatario(numero);
      if (!mounted) return;
      setState(() => _destinatario = info);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _escanearQrConCamara() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _QrScannerScreen()),
    );
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map &&
          decoded['tipo'] == 'NEXACOOP_CUENTA_QR' &&
          decoded['numero_cuenta'] != null) {
        final numCuenta = decoded['numero_cuenta'].toString();
        _destinoCtrl.text = numCuenta;
        await _buscarDestinatario(numCuenta);
      } else {
        setState(() => _error = 'El QR escaneado no pertenece a una cuenta NexaCoop.');
      }
    } catch (_) {
      setState(() => _error = 'Código QR no válido para transferencia.');
    }
  }

  Future<void> _generarMiQr() async {
    if (_cuentaOrigenId == null) return;
    setState(() => _error = null);
    try {
      final qr = await _api.getMiCuentaQr(_cuentaOrigenId!);
      if (!mounted) return;
      setState(() => _miQr = qr);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _enviar() async {
    final monto = double.tryParse(_montoCtrl.text.trim());
    if (_cuentaOrigenId == null ||
        _destinoCtrl.text.trim().isEmpty ||
        monto == null ||
        monto <= 0) {
      setState(() => _error = 'Completa cuenta destino y monto válido.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
      _comprobante = null;
    });
    try {
      final res = await _api.transferirATercero(
        cuentaOrigenId: _cuentaOrigenId!,
        numeroCuentaDestino: _destinoCtrl.text.trim(),
        monto: monto,
        glosa: _glosaCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _comprobante = res;
        _montoCtrl.clear();
        _glosaCtrl.clear();
        _enviando = false;
      });
      _cargarCuentas();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _enviando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final accent = isDark ? AppColors.primary : AppColors.forestGreen;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: Text('Transferencias a Terceros & QR',
            style: GoogleFonts.manrope(fontSize: 17, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_error!, style: const TextStyle(color: Colors.red)),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cuenta Origen',
                          style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        initialValue: _cuentaOrigenId,
                        isExpanded: true,
                        items: _cuentas
                            .map((c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                      '${c.accountNumber} (${c.currency} ${c.availableBalance.toStringAsFixed(2)})'),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _cuentaOrigenId = v),
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _escanearQrConCamara,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('Escanear QR con cámara'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _destinoCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nro. Cuenta Destino',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _buscarDestinatario,
                            child: const Text('Verificar'),
                          ),
                        ],
                      ),
                      if (_destinatario != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Titular: ${_destinatario!['titular']}\nCuenta: ${_destinatario!['numero']} (${_destinatario!['moneda_codigo']})',
                            style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _montoCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Monto a transferir',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _glosaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Glosa / Concepto',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _enviando ? null : _enviar,
                          child: Text(_enviando
                              ? 'Transfiriendo...'
                              : 'Transferir a Socio'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _generarMiQr,
                          icon: const Icon(Icons.qr_code_2),
                          label: const Text('Generar mi QR para cobrar'),
                        ),
                      ),
                      if (_miQr != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(10),
                          child: QrImageView(
                            data: _miQr!['qr_payload'].toString(),
                            size: 180,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(
                                text: _miQr!['qr_payload'].toString()));
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Payload QR copiado')));
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copiar datos QR'),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_comprobante != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Transferencia exitosa\nDestino: ${_comprobante!['titular_destino']} (${_comprobante!['numero_cuenta_destino']})\nMonto: ${_comprobante!['monto']}',
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _QrScannerScreen extends StatefulWidget {
  const _QrScannerScreen();

  @override
  State<_QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<_QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Escanear QR de Cuenta')),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (_handled) return;
              for (final barcode in capture.barcodes) {
                final val = barcode.rawValue;
                if (val != null && val.isNotEmpty) {
                  _handled = true;
                  Navigator.of(context).pop(val);
                  return;
                }
              }
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.greenAccent, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const Positioned(
            bottom: 32,
            left: 24,
            right: 24,
            child: Card(
              color: Colors.black87,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Apunta la cámara al código QR de la cuenta destino',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
