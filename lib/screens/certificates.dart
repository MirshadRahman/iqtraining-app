import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../config.dart';
import '../widgets/common.dart';
import 'web_page.dart';

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key});

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  List<Json>? _certs;
  String _printPath = '/user-dashboard/my-certificates/';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await Api.instance.certificates();
      if (!mounted) return;
      setState(() {
        _certs = (data['certificates'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _printPath = data['print_path'] as String? ?? _printPath;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: Brand.teal,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
          const Text('Certificates',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ..._content(),
        ]),
      ),
    );
  }

  List<Widget> _content() {
    if (_certs == null) {
      return [
        SizedBox(
          height: 420,
          child: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView(),
        ),
      ];
    }
    if (_certs!.isEmpty) {
      return const [
        SizedBox(
          height: 420,
          child: MessageView(
            icon: Icons.workspace_premium_outlined,
            title: 'No certificates yet',
            text: 'Finish a course and your certificate appears here, ready to download.',
          ),
        ),
      ];
    }
    return [
      for (final c in _certs!) ...[
        _CertCard(cert: c, printPath: _printPath),
        const SizedBox(height: 12),
      ],
      Container(
        padding: const EdgeInsets.all(18),
        decoration:
            BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Pill('Printed certificates',
              icon: Icons.print_outlined, color: Brand.mint, bg: Color(0x2E9ED8CE)),
          const SizedBox(height: 10),
          const Text('Frame it for the wall',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('An A4 printed certificate, posted to you with free delivery.',
              style: TextStyle(color: Color(0xFFC9D2E6), fontSize: 14, height: 1.5)),
          const SizedBox(height: 14),
          PrimaryButton('Order a printed copy',
              icon: Icons.print_outlined,
              onPressed: () =>
                  WebPageScreen.open(context, 'Printed certificate', _printPath)),
        ]),
      ),
      const SizedBox(height: 14),
      const Text('Employers can check any certificate by scanning its QR code.',
          style: TextStyle(fontSize: 13, color: Brand.muted, height: 1.5)),
    ];
  }
}

class _CertCard extends StatelessWidget {
  const _CertCard({required this.cert, required this.printPath});
  final Json cert;
  final String printPath;

  @override
  Widget build(BuildContext context) {
    final status = cert['status'] as String? ?? 'valid';
    final expires = formatDate(cert['expires_at']);
    final completed = formatDate(cert['completed_at']);
    final code = cert['code'] as String?;
    final verify = cert['verify_url'] as String?;
    final lines = [
      if (completed.isNotEmpty) 'Completed $completed',
      if (expires.isNotEmpty) (status == 'expired' ? 'Expired $expires' : 'Valid until $expires'),
    ].join(' · ');

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                color: Brand.goldSoft, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.workspace_premium_rounded, color: Brand.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cert['course_title'] as String? ?? '',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
              if (lines.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(lines, style: const TextStyle(fontSize: 13, color: Brand.muted)),
              ],
              if (code != null) ...[
                const SizedBox(height: 3),
                InkWell(
                  onTap: verify == null
                      ? null
                      : () => launchUrl(Uri.parse(verify),
                          mode: LaunchMode.externalApplication),
                  child: Row(children: [
                    const Icon(Icons.qr_code_2_rounded, size: 15, color: Brand.muted),
                    const SizedBox(width: 4),
                    Text(code, style: const TextStyle(fontSize: 12, color: Brand.muted)),
                  ]),
                ),
              ],
              if (status != 'valid') ...[
                const SizedBox(height: 6),
                Pill(status == 'expired' ? 'Expired' : 'No longer valid',
                    color: Brand.red, bg: const Color(0xFFFBEAEA)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Brand.navy,
                  side: const BorderSide(color: Brand.border, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => WebPageScreen.open(context, 'Certificate',
                    cert['pdf_path'] as String? ?? printPath),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('PDF',
                    maxLines: 1, softWrap: false,
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.navy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: status == 'valid'
                    ? () => WebPageScreen.open(context, 'Printed certificate', printPath)
                    : null,
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Order printed copy',
                      maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}
