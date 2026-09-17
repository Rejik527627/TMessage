import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/store.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx_store.dart';

/// Боковое меню — полный порт `SideMenu.tsx`.
///
/// Шторка с вьюхами: main (премиум-шапка с аватаром и меню), profile
/// (аватар/имя/о себе/др, редактирование), friends (заявки, поиск),
/// settings (тема → themes, язык, приватность), themes, about.
class VxSideMenu extends StatefulWidget {
  final bool isOpen;
  final VoidCallback onClose;

  const VxSideMenu({
    super.key,
    required this.isOpen,
    required this.onClose,
  });

  @override
  State<VxSideMenu> createState() => _VxSideMenuState();
}

enum _SideView { main, profile, friends, settings, themes, about }

class _VxSideMenuState extends State<VxSideMenu> {
  final VxStore _store = VxStore.instance;
  _SideView _view = _SideView.main;
  bool _editing = false;
  bool _saving = false;
  bool _avatarUploading = false;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  final TextEditingController _birthdayCtrl = TextEditingController();
  final TextEditingController _friendSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _birthdayCtrl.dispose();
    _friendSearchCtrl.dispose();
    super.dispose();
  }

  void _changeView(_SideView v) {
    setState(() => _view = v);
    if (v == _SideView.friends) _store.loadFriends();
  }

  void _startEdit() {
    final p = _store.profile;
    _nameCtrl.text = p?.displayName ?? '';
    _bioCtrl.text = p?.bio ?? '';
    _birthdayCtrl.text = p?.birthday ?? '';
    setState(() => _editing = true);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ApiClient.updateProfile(
        displayName: _nameCtrl.text.trim(),
        bio: _bioCtrl.text.trim(),
        birthday:
            _birthdayCtrl.text.trim().isEmpty ? null : _birthdayCtrl.text.trim(),
      );
      await _store.checkAuth();
      if (mounted) setState(() => _editing = false);
    } catch (_) {} finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _uploadAvatar() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final f = res?.files.firstOrNull;
    if (f == null || f.bytes == null) return;
    setState(() => _avatarUploading = true);
    try {
      await ApiClient.uploadAvatar(Uint8List.fromList(f.bytes!), f.name);
      await _store.checkAuth();
    } catch (_) {} finally {
      if (mounted) setState(() => _avatarUploading = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _avatarUploading = true);
    try {
      await ApiClient.removeAvatar();
      await _store.checkAuth();
    } catch (_) {} finally {
      if (mounted) setState(() => _avatarUploading = false);
    }
  }

  Future<void> _logout() async {
    await _store.logout();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: !widget.isOpen
          ? const SizedBox.shrink()
          : GestureDetector(
              key: const ValueKey<String>('side-menu'),
              onTap: widget.onClose,
              child: Container(
                color: Colors.black.withValues(alpha: 0.6),
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () {},
                  child: ListenableBuilder(
                    listenable: _store,
                    builder: (context, _) => Container(
                      width: 340,
                      height: double.infinity,
                      margin: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Vx.surfaceSecondary,
                        borderRadius: BorderRadius.circular(Vx.rXl),
                        border: Border.all(color: Vx.borderLight),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(color: Color(0x80000000), blurRadius: 40),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(Vx.rXl),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          transitionBuilder: (child, animation) {
                            final slide = Tween<Offset>(
                              begin: const Offset(0.15, 0),
                              end: Offset.zero,
                            );
                            return SlideTransition(
                              position: slide.animate(animation),
                              child: FadeTransition(opacity: animation, child: child),
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey<_SideView>(_view),
                            child: _body(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _body() {
    switch (_view) {
      case _SideView.main:
        return _mainView();
      case _SideView.profile:
        return _profileView();
      case _SideView.friends:
        return _friendsView();
      case _SideView.settings:
        return _settingsView();
      case _SideView.themes:
        return _themesView();
      case _SideView.about:
        return _aboutView();
    }
  }
  // ── MAIN VIEW ────────────────────────────────────────────────────────
  Widget _mainView() {
    final p = _store.profile;
    return Column(
      children: <Widget>[
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color(0x666366F1),
                Color(0x409333EA),
                Colors.transparent,
              ],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  GestureDetector(
                    onTap: () => _changeView(_SideView.profile),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: Vx.gradientText,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Vx.surfaceSecondary,
                          shape: BoxShape.circle,
                        ),
                        child: VxAvatar(
                          src: p?.avatar,
                          name: p?.displayName ?? '?',
                          size: VxAvatarSize.lg,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  VxIconButton(icon: Icons.close, onTap: widget.onClose),
                ],
              ),
              const SizedBox(height: 16),
              Text(p?.displayName ?? '',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: Vx.white)),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  const Icon(Icons.alternate_email, size: 12, color: Vx.vortex400),
                  const SizedBox(width: 6),
                  Text(p?.phone ?? '',
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xB3C7D2FE))),
                ],
              ),
            ],
          ),
        ),
        const VxDivider(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: <Widget>[
              _menuTile(Icons.person_outline, 'Мой профиль',
                  onTap: () => _changeView(_SideView.profile)),
              _menuTile(Icons.groups_outlined, 'Друзья',
                  badge: _store.friendRequests.length,
                  onTap: () => _changeView(_SideView.friends)),
              _menuTile(Icons.settings_outlined, 'Настройки',
                  onTap: () => _changeView(_SideView.settings)),
              const VxDivider(
                  margin: EdgeInsets.symmetric(vertical: 8, horizontal: 8)),
              _menuTile(Icons.info_outline, 'О приложении',
                  subtitle: 'Vortex Messenger v1.0',
                  onTap: () => _changeView(_SideView.about)),
              const SizedBox(height: 8),
              _menuTile(Icons.logout, 'Выйти', danger: true, onTap: _logout),
            ],
          ),
        ),
      ],
    );
  }
  Widget _menuTile(
    IconData icon,
    String label, {
    String? subtitle,
    int? badge,
    bool danger = false,
    VoidCallback? onTap,
  }) {
    return VxHover(
      builder: (context, hovered) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: hovered ? Colors.white.withValues(alpha: 0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(Vx.rLg),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hovered ? Vx.accentLight : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(Vx.rMd),
                  border: Border.all(
                    color: hovered
                        ? Vx.vortex500.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.04),
                  ),
                ),
                child: Icon(icon,
                    size: 17,
                    color: danger ? Vx.red : (hovered ? Vx.vortex400 : Vx.zinc400)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: danger ? Vx.red : Vx.zinc200)),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: const TextStyle(fontSize: 11, color: Vx.zinc500)),
                    ],
                  ],
                ),
              ),
              if (badge != null && badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Vx.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$badge',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600, color: Vx.white)),
                ),
            ],
          ),
        ),
      ),
    );
  }
  // ── PROFILE VIEW ─────────────────────────────────────────────────────
  Widget _profileView() {
    final p = _store.profile;
    return Column(
      children: <Widget>[
        _subHeader('Мой профиль',
            onBack: () => setState(() {
                  _view = _SideView.main;
                  _editing = false;
                }),
            action: _editing
                ? VxIconButton(
                    icon: _saving ? Icons.hourglass_top : Icons.check,
                    color: Vx.vortex400,
                    onTap: _saving ? null : _save)
                : VxIconButton(icon: Icons.edit_outlined, onTap: _startEdit)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            children: <Widget>[
              Center(
                child: GestureDetector(
                  onTap: _editing ? _uploadAvatar : null,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, gradient: Vx.gradientText),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                          color: Vx.surfaceSecondary, shape: BoxShape.circle),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          VxAvatar(
                              src: p?.avatar,
                              name: p?.displayName ?? '?',
                              size: VxAvatarSize.xl),
                          if (_editing)
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Vx.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Vx.surfaceSecondary, width: 2),
                                ),
                                child: _avatarUploading
                                    ? const Padding(
                                        padding: EdgeInsets.all(7),
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2, color: Vx.white))
                                    : const Icon(Icons.photo_camera,
                                        size: 15, color: Vx.white),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_editing && p?.avatar != null)
                TextButton(
                    onPressed: _removeAvatar,
                    child: const Text('Удалить фото',
                        style: TextStyle(fontSize: 12, color: Vx.red))),
              const SizedBox(height: 16),
              _profileCard(
                icon: Icons.person,
                iconColor: Vx.vortex400,
                label: 'Имя',
                child: _editing
                    ? VxTextField(controller: _nameCtrl, hint: 'Отображаемое имя')
                    : _viewText(p?.displayName ?? '', false),
              ),
              const SizedBox(height: 12),
              _profileCard(
                icon: Icons.chat_bubble_outline,
                iconColor: Vx.purple,
                label: 'О себе',
                child: _editing
                    ? VxTextField(
                        controller: _bioCtrl, hint: 'Расскажи о себе', maxLines: 3)
                    : _viewText(p?.bio, true),
              ),
              const SizedBox(height: 12),
              _profileCard(
                icon: Icons.cake_outlined,
                iconColor: Vx.amber,
                label: 'Дата рождения',
                child: _editing
                    ? VxTextField(controller: _birthdayCtrl, hint: 'ГГГГ-ММ-ДД')
                    : _viewText(p?.birthday, true),
              ),
              const SizedBox(height: 12),
              _profileCard(
                icon: Icons.phone,
                iconColor: Vx.emerald,
                label: 'Телефон',
                child: _viewText(p?.phone, false),
              ),
              if (_editing) ...<Widget>[
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                        child: VxPrimaryButton(
                            label: 'Отмена',
                            expanded: true,
                            onTap: () => setState(() => _editing = false))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: VxPrimaryButton(
                            label: 'Сохранить',
                            icon: Icons.check,
                            loading: _saving,
                            onTap: _save)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
  Widget _viewText(String? value, bool optional) {
    final empty = optional && (value == null || value.isEmpty);
    return Text(
      empty ? 'Не указано' : (value ?? ''),
      style: TextStyle(
        fontSize: 14,
        color: empty ? Vx.zinc600 : Vx.zinc200,
        fontStyle: empty ? FontStyle.italic : FontStyle.normal,
      ),
    );
  }

  Widget _subHeader(String title,
      {required VoidCallback onBack, Widget? action}) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0x0DFFFFFF),
        border: Border(bottom: BorderSide(color: Color(0x0DFFFFFF))),
      ),
      child: Row(
        children: <Widget>[
          VxIconButton(icon: Icons.arrow_back, onTap: onBack),
          const SizedBox(width: 4),
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: Vx.white))),
          if (action != null) action,
        ],
      ),
    );
  }

  Widget _profileCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(Vx.rLg),
        border: Border.all(color: Vx.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: iconColor.withValues(alpha: 0.3)),
                ),
                child: Icon(icon, size: 12, color: iconColor),
              ),
              const SizedBox(width: 8),
              Text(label.toUpperCase(),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                      color: iconColor.withValues(alpha: 0.5))),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
  // ── FRIENDS VIEW ─────────────────────────────────────────────────────
  Future<void> _acceptFriend(String id) async {
    try {
      await ApiClient.acceptFriend(id);
      await _store.loadFriends();
    } catch (_) {}
  }

  Future<void> _declineFriend(String id) async {
    try {
      await ApiClient.declineFriend(id);
      await _store.loadFriends();
    } catch (_) {}
  }

  Future<void> _removeFriend(String id) async {
    try {
      await ApiClient.removeFriend(id);
      await _store.loadFriends();
    } catch (_) {}
  }

  Future<void> _addFriend(String userId) async {
    try {
      await ApiClient.sendFriendRequest(userId);
      await _store.loadFriends();
    } catch (_) {}
  }

  Widget _friendsView() {
    final requests = _store.friendRequests;
    final friends = _store.friends;
    return Column(
      children: <Widget>[
        _subHeader('Друзья',
            onBack: () => setState(() => _view = _SideView.main)),
        Padding(
          padding: const EdgeInsets.all(12),
          child: VxTextField(
            controller: _friendSearchCtrl,
            hint: 'Найти по телефону',
            prefix: const Icon(Icons.search, size: 18, color: Vx.zinc500),
            onChanged: (q) => setState(() {}),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: <Widget>[
              if (_friendSearchCtrl.text.trim().length >= 3) ...<Widget>[
                _friendsSearchResult(),
                const SizedBox(height: 12),
              ],
              if (requests.isNotEmpty) ...<Widget>[
                const _SectionTitle('ЗАЯВКИ'),
                for (final r in requests)
                  _friendRow(
                    name: r.user.displayName,
                    phone: r.user.phone,
                    avatar: r.user.avatar,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        VxIconButton(
                            icon: Icons.check, color: Vx.emerald,
                            tooltip: 'Принять', onTap: () => _acceptFriend(r.id)),
                        VxIconButton(
                            icon: Icons.close, color: Vx.red,
                            tooltip: 'Отклонить', onTap: () => _declineFriend(r.id)),
                      ],
                    ),
                  ),
                const VxDivider(margin: EdgeInsets.symmetric(vertical: 8)),
              ],
              const _SectionTitle('ДРУЗЬЯ'),
              if (friends.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Пока нет друзей. Найди по номеру телефона!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Vx.zinc500)),
                )
              else
                for (final f in friends)
                  _friendRow(
                    name: f.displayName,
                    phone: f.phone,
                    avatar: f.avatar,
                    online: f.isOnline,
                    trailing: VxIconButton(
                        icon: Icons.person_remove_outlined, color: Vx.red,
                        tooltip: 'Удалить из друзей',
                        onTap: () => _removeFriend(f.friendshipId)),
                  ),
            ],
          ),
        ),
      ],
    );
  }
  /// Результат поиска по телефону: карточки с кнопкой «добавить».
  Widget _friendsSearchResult() {
    final q = _friendSearchCtrl.text.trim();
    return FutureBuilder<List<TmUser>>(
      future: ApiClient.searchUsers(q),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final users = snap.data!.where((u) => u.id != _store.myId).toList();
        if (users.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Ничего не найдено',
                style: TextStyle(fontSize: 12, color: Vx.zinc500)),
          );
        }
        return Column(
          children: <Widget>[
            for (final u in users)
              _friendRow(
                name: u.displayName,
                phone: u.phone,
                avatar: u.avatar.isEmpty ? null : u.avatar,
                trailing: VxIconButton(
                    icon: Icons.person_add_alt_1, color: Vx.vortex400,
                    tooltip: 'Добавить в друзья',
                    onTap: () => _addFriend(u.id)),
              ),
          ],
        );
      },
    );
  }

  Widget _friendRow({
    required String name,
    required String phone,
    String? avatar,
    bool? online,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(Vx.rMd),
      ),
      margin: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          VxAvatar(src: avatar, name: name, size: VxAvatarSize.sm, online: online),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, color: Vx.zinc200)),
                Text(phone,
                    style: const TextStyle(fontSize: 11, color: Vx.zinc500)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }
  // ── SETTINGS VIEW ────────────────────────────────────────────────────
  String get _currentThemeId =>
      LocalDb.getPref('tmessage_vx_theme') ?? 'midnight';

  Future<void> _toggleHideStoryViews() async {
    final cur = _store.profile?.hideStoryViews ?? false;
    try {
      await ApiClient.updateSettings(<String, dynamic>{'hideStoryViews': !cur});
      await _store.checkAuth();
    } catch (_) {}
  }

  Widget _settingsView() {
    return Column(
      children: <Widget>[
        _subHeader('Настройки',
            onBack: () => setState(() => _view = _SideView.main)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: <Widget>[
              _themeRow(),
              const _SectionTitle('ЯЗЫК'),
              _langRow('🇷🇺', 'Русский', 'ru'),
              _langRow('🇬🇧', 'English', 'en'),
              const _SectionTitle('ПРИВАТНОСТЬ'),
              _privacyRow(),
              const _SectionTitle('О ПРОГРАММЕ'),
              _versionRow(),
            ],
          ),
        ),
      ],
    );
  }
  Widget _themeRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: VxHover(
        builder: (context, hovered) => GestureDetector(
          onTap: () => _changeView(_SideView.themes),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: hovered
                  ? Vx.surfaceHover
                  : Vx.surfaceTertiary.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(Vx.rMd),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      color: _themeAccent(_currentThemeId), shape: BoxShape.circle),
                  child: const Icon(Icons.palette_outlined, size: 18, color: Vx.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text('Тема',
                          style: TextStyle(fontSize: 14, color: Vx.zinc200)),
                      Text(_themeName(_currentThemeId),
                          style: const TextStyle(fontSize: 12, color: Vx.zinc500)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18, color: Vx.zinc500),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _privacyRow() {
    final hidden = _store.profile?.hideStoryViews ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: _toggleHideStoryViews,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Vx.surfaceTertiary.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(Vx.rMd),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.visibility_off_outlined, size: 18, color: Vx.zinc400),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Скрывать просмотры историй',
                        style: TextStyle(fontSize: 14, color: Vx.zinc200)),
                    SizedBox(height: 2),
                    Text('Другие не увидят, что ты смотрел их истории',
                        style: TextStyle(fontSize: 11, color: Vx.zinc500)),
                  ],
                ),
              ),
              Switch(
                value: hidden,
                onChanged: (_) => _toggleHideStoryViews(),
                activeColor: Vx.vortex500,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _versionRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Vx.surfaceTertiary.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(Vx.rMd),
        ),
        child: const Row(
          children: <Widget>[
            Icon(Icons.info_outline, size: 18, color: Vx.zinc400),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('TMessage', style: TextStyle(fontSize: 14, color: Vx.zinc200)),
                  Text('Версия 1.0.0',
                      style: TextStyle(fontSize: 12, color: Vx.zinc500)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _langRow(String flag, String label, String code) {
    final active = (LocalDb.getPref('tmessage_vx_lang') ?? 'ru') == code;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      child: GestureDetector(
        onTap: () {
          LocalDb.setPref('tmessage_vx_lang', code);
          setState(() {});
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                active ? Vx.accentLight : Vx.surfaceTertiary.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(Vx.rMd),
            border: active
                ? Border.all(color: Vx.vortex500.withValues(alpha: 0.3))
                : null,
          ),
          child: Row(
            children: <Widget>[
              Text(flag, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 16),
              Expanded(
                  child: Text(label,
                      style: const TextStyle(fontSize: 14, color: Vx.zinc200))),
              if (active) const Icon(Icons.check, size: 16, color: Vx.vortex400),
            ],
          ),
        ),
      ),
    );
  }
  // ── THEMES VIEW (10 тем из themeStore.ts) ─────────────────────────────
  static const List<(String, String, Color)> _themeCards = <(String, String, Color)>[
    ('midnight', 'Полночь', Color(0xFF6366F1)),
    ('ocean', 'Океан', Color(0xFF0EA5E9)),
    ('forest', 'Лес', Color(0xFF10B981)),
    ('sunset', 'Закат', Color(0xFFEC4899)),
    ('classic', 'Классика', Color(0xFF64748B)),
    ('neon', 'Неон', Color(0xFFA855F7)),
    ('aurora', 'Аврора', Color(0xFF22D3EE)),
    ('cyber', 'Кибер', Color(0xFFF59E0B)),
    ('glass', 'Стекло', Color(0xFF3B82F6)),
    ('void', 'Бездна', Color(0xFF71717A)),
  ];

  String _themeName(String id) {
    for (final t in _themeCards) {
      if (t.$1 == id) return t.$2;
    }
    return 'Полночь';
  }

  Color _themeAccent(String id) {
    for (final t in _themeCards) {
      if (t.$1 == id) return t.$3;
    }
    return Vx.accent;
  }

  Widget _themesView() {
    final current = _currentThemeId;
    return Column(
      children: <Widget>[
        _subHeader('Тема оформления',
            onBack: () => setState(() => _view = _SideView.settings)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: <Widget>[
              for (final t in _themeCards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () {
                      LocalDb.setPref('tmessage_vx_theme', t.$1);
                      setState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: current == t.$1
                            ? Vx.accentLight
                            : Vx.surfaceTertiary.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(Vx.rMd),
                        border: current == t.$1
                            ? Border.all(color: Vx.vortex500.withValues(alpha: 0.3))
                            : null,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[t.$3, t.$3.withValues(alpha: 0.5)],
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(t.$2,
                                style: const TextStyle(
                                    fontSize: 14, color: Vx.zinc200)),
                          ),
                          if (current == t.$1)
                            const Icon(Icons.check,
                                size: 16, color: Vx.vortex400),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── ABOUT VIEW ───────────────────────────────────────────────────────
  Widget _aboutView() {
    return Column(
      children: <Widget>[
        _subHeader('О приложении',
            onBack: () => setState(() => _view = _SideView.main)),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(Vx.rLg),
                  child: Image.asset(
                    'assets/icon.png',
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: Vx.gradientPrimary,
                        borderRadius: BorderRadius.circular(Vx.rLg),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const VxGradientText('TMessage', fontSize: 22),
                const SizedBox(height: 4),
                const Text('Современный мессенджер',
                    style: TextStyle(fontSize: 13, color: Vx.zinc500)),
                const SizedBox(height: 24),
                const Text('Версия 1.0.0',
                    style: TextStyle(fontSize: 12, color: Vx.zinc600)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Заголовок секции в настройках (`text-xs text-zinc-500 uppercase`).
class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: Vx.zinc500)),
      ),
    );
  }
}
