import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/theme_provider.dart';
import '../models/cuenta_ahorro_model.dart';
import '../services/cuentas_service.dart';
import '../services/nuevos_cu_service.dart';

class MetasAhorroScreen extends StatefulWidget {
  const MetasAhorroScreen({super.key});

  @override
  State<MetasAhorroScreen> createState() => _MetasAhorroScreenState();
}

class _MetasAhorroScreenState extends State<MetasAhorroScreen> {
  final _api = NuevosCuService();
  final _cuentasService = CuentasService();

  List<Map<String, dynamic>> _metas = [];
  List<CuentaAhorro> _cuentas = [];
  bool _loading = true;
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
      final resCuentas = await _cuentasService.listarMisCuentas();
      final metas = await _api.listarMetas();
      if (!mounted) return;
      setState(() {
        _metas = metas;
        _cuentas = resCuentas.cuentas
            .where((c) => c.status == 'ACTIVA')
            .toList();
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

  Future<void> _abrirCrearDialog() async {
    if (_cuentas.isEmpty) return;
    final nombreCtrl = TextEditingController();
    final objCtrl = TextEditingController();
    final aporteCtrl = TextEditingController(text: '200');
    int cuentaId = _cuentas.first.id;
    String frecuencia = 'MENSUAL';
    final fecha = DateTime.now().add(const Duration(days: 180));
    final fechaStr =
        '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva Meta de Ahorro'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: cuentaId,
                isExpanded: true,
                items: _cuentas
                    .map((c) => DropdownMenuItem(
                        value: c.id, child: Text(c.accountNumber)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) cuentaId = v;
                },
                decoration: const InputDecoration(labelText: 'Cuenta'),
              ),
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre de la meta'),
              ),
              TextField(
                controller: objCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto objetivo'),
              ),
              TextField(
                controller: aporteCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Aporte periódico'),
              ),
              DropdownButtonFormField<String>(
                initialValue: frecuencia,
                items: const [
                  DropdownMenuItem(value: 'SEMANAL', child: Text('Semanal')),
                  DropdownMenuItem(value: 'MENSUAL', child: Text('Mensual')),
                ],
                onChanged: (v) {
                  if (v != null) frecuencia = v;
                },
                decoration: const InputDecoration(labelText: 'Frecuencia'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final obj = double.tryParse(objCtrl.text.trim()) ?? 0;
              final ap = double.tryParse(aporteCtrl.text.trim()) ?? 0;
              if (nombreCtrl.text.trim().isEmpty || obj <= 0) return;
              Navigator.pop(ctx);
              try {
                await _api.crearMeta(
                  cuentaAhorroId: cuentaId,
                  nombre: nombreCtrl.text.trim(),
                  categoria: 'CAPITAL_TRABAJO',
                  montoObjetivo: obj,
                  aportePeriodico: ap,
                  frecuencia: frecuencia,
                  fechaObjetivo: fechaStr,
                );
                _cargar();
              } catch (e) {
                if (mounted) {
                  setState(() =>
                      _error = e.toString().replaceFirst('Exception: ', ''));
                }
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  Future<void> _aportarDialog(int metaId) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aportar a la meta'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Monto a reservar'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim()) ?? 0;
              if (val <= 0) return;
              Navigator.pop(ctx);
              try {
                await _api.aportarMeta(metaId, val);
                _cargar();
              } catch (e) {
                if (mounted) {
                  setState(() =>
                      _error = e.toString().replaceFirst('Exception: ', ''));
                }
              }
            },
            child: const Text('Aportar'),
          ),
        ],
      ),
    );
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
        title: Text('Metas de Ahorro',
            style: GoogleFonts.manrope(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(onPressed: _cargar, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirCrearDialog,
        backgroundColor: accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Nueva Meta'),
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
                if (_metas.isEmpty)
                  const Center(child: Text('Aún no tienes metas de ahorro.')),
                ..._metas.map((m) {
                  final pct = ((m['progreso_pct'] as num?) ?? 0).toDouble();
                  final estado = m['estado'].toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(m['nombre'].toString(),
                                  style: GoogleFonts.manrope(
                                      fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                            Chip(label: Text(estado)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (pct / 100).clamp(0.0, 1.0),
                          color: accent,
                          minHeight: 8,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${m['moneda_codigo']} ${m['monto_actual']} / ${m['monto_objetivo']} ($pct%)',
                          style: GoogleFonts.dmSans(fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (estado == 'ACTIVA')
                              ElevatedButton(
                                onPressed: () => _aportarDialog(m['id'] as int),
                                child: const Text('Aportar'),
                              ),
                            const SizedBox(width: 8),
                            if (estado != 'CANCELADA')
                              OutlinedButton(
                                onPressed: () async {
                                  await _api.liberarMeta(m['id'] as int);
                                  _cargar();
                                },
                                child: const Text('Liberar'),
                              ),
                          ],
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
