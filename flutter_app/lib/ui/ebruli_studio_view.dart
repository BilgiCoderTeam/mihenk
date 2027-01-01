import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../services/mihenk_client.dart';

class EbruliStudioView extends StatefulWidget {
  final MihenkClient client;
  const EbruliStudioView({super.key, required this.client});

  @override
  State<EbruliStudioView> createState() => _EbruliStudioViewState();
}

class _EbruliStudioViewState extends State<EbruliStudioView> {
  bool _editMode = false;
  bool _busy = false;
  String _bicim = 'kare';
  String _tarz = 'Gerçek Fotoğraf';
  double _guc = 0.90;
  double _cfg = 4.0;
  int _adim = 24;
  String? _status;
  String? _resultDataUrl;
  String? _resultCaption;
  StudioHealth _health = const StudioHealth();

  final _promptCtrl = TextEditingController();
  final _seedCtrl = TextEditingController();
  final _photoBase64Ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refreshHealth();
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    _seedCtrl.dispose();
    _photoBase64Ctrl.dispose();
    super.dispose();
  }

  Future<void> _refreshHealth() async {
    final h = await widget.client.fetchStudioHealth();
    if (!mounted) return;
    setState(() => _health = h);
  }

  Future<void> _run() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) {
      setState(() => _status = 'Türkçe istek boş olamaz.');
      return;
    }
    setState(() {
      _busy = true;
      _status = _editMode ? 'Ebruli-Edit düzenleniyor...' : 'Ebruli çiziyor...';
    });

    final seed = int.tryParse(_seedCtrl.text.trim());
    final res = _editMode
        ? await widget.client.directEdit(
            fotoBase64: _photoBase64Ctrl.text.trim(),
            komut: prompt,
            adim: _adim,
            cfg: _cfg,
            guc: _guc,
          )
        : await widget.client.directEbruli(
            istek: prompt,
            tarz: _tarz,
            bicim: _bicim,
            tohum: seed,
          );

    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok) {
        _resultDataUrl = res.imageDataUrl;
        _resultCaption = res.caption;
        _status = 'Tamamlandı${res.seconds != null ? ' (${res.seconds!.toStringAsFixed(1)}s)' : ''}.';
      } else {
        _status = res.error ?? 'İşlem başarısız.';
      }
    });
  }

  Widget _buildBadge(String label, bool online) {
    final c = online ? const Color(0xFF56C288) : const Color(0xFF8C93A3);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final raw = _resultDataUrl;
    if (raw == null || raw.isEmpty) {
      return const Center(
        child: Text(
          'Üretilen veya düzenlenen görsel burada gösterilir.',
          style: TextStyle(color: Color(0xFF8C93A3), fontSize: 13),
        ),
      );
    }
    if (raw.startsWith('http')) {
      return Image.network(raw, fit: BoxFit.contain);
    }
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return Image.memory(base64Decode(clean), fit: BoxFit.contain);
    } catch (_) {
      return const Center(
        child: Text('Görsel verisi çözümlenemedi.', style: TextStyle(color: Color(0xFFEF6B6B))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 320,
            child: ListView(
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildBadge('Ebruli', _health.ebruliReady),
                    _buildBadge('Edit', _health.editReady),
                    _buildBadge('Melez', _health.magibuMelez),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Ebruli Çizim')),
                    ButtonSegment(value: true, label: Text('Ebruli-Edit')),
                  ],
                  selected: {_editMode},
                  onSelectionChanged: (s) => setState(() => _editMode = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _promptCtrl,
                  minLines: 3,
                  maxLines: 5,
                  style: const TextStyle(color: Color(0xFFF0F2F6), fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: _editMode ? 'Düzenleme Komutu' : 'Türkçe İstek',
                    filled: true,
                    fillColor: const Color(0xFF17191E),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                if (!_editMode) ...[
                  Wrap(
                    spacing: 6,
                    children: ['kare', 'yatay', 'dikey'].map((b) {
                      return ChoiceChip(
                        label: Text(b),
                        selected: _bicim == b,
                        onSelected: (_) => setState(() => _bicim = b),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _tarz,
                    decoration: const InputDecoration(
                      labelText: 'Tarz',
                      filled: true,
                      fillColor: Color(0xFF17191E),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Gerçek Fotoğraf', child: Text('Gerçek Fotoğraf')),
                      DropdownMenuItem(value: 'Suluboya', child: Text('Suluboya')),
                      DropdownMenuItem(value: 'İllüstrasyon', child: Text('İllüstrasyon')),
                      DropdownMenuItem(value: 'Ebru Sanatı', child: Text('Ebru Sanatı')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _tarz = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _seedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tohum (opsiyonel)',
                      filled: true,
                      fillColor: Color(0xFF17191E),
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: _photoBase64Ctrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Referans Fotoğraf (base64)',
                      filled: true,
                      fillColor: Color(0xFF17191E),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Güç: ${_guc.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12)),
                  Slider(value: _guc, min: 0.4, max: 1.0, onChanged: (v) => setState(() => _guc = v)),
                  Text('CFG: ${_cfg.toStringAsFixed(1)}', style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12)),
                  Slider(value: _cfg, min: 1.0, max: 8.0, onChanged: (v) => setState(() => _cfg = v)),
                  Text('Adım: $_adim', style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12)),
                  Slider(
                    value: _adim.toDouble(),
                    min: 8,
                    max: 40,
                    divisions: 16,
                    onChanged: (v) => setState(() => _adim = v.round()),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy ? null : _run,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE6B84C),
                    foregroundColor: const Color(0xFF111215),
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome, size: 18),
                  label: Text(_editMode ? 'Ebruli-Edit ile Düzenle' : 'Ebruli ile Çiz'),
                ),
                if (_status != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_status!, style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12.5)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0D0E11),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF282C36)),
              ),
              child: Column(
                children: [
                  Expanded(child: _buildPreview()),
                  if (_resultCaption != null && _resultCaption!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SelectableText(
                        _resultCaption!,
                        style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
