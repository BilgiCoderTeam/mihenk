import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../services/file_picker_bridge.dart';
import '../services/mihenk_client.dart';
import '../theme/mihenk_theme.dart';

class AttachedDocument {
  final String docId;
  final String filename;
  final int pageCount;

  const AttachedDocument({
    required this.docId,
    required this.filename,
    this.pageCount = 1,
  });
}

class PdfWorkspaceView extends StatefulWidget {
  final MihenkClient client;
  final AttachedDocument? initialDoc;
  final void Function(String docId, int page)? onAskAboutDocument;
  final void Function(AttachedDocument doc)? onDocumentReady;

  const PdfWorkspaceView({
    super.key,
    required this.client,
    this.initialDoc,
    this.onAskAboutDocument,
    this.onDocumentReady,
  });

  @override
  State<PdfWorkspaceView> createState() => _PdfWorkspaceViewState();
}

class _PdfWorkspaceViewState extends State<PdfWorkspaceView> {
  final _docIdCtrl = TextEditingController();
  final _noteTextCtrl = TextEditingController();
  String _filename = '';
  int _page = 1;
  int _pageCount = 1;
  bool _busy = false;
  bool _showManual = false;
  String? _status;
  bool _isError = false;
  Uint8List? _pageBytes;

  @override
  void initState() {
    super.initState();
    final init = widget.initialDoc;
    if (init != null && init.docId.isNotEmpty) {
      _docIdCtrl.text = init.docId;
      _filename = init.filename;
      _pageCount = init.pageCount > 0 ? init.pageCount : 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _renderPage(1));
    }
  }

  @override
  void dispose() {
    _docIdCtrl.dispose();
    _noteTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload() async {
    final picked = await pickDocumentFile();
    if (picked == null || !mounted) return;
    await _uploadBytes(picked.bytes, picked.name);
  }

  Future<void> _uploadBytes(List<int> bytes, String filename) async {
    setState(() {
      _busy = true;
      _isError = false;
      _status = '$filename yükleniyor…';
    });
    final res = await widget.client.uploadPdfBytes(bytes: bytes, filename: filename);
    if (!mounted) return;
    if (res.ok && res.docId.isNotEmpty) {
      final doc = AttachedDocument(
        docId: res.docId,
        filename: res.filename.isNotEmpty ? res.filename : filename,
        pageCount: res.pageCount > 0 ? res.pageCount : 1,
      );
      setState(() {
        _docIdCtrl.text = doc.docId;
        _filename = doc.filename;
        _pageCount = doc.pageCount;
        _page = 1;
        _busy = false;
        _isError = false;
        _status = '${doc.filename} hazır (${doc.pageCount} sayfa)';
      });
      widget.onDocumentReady?.call(doc);
      if (doc.filename.toLowerCase().endsWith('.pdf')) {
        await _renderPage(1);
      }
    } else {
      setState(() {
        _busy = false;
        _isError = true;
        _status = res.error ?? 'Belge yüklenemedi.';
      });
    }
  }

  Future<void> _uploadNoteText() async {
    final content = _noteTextCtrl.text.trim();
    if (content.isEmpty) return;
    await _uploadBytes(utf8.encode(content), 'notlar.txt');
    if (mounted && !_isError) {
      _noteTextCtrl.clear();
      setState(() => _showManual = false);
    }
  }

  Future<void> _renderPage(int page) async {
    final docId = _docIdCtrl.text.trim();
    if (docId.isEmpty) return;
    setState(() {
      _busy = true;
      _isError = false;
      _status = 'Sayfa $page hazırlanıyor…';
    });
    final res = await widget.client.renderPdfPage(docId: docId, page: page);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok && res.imageBytes != null) {
        _page = page;
        _pageBytes = res.imageBytes;
        _isError = false;
        _status = null;
      } else {
        _isError = false;
        _status = res.error ?? 'Sayfa önizlemesi yalnızca PDF için desteklenir; belge sohbete hazır.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final hasDoc = _docIdCtrl.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.description_outlined, color: t.accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belge / PDF Çalışma Alanı',
                      style: TextStyle(color: t.text, fontSize: 15.5, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'PDF, Word, Excel, PowerPoint veya metin yükleyin',
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (hasDoc && widget.onAskAboutDocument != null)
                FilledButton.icon(
                  onPressed: () => widget.onAskAboutDocument!(_docIdCtrl.text.trim(), _page),
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent,
                    foregroundColor: t.accentText,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: const Text('Sohbete Ekle', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 16),

          if (!hasDoc)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _busy ? null : (supportsNativeFilePicker ? _pickAndUpload : () => setState(() => _showManual = true)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.border, width: 1.2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: t.surface2,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: _busy
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: t.accent),
                            )
                          : Icon(Icons.upload_file_outlined, size: 24, color: t.text),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _busy ? 'Belge işleniyor…' : 'Belge seçin',
                      style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PDF, DOCX, XLSX, PPTX, TXT, CSV, MD',
                      style: TextStyle(color: t.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.insert_drive_file_outlined, color: t.accent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _filename.isNotEmpty ? _filename : _docIdCtrl.text.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '$_pageCount sayfa · sohbete eklenmeye hazır',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (supportsNativeFilePicker)
                    TextButton(
                      onPressed: _busy ? null : _pickAndUpload,
                      style: TextButton.styleFrom(foregroundColor: t.muted),
                      child: const Text('Değiştir', style: TextStyle(fontSize: 12.5)),
                    ),
                ],
              ),
            ),

          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _status!,
                style: TextStyle(
                  color: _isError ? t.danger : t.muted,
                  fontSize: 12.5,
                ),
              ),
            ),

          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showManual = !_showManual),
              style: TextButton.styleFrom(
                foregroundColor: t.muted,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: const Size(0, 30),
              ),
              icon: Icon(_showManual ? Icons.expand_less : Icons.expand_more, size: 17),
              label: const Text('Metin yapıştır veya belge ID aç', style: TextStyle(fontSize: 12.5)),
            ),
          ),

          if (_showManual)
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _noteTextCtrl,
                          minLines: 1,
                          maxLines: 3,
                          style: TextStyle(color: t.text, fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Not veya belge metni yapıştırın…',
                            hintStyle: TextStyle(color: t.faint, fontSize: 12.5),
                            filled: true,
                            fillColor: t.surface2,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _busy ? null : _uploadNoteText,
                        style: FilledButton.styleFrom(
                          backgroundColor: t.strong,
                          foregroundColor: t.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Yükle', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _docIdCtrl,
                          style: TextStyle(color: t.text, fontSize: 12.5, fontFamily: MihenkFonts.mono),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Mevcut belge ID…',
                            hintStyle: TextStyle(color: t.faint, fontSize: 12),
                            filled: true,
                            fillColor: t.surface2,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _busy ? null : () => _renderPage(1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.text,
                          side: BorderSide(color: t.border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Aç', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          if (_pageBytes != null) ...[
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: t.surface2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.memory(_pageBytes!, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            if (_pageCount > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _busy || _page <= 1 ? null : () => _renderPage(_page - 1),
                      icon: Icon(Icons.chevron_left, color: t.text),
                      tooltip: 'Önceki sayfa',
                    ),
                    Text(
                      'Sayfa $_page / $_pageCount',
                      style: TextStyle(color: t.text, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    IconButton(
                      onPressed: _busy || _page >= _pageCount ? null : () => _renderPage(_page + 1),
                      icon: Icon(Icons.chevron_right, color: t.text),
                      tooltip: 'Sonraki sayfa',
                    ),
                  ],
                ),
              ),
          ] else
            const Spacer(),
        ],
      ),
    );
  }
}
