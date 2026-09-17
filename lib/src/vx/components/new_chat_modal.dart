import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx_models.dart';
import 'package:tmessage/src/vx_store.dart';

/// Модалка «Новый чат» — порт `NewChatModal.tsx`.
///
/// Поиск пользователей по телефону/имени, тап — создание личного чата,
/// вкладка «Группа» — выбор участников и имени.
class VxNewChatModal extends StatefulWidget {
  final VoidCallback onClose;

  const VxNewChatModal({super.key, required this.onClose});

  @override
  State<VxNewChatModal> createState() => _VxNewChatModalState();
}

class _VxNewChatModalState extends State<VxNewChatModal> {
  final VxStore _store = VxStore.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _groupCtrl = TextEditingController();
  bool _groupMode = false;
  final Set<String> _selected = <String>{};
  bool _loading = false;
  String? _error;
  List<TmUser> _results = <TmUser>[];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _groupCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() => _error = null);
    if (q.trim().isEmpty) {
      setState(() => _results = <TmUser>[]);
      return;
    }
    try {
      final users = await ApiClient.searchUsers(q.trim());
      setState(() => _results = users);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Ошибка поиска');
    }
  }

  Future<void> _openPersonal(TmUser user) async {
    setState(() => _loading = true);
    try {
      await ApiClient.createPersonalChat(user.id);
      await _store.loadChats();
      if (mounted) widget.onClose();
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _createGroup() async {
    if (_groupCtrl.text.trim().isEmpty || _selected.isEmpty) return;
    setState(() => _loading = true);
    try {
      await ApiClient.createGroupChat(
        name: _groupCtrl.text.trim(),
        memberIds: _selected.toList(),
      );
      await _store.loadChats();
      if (mounted) widget.onClose();
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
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
              Text(
                _groupMode ? 'Новая группа' : 'Новый чат',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: Vx.white),
              ),
              const Spacer(),
              VxIconButton(icon: Icons.close, onTap: widget.onClose),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(Vx.rMd),
            ),
            child: Row(
              children: <Widget>[
                _tab('Личный', !_groupMode, () => setState(() => _groupMode = false)),
                _tab('Группа', _groupMode, () => setState(() => _groupMode = true)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_groupMode) ...<Widget>[
            VxTextField(controller: _groupCtrl, hint: 'Название группы'),
            const SizedBox(height: 12),
            if (_selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Выбрано: ${_selected.length}',
                    style: const TextStyle(fontSize: 12, color: Vx.vortex400)),
              ),
          ],
          VxTextField(
            controller: _searchCtrl,
            hint: 'Поиск по телефону или имени',
            prefix: const Icon(Icons.search, size: 18, color: Vx.zinc500),
            onChanged: _search,
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(fontSize: 13, color: Vx.red)),
            ),
          SizedBox(
            height: 280,
            child: _results.isEmpty
                ? Center(
                    child: Text(
                      _searchCtrl.text.isEmpty ? 'Начните вводить для поиска' : 'Ничего не найдено',
                      style: const TextStyle(fontSize: 13, color: Vx.zinc500),
                    ),
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, i) {
                      final u = _results[i];
                      if (u.id == _store.myId) return const SizedBox.shrink();
                      final picked = _selected.contains(u.id);
                      return VxListItem(
                        icon: picked ? Icons.check_circle : Icons.person_add_alt_1,
                        iconColor: picked ? Vx.emerald : Vx.vortex400,
                        title: u.displayName,
                        subtitle: u.phone,
                        onTap: () {
                          if (_groupMode) {
                            setState(() {
                              picked ? _selected.remove(u.id) : _selected.add(u.id);
                            });
                          } else {
                            _openPersonal(u);
                          }
                        },
                      );
                    },
                  ),
          ),
          if (_groupMode) ...<Widget>[
            const SizedBox(height: 12),
            VxPrimaryButton(
              label: 'Создать группу',
              icon: Icons.group_add,
              loading: _loading,
              onTap: _selected.isEmpty || _groupCtrl.text.trim().isEmpty ? null : _createGroup,
            ),
          ],
        ],
      ),
    );
  }

  Widget _tab(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            gradient: active ? Vx.gradientPrimary : null,
            borderRadius: BorderRadius.circular(Vx.rSm),
          ),
          alignment: Alignment.center,
          child: Text(label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: active ? Vx.white : Vx.zinc400,
              )),
        ),
      ),
    );
  }
}
