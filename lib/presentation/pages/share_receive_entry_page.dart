import 'package:flutter/material.dart';

import '../../data/services/http_share_service.dart';
import 'share_receive_page.dart';

class ShareReceiveEntryPage extends StatefulWidget {
  const ShareReceiveEntryPage({super.key});

  @override
  State<ShareReceiveEntryPage> createState() =>
      _ShareReceiveEntryPageState();
}

class _ShareReceiveEntryPageState extends State<ShareReceiveEntryPage> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _connect() {
    final endpoint = ShareEndpoint.tryParse(_controller.text);
    if (endpoint == null) {
      setState(() => _error = '地址格式不正确，例如 192.168.1.5:8080');
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ShareReceivePage(endpoint: endpoint),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('输入地址接收')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: '对方地址',
                hintText: '192.168.1.5:8080',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _connect(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _connect, child: const Text('连接')),
          ],
        ),
      ),
    );
  }
}
