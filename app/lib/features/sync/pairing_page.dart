import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/sync/sync_service.dart';

class PairingPage extends StatefulWidget {
  final SyncService sync;
  const PairingPage({super.key, required this.sync});
  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  final urlCtrl = TextEditingController();
  final tokenCtrl = TextEditingController();
  String status = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    widget.sync.serverUrl.then((v) => urlCtrl.text = v ?? '');
    widget.sync.token.then((v) => tokenCtrl.text = v ?? '');
  }

  Future<void> _test() async {
    setState(() { busy = true; status = 'Testing…'; });
    await widget.sync.pair(urlCtrl.text.trim(), tokenCtrl.text.trim());
    final ok = await widget.sync.testConnection();
    setState(() { busy = false; status = ok ? 'Connected ✓' : 'Failed — check URL/token'; });
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Paired to ${urlCtrl.text}')));
    }
  }

  void _scan() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(children: [
          const SizedBox(height: 12),
          Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text('Scan QR: secondbrain://host:2718?token=...', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[500])),
          const SizedBox(height: 12),
          Expanded(
            child: MobileScanner(
              onDetect: (cap) {
                final raw = cap.barcodes.firstOrNull?.rawValue ?? '';
                if (raw.isEmpty) return;
                try {
                  final uri = Uri.parse(raw.replaceFirst('secondbrain://', 'http://'));
                  final tok = uri.queryParameters['token'] ?? '';
                  final host = uri.host;
                  final port = uri.hasPort ? ':${uri.port}' : '';
                  final url = 'http://${host}${port}';
                  urlCtrl.text = url;
                  tokenCtrl.text = tok;
                  Navigator.pop(context);
                  _test();
                } catch (_) {}
              },
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0D12),
      appBar: AppBar(backgroundColor: const Color(0xFF0E0D12), title: Text('Pair home server', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700)), iconTheme: const IconThemeData(color: Colors.white)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sync is optional. Pair with your Linux box running `second-brain-server --vault ~/SecondBrain`.', style: GoogleFonts.inter(color: Colors.grey[400], fontSize: 12)),
          const SizedBox(height: 16),
          TextField(controller: urlCtrl, style: GoogleFonts.jetBrainsMono(color: Colors.white, fontSize: 13), decoration: InputDecoration(labelText: 'Server URL', hintText: 'http://192.168.1.10:2718', labelStyle: GoogleFonts.inter(color: Colors.grey[500]), filled: true, fillColor: const Color(0xFF1E1D26), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2A2835))))),
          const SizedBox(height: 12),
          TextField(controller: tokenCtrl, style: GoogleFonts.jetBrainsMono(color: Colors.white, fontSize: 13), decoration: InputDecoration(labelText: 'Token', labelStyle: GoogleFonts.inter(color: Colors.grey[500]), filled: true, fillColor: const Color(0xFF1E1D26), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2A2835))))),
          const SizedBox(height: 16),
          Row(children: [
            FilledButton.icon(onPressed: busy ? null : _test, icon: const Icon(Icons.link), label: Text(busy ? 'Testing…' : 'Pair & test'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5))),
            const SizedBox(width: 12),
            OutlinedButton.icon(onPressed: _scan, icon: const Icon(Icons.qr_code_scanner), label: const Text('Scan QR')),
          ]),
          const SizedBox(height: 12),
          Text(status, style: GoogleFonts.jetBrainsMono(color: status.contains('✓') ? const Color(0xFF6BCB77) : Colors.amber, fontSize: 12)),
          const Spacer(),
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF1A1820), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2A2835))), child: Text('Server prints QR on start. Token from SYNC_TOKEN env. LAN + Tailscale friendly. Leave blank to use offline only.', style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 11))),
        ]),
      ),
    );
  }
}

extension _FirstOrNull<T> on List<T> { T? get firstOrNull => isEmpty ? null : first; }
