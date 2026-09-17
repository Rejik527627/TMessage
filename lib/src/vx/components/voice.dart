import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';

/// Голосовые сообщения (порт MessageInput/MediaRecorder из референса +
/// проверенная схема старого TMessage: record → PCM16 → WAV → upload).

/// Рекордер голосового: держит стрим record и накопленные байты.
class VxVoiceRecorder {
  AudioRecorder? _recorder;
  bool recording = false;
  int seconds = 0;
  List<int> _pcm = <int>[];
  Timer? _timer;
  StreamSubscription<Uint8List>? _sub;

  bool get hasData => _pcm.isNotEmpty;

  /// Старт/стоп записи. Возвращает текущее состояние.
  Future<bool> toggle() async {
    if (recording) {
      recording = false;
      _timer?.cancel();
      try {
        await _recorder?.stop();
      } catch (_) {}
      await _sub?.cancel();
      _sub = null;
      return recording;
    }
    _pcm = <int>[];
    seconds = 0;
    final recorder = AudioRecorder();
    try {
      // На web `hasPermission()` часто false даже при разрешённом доступе —
      // браузер спрашивает разрешение при самом старте записи.
      if (!kIsWeb && !await recorder.hasPermission()) {
        return false;
      }
      if (kIsWeb) {
        // record_web поддерживает стриминг ТОЛЬКО с pcm16bits (с wav
        // кидает "Stream not supported"). Пишем сырой PCM16 (44100, mono).
        final stream = await recorder.startStream(const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
        ));
        _sub = stream.listen((data) {
          if (recording) _pcm = List.of(_pcm)..addAll(data);
        }, onError: (_) {});
      } else {
        final stream = await recorder.startStream(
            const RecordConfig(encoder: AudioEncoder.wav));
        _sub = stream.listen((data) {
          if (recording) _pcm = List.of(_pcm)..addAll(data);
        }, onError: (_) {});
      }
      _recorder = recorder;
      recording = true;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => seconds++);
      return true;
    } catch (_) {
      try {
        await recorder.dispose();
      } catch (_) {}
      return false;
    }
  }

  /// Остановить запись и получить WAV-байты (или null, если пусто).
  Uint8List? finish() {
    if (recording) {
      recording = false;
      _timer?.cancel();
      try {
        _recorder?.stop();
      } catch (_) {}
    }
    _sub?.cancel();
    _sub = null;
    try {
      _recorder?.dispose();
    } catch (_) {}
    _recorder = null;
    if (_pcm.isEmpty) return null;
    final bytes = kIsWeb ? vxWrapWav(_pcm) : _pcm;
    return Uint8List.fromList(bytes);
  }

  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    try {
      _recorder?.dispose();
    } catch (_) {}
  }
}

/// Добавляет RIFF/WAVE заголовок к сырым PCM16-данным (44100 Hz, mono).
List<int> vxWrapWav(List<int> pcm, {int sampleRate = 44100, int channels = 1}) {
  final dataSize = pcm.length;
  final byteRate = sampleRate * channels * 2;
  final header = <int>[
    // "RIFF"
    0x52, 0x49, 0x46, 0x46,
    ..._u32(36 + dataSize),
    // "WAVE"
    0x57, 0x41, 0x56, 0x45,
    // "fmt "
    0x66, 0x6D, 0x74, 0x20,
    ..._u32(16),
    ..._u16(1), // PCM
    ..._u16(channels),
    ..._u32(sampleRate),
    ..._u32(byteRate),
    ..._u16(channels * 2),
    ..._u16(16),
    // "data"
    0x64, 0x61, 0x74, 0x61,
    ..._u32(dataSize),
  ];
  return <int>[...header, ...pcm];
}

List<int> _u32(int v) =>
    <int>[v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF];

List<int> _u16(int v) => <int>[v & 0xFF, (v >> 8) & 0xFF];

/// data: URL для локального проигрывания свежезаписанного WAV.
String vxWavDataUrl(Uint8List wav) =>
    'data:audio/wav;base64,${base64Encode(wav)}';

/// «0:07» из секунд.
String vxVoiceDuration(int sec) =>
    '${(sec ~/ 60).toString()}:${(sec % 60).toString().padLeft(2, '0')}';

/// Модал записи голосового (карточка, как VoiceRecorderPanel в старом UI).
class VxVoiceRecordPanel extends StatefulWidget {
  final void Function(Uint8List wav, int seconds) onSend;
  final VoidCallback onCancel;

  const VxVoiceRecordPanel({
    super.key,
    required this.onSend,
    required this.onCancel,
  });

  @override
  State<VxVoiceRecordPanel> createState() => _VxVoiceRecordPanelState();
}

class _VxVoiceRecordPanelState extends State<VxVoiceRecordPanel> {
  final VxVoiceRecorder _rec = VxVoiceRecorder();
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _start();
    Stream.periodic(const Duration(milliseconds: 300)).listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _rec.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final ok = await _rec.toggle();
    if (!ok && mounted) setState(() => _denied = true);
  }

  Future<void> _toggle() async {
    final ok = await _rec.toggle();
    if (!ok && mounted) setState(() => _denied = true);
  }

  void _send() {
    final wav = _rec.finish();
    if (wav != null) widget.onSend(wav, _rec.seconds);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      width: 320,
      decoration: BoxDecoration(
        color: Vx.surfaceSecondary.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(Vx.rXl),
        border: Border.all(color: Vx.borderLight),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x80000000), blurRadius: 40),
        ],
      ),
      child: _denied ? _deniedBody() : _recBody(),
    );
  }

  Widget _deniedBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Text('Нет доступа к микрофону',
            style: TextStyle(fontSize: 14, color: Vx.red)),
        const SizedBox(height: 12),
        VxPrimaryButton(label: 'Закрыть', onTap: widget.onCancel),
      ],
    );
  }

  Widget _recBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          _rec.recording
              ? vxVoiceDuration(_rec.seconds)
              : 'Готово: ${vxVoiceDuration(_rec.seconds)}',
          style: const TextStyle(
              fontSize: 22, fontWeight: FontWeight.w700, color: Vx.white),
        ),
        const SizedBox(height: 4),
        Text(
          _rec.recording ? 'Идёт запись…' : 'Запись остановлена',
          style: const TextStyle(fontSize: 12, color: Vx.zinc500),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            VxIconButton(
              icon: Icons.close,
              tooltip: 'Отменить',
              color: Vx.red,
              onTap: widget.onCancel,
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: _toggle,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: _rec.recording ? null : Vx.gradientPrimary,
                  color: _rec.recording ? Vx.red : null,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _rec.recording ? Icons.stop : Icons.mic,
                  size: 28,
                  color: Vx.white,
                ),
              ),
            ),
            const SizedBox(width: 16),
            VxIconButton(
              icon: Icons.send_rounded,
              tooltip: 'Отправить',
              color: Vx.emerald,
              onTap: _rec.hasData ? _send : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Плеер голосового в пузыре: play/pause + волновая полоса + время.
class VxVoicePlayer extends StatefulWidget {
  /// URL файла (серверный или data:).
  final String url;
  /// Длительность в секундах (из media.duration).
  final int? duration;
  final bool sent; // стиль моего сообщения

  const VxVoicePlayer({
    super.key,
    required this.url,
    this.duration,
    this.sent = false,
  });

  @override
  State<VxVoicePlayer> createState() => _VxVoicePlayerState();
}

class _VxVoicePlayerState extends State<VxVoicePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  double _progress = 0;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  String get _label => vxVoiceDuration(widget.duration ?? 0);

  @override
  void initState() {
    super.initState();
    _posSub = _player.onPositionChanged.listen((p) {
      final total = widget.duration ?? 0;
      if (total > 0 && mounted) {
        setState(() => _progress = (p.inSeconds / total).clamp(0.0, 1.0));
      }
    });
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() => _playing = s == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      return;
    }
    try {
      await _player.play(UrlSource(widget.url));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.sent ? Vx.white : Vx.zinc200;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GestureDetector(
          onTap: _toggle,
          child: Icon(
            _playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
            size: 32,
            color: fg,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 120,
          height: 26,
          child: CustomPaint(painter: _WavePainter(progress: _progress, color: fg)),
        ),
        const SizedBox(width: 8),
        Text(_label, style: TextStyle(fontSize: 11, color: fg.withValues(alpha: 0.7))),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  final double progress;
  final Color color;
  _WavePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 22;
    final w = size.width / bars;
    final paint = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    // Детерминированная «волна».
    const heights = <double>[
      0.4, 0.7, 0.5, 0.9, 0.6, 0.35, 0.8, 0.55, 0.95, 0.45,
      0.7, 0.5, 0.85, 0.4, 0.6, 0.75, 0.5, 0.9, 0.65, 0.45, 0.8, 0.55,
    ];
    for (var i = 0; i < bars; i++) {
      final filled = (i / bars) <= progress;
      paint.color = filled
          ? color.withValues(alpha: 0.95)
          : color.withValues(alpha: 0.3);
      final x = w * i + w / 2;
      final h = size.height * heights[i];
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
