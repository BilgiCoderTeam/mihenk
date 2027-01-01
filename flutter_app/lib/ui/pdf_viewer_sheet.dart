import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../services/mihenk_client.dart';

class PdfWorkspaceView extends StatefulWidget {
  final MihenkClient client;
  final void Function(String docId, int page)? onAskAboutDocument;

  const PdfWorkspaceView({
    super.key,
    required this.client,
    this.onAskAboutDocument,
  });

  @override
  State<PdfWorkspaceView> createState() => _PdfWorkspaceViewState();
}

class _PdfWorkspaceViewState extends State<PdfWorkspaceView> {
  final _docIdCtrl = TextEditingController();
  final _sampleTextCtrl = TextEditingController();
  int _page = 1;
  int _pageCount = 1;
  bool _busy = false;
  String? _status;
  Uint8List? _pageBytes;

  @override
  void dispose() {
    _docIdCtrl.dispose();
    _sampleTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _renderPage(int page) async {
    final docId = _docIdCtrl.text.trim();
    if (docId.isEmpty) {
      setState(() => _status = 'Önce bir belge kimliği girin veya yükleyin.');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Sayfa $page yükleniyor...';
    });
    final res = await widget.client.renderPdfPage(docId: docId, page: page);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok && res.imageBytes != null) {
        _page = page;
        _pageBytes = res.imageBytes;
        _status = 'Sayfa $page / $_pageCount hazır.';
      } else {
        _status = res.error ?? 'Sayfa çizilemedi.';
      }
    });
  }

  Future<void> _uploadSample() async {
    final content = _sampleTextCtrl.text.trim();
    if (content.isEmpty) return;
    setState(() {
      _busy = true;
      _status = 'Belge mihenk-pdf servisine yükleniyor...';
    });
    final bytes = utf8.encode(content);
    final res = await widget.client.uploadPdfBytes(bytes: bytes, filename: 'notlar.pdf');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok && res.docId.isNotEmpty) {
        _docIdCtrl.text = res.docId;
        _pageCount = res.pageCount > 0 ? res.pageCount : 1;
        _page = 1;
        _status = '${res.filename} yüklendi ($_pageCount sayfa).';
      } else {
        _status = res.error ?? 'Yükleme başarısız.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFE6B84C), size: 20),
              const SizedBox(width: 8),
              const Text(
                'Belge / PDF Çalışma Alanı',
                style: TextStyle(color: Color(0xFFF0F2F6), fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              if (_docIdCtrl.text.trim().isNotEmpty && widget.onAskAboutDocument != null)
                FilledButton.icon(
                  onPressed: () => widget.onAskAboutDocument!(_docIdCtrl.text.trim(), _page),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6FA8FF),
                    foregroundColor: const Color(0xFF111215),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: const Text('Agentic OS ile Sor'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _docIdCtrl,
                  style: const TextStyle(color: Color(0xFFF0F2F6), fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Belge ID (mihenk-pdf)',
                    hintStyle: const TextStyle(color: Color(0xFF8C93A3)),
                    filled: true,
                    fillColor: const Color(0xFF17191E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF282C36)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : () => _renderPage(1),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE6B84C),
                  foregroundColor: const Color(0xFF111215),
                ),
                child: const Text('Göster'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _sampleTextCtrl,
                  style: const TextStyle(color: Color(0xFFF0F2F6), fontSize: 12.5),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Hızlı belge metni veya PDF içeriği yapıştırıp yükle...',
                    hintStyle: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12),
                    filled: true,
                    fillColor: const Color(0xFF17191E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF282C36)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _uploadSample,
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text('Yükle'),
              ),
            ],
          ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _status!,
                style: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12.5),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0D0E11),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF282C36)),
              ),
              child: _pageBytes != null
                  ? InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 4.0,
                      child: Center(
                        child: Image.memory(_pageBytes!, fit: BoxFit.contain),
                      ),
                    )
                  : const Center(
                      child: Text(
                        'mihenk-pdf sayfası burada yakınlaştırılabilir olarak gösterilir.',
                        style: TextStyle(color: Color(0xFF8C93A3), fontSize: 13),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _busy || _page <= 1 ? null : () => _renderPage(_page - 1),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Önceki Sayfa',
              ),
              Text(
                'Sayfa $_page / $_pageCount',
                style: const TextStyle(color: Color(0xFFF0F2F6), fontSize: 13),
              ),
              IconButton(
                onPressed: _busy || _page >= _pageCount ? null : () => _renderPage(_page + 1),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Sonraki Sayfa',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
