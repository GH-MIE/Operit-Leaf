import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../features/chat/viewmodel/ChatViewModel.dart';

typedef LeafModelOption = ({String providerId, String modelId, String label});
typedef LeafSubmitResult = ({
  String? chatId,
  bool clearInput,
  String? replacement,
});

class LeafAgentSession extends ChangeNotifier {
  LeafAgentSession(this.viewModel);

  final ChatViewModel viewModel;
  StreamSubscription<String?>? _selection;
  StreamSubscription<ChatWindowUpdate>? _window;
  bool _disposed = false, _selectionReady = false;
  Object? _creatingFor;
  Object? _submission;
  int _revision = 0, _metadataRevision = 0;
  String? chatId, title, error, _metadataError;
  core.ChatState? state;
  List<core.ChatMessage> messages = const [];
  List<LeafModelOption> models = const [];
  core.ChatInputMenuSummary? usage;
  core.FunctionModelBinding? binding;
  bool sending = false, canceling = false, loading = false;

  String? get displayError =>
      error ??
      (state?.inputProcessingState.isError == true
          ? state!.inputProcessingState.displayMessage
          : _metadataError);
  bool get busy =>
      sending ||
      canceling ||
      requests.isNotEmpty ||
      state?.isLoading == true ||
      (state?.inputProcessingState.isProcessing == true &&
          state?.inputProcessingState.isError != true);
  List<core.RuntimeHostInteractionToolPermissionRequest> get requests => [
    for (final request
        in state?.toolPermissionRequests ??
            const <core.RuntimeHostInteractionToolPermissionRequest>[])
      if (request.chatId == chatId) request,
  ];

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void dismissError() {
    error = _metadataError = null;
    _notify();
  }

  void _fail(Object value) {
    if (!_disposed) {
      error = value.toString();
      _notify();
    }
  }

  void start() {
    _selection ??= viewModel.watchCurrentChatId().distinct().listen(
      (id) => _select(
        id,
        preserveSubmission:
            _submission != null && identical(_creatingFor, _submission),
      ),
      onError: (Object value) => _fail(value),
    );
  }

  void _select(String? id, {bool preserveSubmission = false}) {
    if (_disposed || id == chatId && _window != null) return;
    _selectionReady = true;
    _revision++;
    _window?.cancel();
    _window = null;
    if (!preserveSubmission) {
      _submission = null;
      sending = false;
    }
    chatId = id;
    title = error = _metadataError = null;
    state = null;
    messages = const [];
    binding = null;
    usage = null;
    canceling = false;
    _notify();
    if (id != null && id.isNotEmpty) {
      final revision = _revision;
      _window = viewModel
          .watchChatWindow(id)
          .listen(
            (update) {
              if (_disposed || revision != _revision) return;
              final previous = messages.lastOrNull?.completedAt;
              final finished =
                  state?.isLoading == true && update.state?.isLoading == false;
              messages = update.messages ?? messages;
              state = update.state ?? state;
              title = state?.currentChatTitle;
              _notify();
              if (finished ||
                  messages.lastOrNull?.completedAt != previous &&
                      (messages.lastOrNull?.completedAt ?? 0) > 0) {
                unawaited(refreshMetadata());
              }
            },
            onError: (Object value) {
              if (revision == _revision) _fail(value);
            },
          );
    }
    unawaited(refreshMetadata());
  }

  Future<void> refreshMetadata() async {
    if (_disposed) return;
    final revision = ++_metadataRevision, id = chatId;
    loading = true;
    _notify();
    try {
      final providers = await viewModel.clients.preferencesModelConfigManager
          .getProviderProfiles();
      final selected = id != null
          ? await viewModel.chatCore.chatModelBinding(chatId: id)
          : null;
      final effective =
          selected ??
          await viewModel.clients.preferencesFunctionalConfigManager
              .getModelBindingForFunction(functionType: core.FunctionType.chat);
      final summary = id != null
          ? await viewModel.chatCore.chatInputMenuSummary(chatId: id)
          : null;
      if (_disposed || revision != _metadataRevision || id != chatId) return;
      models = [
        for (final provider in providers)
          for (final model in provider.models)
            (providerId: provider.id, modelId: model.id, label: model.id),
      ];
      binding = effective;
      usage = summary;
      _metadataError = null;
    } catch (value) {
      if (!_disposed && revision == _metadataRevision && id == chatId)
        _metadataError = value.toString();
    } finally {
      if (!_disposed && revision == _metadataRevision && id == chatId) {
        loading = false;
        _notify();
      }
    }
  }

  Future<bool> selectModel(({String providerId, String modelId}) option) async {
    if (_disposed) return false;
    final id = chatId;
    try {
      final selected = core.FunctionModelBinding(
        providerId: option.providerId,
        modelId: option.modelId,
        followsChat: false,
      );
      if (id == null) {
        await viewModel.clients.preferencesFunctionalConfigManager
            .setModelForFunction(
              functionType: core.FunctionType.chat,
              providerId: option.providerId,
              modelId: option.modelId,
            );
      } else {
        await viewModel.chatCore.setChatModelBinding(
          chatId: id,
          binding: selected,
        );
      }
      if (!_disposed && id == chatId) {
        binding = selected;
        _notify();
        return true;
      }
    } catch (value) {
      if (id == chatId) _fail(value);
    }
    return false;
  }

  Future<LeafSubmitResult> submit(
    String text, {
    required int selectionStart,
    required int selectionEnd,
  }) async {
    String? target = chatId;
    LeafSubmitResult result({bool clear = false, String? replacement}) =>
        (chatId: target, clearInput: clear, replacement: replacement);
    if (_disposed || busy || text.trim().isEmpty) return result();
    if (!_selectionReady) {
      _fail(StateError('会话尚未就绪'));
      return result();
    }
    final ticket = Object();
    _submission = ticket;
    sending = true;
    error = null;
    _notify();
    bool current() => !_disposed && identical(ticket, _submission);
    String? replacement;
    String? id = chatId;
    try {
      if (id == null) {
        _creatingFor = ticket;
        try {
          id = await viewModel.chatCore.createNewChat(
            setAsCurrentChat: true,
            sourceChatId: null,
            parentChatId: null,
            workspaceId: null,
            input: null,
          );
        } finally {
          if (identical(_creatingFor, ticket)) _creatingFor = null;
        }
        if (!current()) return result();
        if (id == null) throw StateError('无法创建会话');
        target = id;
        if (chatId != null && chatId != id) return result();
        if (chatId != id) _select(id, preserveSubmission: true);
      }
      final attachments = await viewModel.chatCore.attachments();
      if (!current() || chatId != id) return result();
      final decision = await viewModel.dispatchChatInputSubmitRequested(
        chatId: id,
        text: text,
        selectionStart: selectionStart,
        selectionEnd: selectionEnd,
        attachments: attachments,
        replyToMessageTimestamp: null,
      );
      if (!current() || chatId != id) return result();
      if (decision != null) {
        if (decision.action == chatInputActionBlock ||
            decision.action == chatInputActionConsume) {
          error =
              decision.message ??
              (decision.action == chatInputActionBlock ? '发送已阻止' : null);
          return result(
            clear:
                decision.action == chatInputActionConsume &&
                decision.clearInput,
          );
        }
        if (decision.action == chatInputActionReplace)
          replacement = decision.text;
      }
      final submitted = (replacement ?? text).trim();
      if (submitted.isEmpty) {
        error = '提交内容为空，原输入已保留';
        return result();
      }
      await viewModel.sendUserMessage(
        submitted,
        chatIdOverride: id,
        attachmentsOverride: attachments,
      );
      if (!current() || chatId != id) return result();
      if (attachments.isNotEmpty) {
        try {
          await viewModel.chatCore.clearAttachments();
        } catch (value) {
          if (current()) error = '消息已提交，附件清理失败：$value';
        }
      }
      return current() && chatId == id ? result(clear: true) : result();
    } catch (value) {
      if (current()) error = value.toString();
      return result(replacement: replacement);
    } finally {
      if (current()) {
        _submission = null;
        sending = false;
        _notify();
      }
    }
  }

  Future<String?> prepareChat() async {
    if (_disposed || busy || !_selectionReady) return null;
    if (chatId != null) return chatId;
    final ticket = Object();
    _submission = _creatingFor = ticket;
    sending = true;
    _notify();
    try {
      final id = await viewModel.chatCore.createNewChat(
        setAsCurrentChat: true,
        sourceChatId: null,
        parentChatId: null,
        workspaceId: null,
        input: null,
      );
      if (_disposed || !identical(ticket, _submission)) return null;
      if (id == null) throw StateError('无法创建会话');
      if (chatId != null && chatId != id) return null;
      _select(id, preserveSubmission: true);
      return id;
    } catch (value) {
      if (identical(ticket, _submission)) _fail(value);
      return null;
    } finally {
      if (identical(ticket, _creatingFor)) _creatingFor = null;
      if (identical(ticket, _submission)) {
        _submission = null;
        sending = false;
        _notify();
      }
    }
  }

  Future<void> cancel() async {
    if (_disposed || canceling) return;
    final id = chatId, revision = _revision;
    _submission = null;
    sending = false;
    canceling = true;
    _notify();
    try {
      if (id != null) await viewModel.cancelMessage(id);
    } catch (value) {
      if (revision == _revision) _fail(value);
    } finally {
      if (!_disposed && revision == _revision) {
        canceling = false;
        _notify();
      }
    }
  }

  Future<void> respond(
    core.RuntimeHostInteractionToolPermissionRequest request,
    ChatToolPermissionResult decision,
  ) {
    if (_disposed ||
        request.chatId != chatId ||
        !requests.any((item) => item.requestId == request.requestId)) {
      return Future.error(StateError('授权请求已失效'));
    }
    return viewModel.respondToolPermissionRequest(
      chatId: request.chatId,
      requestId: request.requestId,
      result: decision,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _submission = null;
    _selection?.cancel();
    _window?.cancel();
    super.dispose();
  }
}
