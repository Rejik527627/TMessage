import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx_models.dart';

/// Просмотрщик историй 24ч — порт `StoryViewer.tsx`.
///
/// Полноэкранный: тап вправо/влево — следующая/предыдущая история,
/// прогресс-бары, отметка просмотра через `/api/stories/:id/view`.
class VxStoryViewer extends StatefulWidget {
  final List<VxStoryGroup> groups;
  final int initialUserIndex;
  final VoidCallback onClose;

  const VxStoryViewer({
    super.key,
    required this.groups,
    required this.initialUserIndex,
    required this.onClose,
  });

  @override
  State<VxStoryViewer> createState() => _VxStoryViewerState();
}

class _VxStoryViewerState extends State<VxStoryViewer> {
  late int _userIdx = widget.initialUserIndex.clamp(0, widget.groups.length - 1);
  int _storyIdx = 0;

  VxStoryGroup get _group => widget.groups[_userIdx];
  VxStory get _story => _group.stories[_storyIdx];

  @override
  void initState() {
    super.initState();
    _markViewed();
  }

  void _next() {
    if (_storyIdx < _group.stories.length - 1) {
      setState(() => _storyIdx++);
      _markViewed();
      return;
    }
    if (_userIdx < widget.groups.length - 1) {
      setState(() {
        _userIdx++;
        _storyIdx = 0;
      });
      _markViewed();
      return;
    }
    widget.onClose();
  }

  void _prev() {
    if (_storyIdx > 0) {
      setState(() => _storyIdx--);
      return;
    }
    if (_userIdx > 0) {
      setState(() {
        _userIdx--;
        _storyIdx = 0;
      });
    }
  }

  Future<void> _markViewed() async {
    if (_story.viewed) return;
    try {
      await ApiClient.viewStory(_story.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey<String>('story-viewer'),
      onTap: _next,
      child: Container(
        color: Colors.black.withValues(alpha: 0.92),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < _group.stories.length; i++)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _storyIdx ? Vx.vortex400 : Vx.zinc700,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: Row(
                  children: <Widget>[
                    VxAvatar(src: _group.user.avatar, name: _group.user.name, size: VxAvatarSize.sm),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_group.user.name,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600, color: Vx.white)),
                    ),
                    Text(vxTimeAgo(_story.createdAt),
                        style: const TextStyle(fontSize: 12, color: Vx.zinc500)),
                    const SizedBox(width: 8),
                    VxIconButton(icon: Icons.close, color: Vx.white, onTap: widget.onClose),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: _story.mediaUrl != null && _story.mediaUrl!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(Vx.rLg),
                            child: Image.network(
                              '${ApiClient.baseUrl}${_story.mediaUrl}',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => _textContent(),
                            ),
                          )
                        : _textContent(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    VxIconButton(icon: Icons.arrow_back, color: Vx.white, onTap: _prev),
                    Text('${_storyIdx + 1} / ${_group.stories.length}',
                        style: const TextStyle(fontSize: 12, color: Vx.zinc500)),
                    VxIconButton(icon: Icons.arrow_forward, color: Vx.white, onTap: _next),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _textContent() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Vx.surfaceTertiary,
        borderRadius: BorderRadius.circular(Vx.rLg),
        border: Border.all(color: Vx.border),
      ),
      child: Text(
        _story.content ?? '',
        style: const TextStyle(fontSize: 20, color: Vx.white, height: 1.4),
      ),
    );
  }
}

/// Модалка создания истории — порт `CreateStoryModal`.
class VxCreateStoryModal extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onCreated;

  const VxCreateStoryModal({
    super.key,
    required this.onClose,
    required this.onCreated,
  });

  @override
  State<VxCreateStoryModal> createState() => _VxCreateStoryModalState();
}

class _VxCreateStoryModalState extends State<VxCreateStoryModal> {
  final TextEditingController _ctrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_ctrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await ApiClient.createStory(content: _ctrl.text.trim(), type: 'text');
      widget.onCreated();
      if (mounted) widget.onClose();
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return VxModal(
      open: true,
      onClose: widget.onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text('Новая история',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: Vx.white)),
              const Spacer(),
              VxIconButton(icon: Icons.close, onTap: widget.onClose),
            ],
          ),
          const SizedBox(height: 16),
          VxTextField(controller: _ctrl, hint: 'Что нового?', maxLines: 4),
          const SizedBox(height: 8),
          const Text('История исчезнет через 24 часа',
              style: TextStyle(fontSize: 12, color: Vx.zinc500)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(fontSize: 13, color: Vx.red)),
            ),
          const SizedBox(height: 16),
          VxPrimaryButton(label: 'Опубликовать', loading: _saving, onTap: _publish),
        ],
      ),
    );
  }
}
