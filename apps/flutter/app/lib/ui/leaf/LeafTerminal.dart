import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../features/chat/components/workspace/terminal/WorkspacePtyProcess.dart';
import '../features/chat/components/workspace/terminal/WorkspaceTerminalSessions.dart';
import 'LeafStyle.dart';

class LeafTerminal extends StatefulWidget {
  const LeafTerminal({
    super.key,
    required this.clients,
    this.workingDirectory = '.',
  });
  final GeneratedCoreProxyClients clients;
  final String workingDirectory;

  @override
  State<LeafTerminal> createState() => _TerminalState();
}

class _TerminalState extends State<LeafTerminal> {
  final _terminal = Terminal(maxLines: 10005);
  final _focus = FocusNode();
  WorkspacePtyProcess? _process;
  StreamSubscription<String>? _output;
  String? _error;
  bool _busy = false;
  late final _sessions = WorkspaceTerminalSessions(clients: widget.clients);

  @override
  void initState() {
    super.initState();
    _terminal.onOutput = (text) =>
        _process?.write(Uint8List.fromList(utf8.encode(text)));
    _terminal.onResize = (columns, rows, _, __) =>
        _process?.resize(rows, columns);
    unawaited(_connect());
  }

  @override
  void dispose() {
    _output?.cancel();
    _process?.kill();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _connect({bool create = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sessions = await _sessions.listSessions();
      final existing = sessions
          .where((session) => session.sessionKind.toLowerCase().contains('pty'))
          .firstOrNull;
      String? id = existing?.sessionId;
      if (create) {
        final info = await _sessions.terminalInfo();
        id = await _sessions.startPtySession(
          sessionName: 'Leaf',
          terminal: info.terminal,
          terminalType: info.terminalType,
          workingDirectory: widget.workingDirectory,
          rows: 25,
          columns: 85,
        );
      }
      if (!mounted || id == null) return;
      await _output?.cancel();
      _process?.kill();
      _terminal.buffer.clear();
      final process = attachWorkspacePty(id, clients: widget.clients);
      _process = process;
      _output = process.output
          .cast<List<int>>()
          .transform(utf8.decoder)
          .listen(
            _terminal.write,
            onError: (Object error) {
              if (mounted) setState(() => _error = '$error');
            },
          );
      unawaited(
        process.exitCode.then((code) {
          if (mounted && identical(_process, process))
            setState(() => _error = '进程已退出：$code');
        }),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && TickerMode.valuesOf(context).enabled)
          _focus.requestFocus();
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => leafColumn([
    if (_busy)
      const LinearProgressIndicator(
        color: Colors.white,
        backgroundColor: Colors.black,
      ),
    if (_error != null)
      SelectableText(
        _error!,
        style: const TextStyle(color: Colors.white),
      ).padded(const EdgeInsets.all(15)),
    if (_process == null || _error != null)
      Wrap(
        children: [
          TextButton(
            onPressed: _busy ? null : () => _connect(create: true),
            child: const Text('新建终端', style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: _busy ? null : _connect,
            child: const Text('连接会话', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    TerminalView(
      _terminal,
      theme: TerminalThemes.whiteOnBlack,
      focusNode: _focus,
      autofocus: false,
      padding: const EdgeInsets.all(15),
      backgroundOpacity: 0,
      textStyle: const TerminalStyle(fontSize: 15, fontFamily: 'monospace'),
    ).expanded(),
  ], spacing: 0);
}
