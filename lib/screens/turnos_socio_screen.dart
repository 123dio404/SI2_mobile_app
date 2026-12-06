import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/theme_provider.dart';
import '../services/nuevos_cu_service.dart';

class TurnosSocioScreen extends StatefulWidget {
  const TurnosSocioScreen({super.key});

  @override
  State<TurnosSocioScreen> createState() => _TurnosSocioScreenState();
}

class _TurnosSocioScreenState extends State<TurnosSocioScreen> {
  final _api = NuevosCuService();
  final _motivoCtrl = TextEditingController();
  String _area = 'CAJA';
  List<Map<String, dynamic>> _turnos = [];
  bool _loading = true;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.listarTurnos();
      if (!mounted) return;
      setState(() {
        _turnos = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _reservar() async {
    if (_motivoCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Ingresa el motivo de atención.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await _api.reservarTurno(area: _area, motivo: _motivoCtrl.text.trim());
      _motivoCtrl.clear();
      if (!mounted) return;
      setState(() => _enviando = false);
      _cargar();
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
        title: Text('Turnos en Agencia (QR)',
            style: GoogleFonts.manrope(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(onPressed: _cargar, icon: const Icon(Icons.refresh)),
        ],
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
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _area,
                        items: const [
                          DropdownMenuItem(
                              value: 'CAJA', child: Text('Caja / Ventanilla')),
                          DropdownMenuItem(
                              value: 'OFICIAL_CREDITO',
                              child: Text('Oficial de Crédito')),
                        ],
                        onChanged: (v) => setState(() => _area = v ?? 'CAJA'),
                        decoration: const InputDecoration(
                          labelText: 'Área de atención',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _motivoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de visita',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _enviando ? null : _reservar,
                          child: Text(_enviando
                              ? 'Generando...'
                              : 'Sacar Ficha Digital'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ..._turnos.map((t) {
                  final estado = t['estado'].toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${t['codigo_ticket']} · $estado',
                                  style: GoogleFonts.manrope(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: accent)),
                              Text('${t['area']} — ${t['motivo']}',
                                  style: GoogleFonts.dmSans(fontSize: 12)),
                              if (estado == 'EN_ESPERA')
                                Text(
                                    'En fila delante: ${t['posicion_en_cola']}',
                                    style: const TextStyle(fontSize: 12)),
                              if (estado == 'EN_ATENCION')
                                Text('Pasa a: ${t['ventanilla'] ?? 'Ventanilla'}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green)),
                              if (estado == 'EN_ESPERA')
                                TextButton(
                                  onPressed: () async {
                                    await _api.cancelarTurno(t['id'] as int);
                                    _cargar();
                                  },
                                  child: const Text('Cancelar turno',
                                      style: TextStyle(color: Colors.red)),
                                ),
                            ],
                          ),
                        ),
                        if (t['qr_payload'] != null)
                          Container(
                            color: Colors.white,
                            padding: const EdgeInsets.all(4),
                            child: QrImageView(
                              data: t['qr_payload'].toString(),
                              size: 86,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
