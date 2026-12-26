import 'package:flutter/material.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../features/chat/viewmodel/ChatViewModel.dart';
import '../leaf/LeafStyle.dart';

class LeafToolApproval extends StatefulWidget {
  const LeafToolApproval({
    super.key,
    required this.request,
    required this.respond,
  });

  final core.RuntimeHostInteractionToolPermissionRequest request;
  final Future<void> Function(ChatToolPermissionResult) respond;

  @override
  State<LeafToolApproval> createState() => _LeafToolApprovalState();
}

class _LeafToolApprovalState extends State<LeafToolApproval> {
  bool _busy = false;
  bool _expanded = false;
  String? _error;

  Future<void> _respond(ChatToolPermissionResult result) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.respond(result);
    } catch (error) {
      if (mounted)
        setState(() {
          _error = error.toString();
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => leafBox(
    leafColumn([
      Text('工具授权 · ${widget.request.tool.name}', style: LeafStyle.bold),
      Text(widget.request.description),
      leafAction(
        _expanded ? '收起参数' : '查看参数',
        () => setState(() => _expanded = !_expanded),
      ),
      if (_expanded)
        for (final parameter in widget.request.tool.parameters)
          if (!parameter.name.startsWith('__operit_package_'))
            SelectableText('${parameter.name}: ${parameter.value}'),
      if (_error != null) Text(_error!, style: LeafStyle.failure),
      if (_busy) const LinearProgressIndicator(),
      Wrap(
        spacing: 5,
        children: [
          for (final (label, result) in const [
            ('本次允许', ChatToolPermissionResult.allow),
            ('会话允许', ChatToolPermissionResult.allowSession),
            ('拒绝执行', ChatToolPermissionResult.deny),
          ])
            leafAction(label, _busy ? null : () => _respond(result)),
        ],
      ),
    ], crossAxisAlignment: CrossAxisAlignment.stretch),
    padding: const EdgeInsets.all(15),
    color: LeafStyle.s1,
    radius: 15,
  );
}
