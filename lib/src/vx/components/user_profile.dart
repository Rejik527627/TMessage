import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx_store.dart';

/// Профиль пользователя — порт `UserProfile.tsx`.
///
/// [isSelf] — свой профиль (редактирование имени/статуса), иначе чужой
/// (добавление в друзья, звонок). Данные тянутся через `/api/users/:id`.
class VxUserProfile extends StatefulWidget {
  final String userId;
  final bool isSelf;
  final VoidCallback onClose;

  const VxUserProfile({
    super.key,
    required this.userId,
    this.isSelf = false,
    required this.onClose,
  });

  @override
  State<VxUserProfile> createState() => _VxUserProfileState();
}

class _VxUserProfileState extends State<VxUserProfile> {
  final VxStore _store = VxStore.instance;
  final TextEditingController _nameCtrl = TextEditingController();
  Map<String, dynamic>? _user;
  String? _friendStatus;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      if (widget.isSelf && _store.profile != null) {
        setState(() {
          _user = <String, dynamic>{
            'id': _store.profile!.id,
            'phone': _store.profile!.phone,
            'displayName': _store.profile!.displayName,
            'avatar': _store.profile!.avatar,
            'bio': _store.profile!.bio,
            'isOnline': true,
          };
        });
        _nameCtrl.text = _store.profile!.displayName;
        return;
      }
      final u = await ApiClient.getUser(widget.userId);
      final st = widget.isSelf ? null : await ApiClient.friendStatus(widget.userId);
      if (!mounted) return;
      setState(() {
        _user = (u as Map).cast<String, dynamic>();
        _friendStatus = st?['status'] as String?;
      });
      _nameCtrl.text = _user?['displayName'] as String? ?? '';
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ApiClient.updateProfile(displayName: _nameCtrl.text.trim());
      await _store.checkAuth();
      if (mounted) widget.onClose();
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  Future<void> _friendAction() async {
    final status = _friendStatus ?? 'none';
    try {
      if (status == 'accepted') {
        await ApiClient.removeFriend(widget.userId);
      } else if (status == 'pending') {
        await ApiClient.declineFriend(widget.userId);
      } else {
        await ApiClient.sendFriendRequest(widget.userId);
      }
      await _load();
      await _store.loadFriends();
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = _user;
    return VxModal(
      open: true,
      onClose: widget.onClose,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                widget.isSelf ? 'Мой профиль' : 'Профиль',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: Vx.white),
              ),
              const Spacer(),
              VxIconButton(icon: Icons.close, onTap: widget.onClose),
            ],
          ),
          const SizedBox(height: 24),
          VxAvatar(
            src: u?['avatar'] == null ? null : u!['avatar'] as String?,
            name: u?['displayName'] as String? ?? '?',
            size: VxAvatarSize.xl,
          ),
          const SizedBox(height: 16),
          Text(
            u?['displayName'] as String? ?? '',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Vx.white),
          ),
          const SizedBox(height: 4),
          Text(
            u?['phone'] as String? ?? '',
            style: const TextStyle(fontSize: 13, color: Vx.zinc500),
          ),
          if (u?['bio'] != null && (u!['bio'] as String).isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              u['bio'] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Vx.zinc400),
            ),
          ],
          const SizedBox(height: 20),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: const TextStyle(fontSize: 13, color: Vx.red)),
            ),
          if (widget.isSelf) ...<Widget>[
            VxTextField(
              controller: _nameCtrl,
              hint: 'Отображаемое имя',
            ),
            const SizedBox(height: 16),
            VxPrimaryButton(
              label: 'Сохранить',
              loading: _saving,
              onTap: _save,
            ),
          ] else ...<Widget>[
            VxPrimaryButton(
              label: switch (_friendStatus) {
                'accepted' => 'Удалить из друзей',
                'pending' => 'Отменить заявку',
                _ => 'Добавить в друзья',
              },
              icon: Icons.person_add_alt_1,
              onTap: _friendAction,
            ),
          ],
        ],
      ),
    );
  }
}
