import 'dart:async';

import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx/components/chat_list_item.dart';
import 'package:tmessage/src/vx_models.dart';
import 'package:tmessage/src/vx/components/new_chat_modal.dart';
import 'package:tmessage/src/vx/components/side_menu.dart';
import 'package:tmessage/src/vx/components/story_viewer.dart';
import 'package:tmessage/src/vx_store.dart';

/// Сайдбар со списком чатов — порт `Sidebar.tsx`.
///
/// Карточка 340px: шапка 76px (меню, лого, «+»), поиск, кружки историй,
/// список чатов. Модалки (новый чат, меню, профиль, истории) — здесь же.
class VxSidebar extends StatefulWidget {
  /// На мобильных сайдбар занимает всю ширину.
  final bool expanded;

  const VxSidebar({super.key, this.expanded = false});

  @override
  State<VxSidebar> createState() => _VxSidebarState();
}

class _VxSidebarState extends State<VxSidebar> {
  final VxStore _store = VxStore.instance;

  bool _showNewChat = false;
  bool _showSideMenu = false;
  bool _showCreateStory = false;
  int? _storyIndex;

  @override
  void initState() {
    super.initState();
    // Истории обновляем раз в 30 секунд (как в веб-версии).
    _store.loadStories();
    _storyTimer = Timer.periodic(const Duration(seconds: 30), (_) => _store.loadStories());
  }

  Timer? _storyTimer;

  @override
  void dispose() {
    _storyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final card = Container(
          width: widget.expanded ? double.infinity : 340,
          decoration: BoxDecoration(
            color: Vx.surfaceSecondary,
            borderRadius: BorderRadius.circular(Vx.rXl),
            border: Border.all(color: Vx.border.withValues(alpha: 0.5)),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x59000000), blurRadius: 40, offset: Offset(0, 12)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Vx.rXl),
            child: Column(
              children: <Widget>[
                _header(),
                _search(),
                _stories(),
                Expanded(child: _list()),
              ],
            ),
          ),
        );

        return Stack(
          children: <Widget>[
            card,
            if (_showNewChat)
              VxNewChatModal(onClose: () => setState(() => _showNewChat = false)),
            VxSideMenu(
              isOpen: _showSideMenu,
              onClose: () => setState(() => _showSideMenu = false),
            ),
            if (_storyIndex != null && _store.stories.isNotEmpty)
              VxStoryViewer(
                groups: _store.stories,
                initialUserIndex: _storyIndex!,
                onClose: () {
                  setState(() => _storyIndex = null);
                  _store.loadStories();
                },
              ),
            if (_showCreateStory)
              VxCreateStoryModal(
                onClose: () => setState(() => _showCreateStory = false),
                onCreated: _store.loadStories,
              ),
          ],
        );
      },
    );
  }
// ── Шапка 76px: меню, лого, «+» (Sidebar.tsx) ─────────────────────────

  Widget _header() {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Vx.surfaceSecondary,
        border: Border(bottom: BorderSide(color: Vx.border)),
      ),
      child: Row(
        children: <Widget>[
          VxIconButton(
            icon: Icons.menu,
            tooltip: 'Меню',
            onTap: () => setState(() => _showSideMenu = true),
          ),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(Vx.rSm),
            child: Image.asset(
              'assets/icon.png',
              width: 32,
              height: 32,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: Vx.gradientPrimary,
                  borderRadius: BorderRadius.circular(Vx.rSm),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(child: VxGradientText('Vortex', fontSize: 18)),
          VxIconButton(
            icon: Icons.add,
            tooltip: 'Новый чат',
            onTap: () => setState(() => _showNewChat = true),
          ),
        ],
      ),
    );
  }

  // ── Поиск ───────────────────────────────────────────────────────────

  Widget _search() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: VxTextField(
        hint: 'Поиск',
        prefix: const Icon(Icons.search, size: 18, color: Vx.zinc500),
        onChanged: _store.setSearch,
        maxLines: 1,
      ),
    );
  }

// ── Кружки историй ──────────────────────────────────────────────────

  Widget _stories() {
    final groups = _store.stories;
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: <Widget>[
          _storyTile(
            label: 'Новая история',
            onTap: () => setState(() => _showCreateStory = true),
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Vx.surfaceTertiary,
                shape: BoxShape.circle,
                border: Border.all(color: Vx.borderLight),
              ),
              child: const Icon(Icons.add, size: 22, color: Vx.zinc400),
            ),
          ),
          for (var i = 0; i < groups.length; i++)
            _storyTile(
              label: groups[i].user.id == _store.myId
                  ? 'Моя история'
                  : _firstName(groups[i].user.name),
              onTap: () => setState(() => _storyIndex = i),
              child: _storyRing(groups[i]),
            ),
        ],
      ),
    );
  }

  /// Кружок истории: градиентная обводка для непросмотренных.
  Widget _storyRing(VxStoryGroup g) {
    final isMine = g.user.id == _store.myId;
    final gradient = g.hasUnviewed
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFF818CF8), Color(0xFFA855F7), Color(0xFFEC4899),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isMine
                ? const <Color>[Color(0xFF71717A), Color(0xFF52525B)]
                : const <Color>[Color(0xFF3F3F46), Color(0xFF3F3F46)],
          );
    return Container(
      width: 56,
      height: 56,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(gradient: gradient, shape: BoxShape.circle),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          color: Vx.surfaceSecondary,
          shape: BoxShape.circle,
        ),
        child: VxAvatar(
          src: g.user.avatar == null
              ? null
              : '${ApiClient.baseUrl}${g.user.avatar}',
          name: g.user.name,
          size: VxAvatarSize.lg,
        ),
      ),
    );
  }

  Widget _storyTile({
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: VxHover(
        builder: (context, hovered) => GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 72,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedScale(
                  scale: hovered ? 1.05 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: child,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 68,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: Vx.zinc400),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _firstName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.first;
  }

  /// Список чатов (порт нижней секции Sidebar.tsx).
  Widget _list() {
    final chats = _store.filteredChats;
    if (chats.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.chat_bubble_outline, size: 40, color: Vx.zinc700),
            const SizedBox(height: 12),
            Text(
              _store.searchQuery.isEmpty ? 'Пока нет чатов' : 'Ничего не найдено',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Vx.zinc500),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: chats.length,
      itemBuilder: (context, i) => VxChatListItem(
        chat: chats[i],
        isActive: chats[i].id == _store.activeChatId,
      ),
    );
  }
}
