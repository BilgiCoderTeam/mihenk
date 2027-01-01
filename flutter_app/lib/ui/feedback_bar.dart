import 'package:material_ui/material_ui.dart';

class FeedbackBar extends StatefulWidget {
  final String runId;
  final Future<bool> Function(int rating, String note) onSubmit;

  const FeedbackBar({
    super.key,
    required this.runId,
    required this.onSubmit,
  });

  @override
  State<FeedbackBar> createState() => _FeedbackBarState();
}

class _FeedbackBarState extends State<FeedbackBar> {
  int? _rating;
  bool _showNote = false;
  bool _sending = false;
  bool _sent = false;
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(int rating) async {
    setState(() {
      _rating = rating;
      _sending = true;
    });
    final ok = await widget.onSubmit(rating, _noteCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = ok;
      if (ok) _showNote = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF17191E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF282C36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Bu yanıt yardımcı oldu mu?',
                style: TextStyle(color: Color(0xFF8C93A3), fontSize: 12),
              ),
              const SizedBox(width: 8),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Beğendim',
                onPressed: _sending ? null : () => _send(1),
                icon: Icon(
                  Icons.thumb_up_outlined,
                  size: 16,
                  color: _rating == 1 ? const Color(0xFF56C288) : const Color(0xFF8C93A3),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Geliştirilmeli',
                onPressed: _sending
                    ? null
                    : () => setState(() {
                          _rating = -1;
                          _showNote = true;
                        }),
                icon: Icon(
                  Icons.thumb_down_outlined,
                  size: 16,
                  color: _rating == -1 ? const Color(0xFFEF6B6B) : const Color(0xFF8C93A3),
                ),
              ),
              const Spacer(),
              if (_sent)
                const Text(
                  'Kaydedildi',
                  style: TextStyle(color: Color(0xFF56C288), fontSize: 11.5),
                ),
            ],
          ),
          if (_showNote) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _noteCtrl,
                    style: const TextStyle(color: Color(0xFFF0F2F6), fontSize: 12.5),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Kısa not (isteğe bağlı)...',
                      hintStyle: const TextStyle(color: Color(0xFF8C93A3), fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF1E2128),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF282C36)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _sending ? null : () => _send(_rating ?? -1),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6FA8FF),
                    foregroundColor: const Color(0xFF111215),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('Gönder', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
