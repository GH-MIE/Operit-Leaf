// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../core/logging/ClientLogger.dart';
import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../leaf/LeafApp.dart';
import '../features/chat/viewmodel/ChatViewModel.dart';
import 'OperitWindowArguments.dart';

class DetachedChatWindowApp extends StatefulWidget {
  const DetachedChatWindowApp({super.key, required this.arguments});

  final DetachedChatWindowArguments arguments;

  @override
  State<DetachedChatWindowApp> createState() => _DetachedChatWindowAppState();
}

class _DetachedChatWindowAppState extends State<DetachedChatWindowApp> {
  late final GeneratedChatRuntimeHolderMainCoreProxy _chatCore =
      const GeneratedCoreProxyClients(
        ProxyCoreRuntimeBridge(),
      ).chatRuntimeHolderMainForSlot(widget.arguments.slotId);
  late final ChatViewModel _chatViewModel = ChatViewModel(chat: _chatCore);
  bool _ready = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _bindChat();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _bindChat() async {
    ClientLogger.v(
      'bind detached chat start slotId=${widget.arguments.slotId} chatId=${widget.arguments.chatId}',
      tag: 'DetachedChatWindow',
      verboseLevel: VerboseLevel.level4,
    );
    try {
      await _chatCore.switchChatLocal(chatId: widget.arguments.chatId);
      if (!mounted) {
        return;
      }
      ClientLogger.v(
        'bind detached chat done slotId=${widget.arguments.slotId} chatId=${widget.arguments.chatId}',
        tag: 'DetachedChatWindow',
        verboseLevel: VerboseLevel.level4,
      );
      setState(() {
        _ready = true;
      });
    } catch (error, stackTrace) {
      ClientLogger.e(
        'bind detached chat failed slotId=${widget.arguments.slotId} chatId=${widget.arguments.chatId}',
        tag: 'DetachedChatWindow',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _ready
      ? LeafApp(viewModel: _chatViewModel)
      : MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: Colors.black)
                  : SelectableText('$_error'),
            ),
          ),
        );
}
