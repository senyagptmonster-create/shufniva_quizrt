import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/brand.dart';
import '../app/store.dart';
import '../app/theme.dart';

/// Sleep log. A vertical feed of nights with a bar per entry — the record is
/// the interface, there is no dashboard.
class ProductApp extends StatefulWidget {
  const ProductApp({super.key});

  @override
  State<ProductApp> createState() => _ProductAppState();
}

class _Night {
  final int stamp;
  final int minutes;
  final int quality; // 1..5
  final String note;

  const _Night({
    required this.stamp,
    required this.minutes,
    required this.quality,
    required this.note,
  });

  Map<String, dynamic> toMap() => {
    'stamp': stamp,
    'minutes': minutes,
    'quality': quality,
    'note': note,
  };

  static _Night? fromMap(Map<String, dynamic> map) {
    final stamp = map['stamp'];
    final minutes = map['minutes'];
    final quality = map['quality'];
    if (stamp is! int) return null;
    if (minutes is! int || minutes <= 0) return null;
    final note = map['note'];
    return _Night(
      stamp: stamp,
      minutes: minutes,
      quality: quality is int ? quality.clamp(1, 5) : 3,
      note: note is String ? note : '',
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

class _ProductAppState extends State<ProductApp> {
  static const _kNights = 'sl_nights';

  List<_Night> _nights = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await Store.getRecords(_kNights);
    final parsed = <_Night>[];
    for (final r in raw) {
      final n = _Night.fromMap(r);
      if (n != null) parsed.add(n);
    }
    parsed.sort((a, b) => b.stamp.compareTo(a.stamp));
    if (!mounted) return;
    setState(() {
      _nights = parsed;
      _loading = false;
    });
  }

  double get _averageHours {
    if (_nights.isEmpty) return 0;
    final total = _nights.fold<int>(0, (s, n) => s + n.minutes);
    return total / _nights.length / 60;
  }

  double get _averageQuality {
    if (_nights.isEmpty) return 0;
    return _nights.fold<int>(0, (s, n) => s + n.quality) / _nights.length;
  }

  Future<void> _addNight() async {
    var hours = 7;
    var minutes = 30;
    var quality = 3;
    final noteController = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(kRadius)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: StatefulBuilder(
          builder: (context, setLocal) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Log last night', style: AppTheme.display(20)),
                const SizedBox(height: 18),
                Text(
                  'Duration  ${hours}h ${minutes.toString().padLeft(2, '0')}m',
                  style: AppTheme.text(14, color: AppTheme.textSecondary),
                ),
                Slider(
                  value: (hours * 60 + minutes).toDouble(),
                  min: 180,
                  max: 720,
                  divisions: 36,
                  activeColor: cAccent,
                  onChanged: (v) => setLocal(() {
                    final total = v.round();
                    hours = total ~/ 60;
                    minutes = total % 60;
                  }),
                ),
                const SizedBox(height: 10),
                Text(
                  'Quality',
                  style: AppTheme.text(14, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setLocal(() => quality = i),
                          child: Container(
                            margin: EdgeInsets.only(right: i == 5 ? 0 : 8),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: AppTheme.radiusOf(0.6),
                              color: i <= quality
                                  ? cAlt.withValues(alpha: 0.20)
                                  : Colors.transparent,
                              border: Border.all(
                                color: i <= quality ? cAlt : AppTheme.border,
                              ),
                            ),
                            child: Text(
                              '$i',
                              style: AppTheme.text(
                                15,
                                weight: FontWeight.w700,
                                color: i <= quality
                                    ? cAlt
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Save night'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final note = noteController.text.trim();
    noteController.dispose();
    if (saved != true) return;

    final now = DateTime.now();
    final night = _Night(
      stamp: now.millisecondsSinceEpoch,
      minutes: hours * 60 + minutes,
      quality: quality,
      note: note,
    );
    await Store.addRecord(_kNights, night.toMap());
    await _load();
  }

  Future<void> _delete(_Night night) async {
    final rest = [..._nights]..remove(night);
    await Store.setRecords(_kNights, [for (final n in rest) n.toMap()]);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: cBg,
        body: Center(child: CircularProgressIndicator(color: cAccent)),
      );
    }

    return Scaffold(
      backgroundColor: cBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNight,
        backgroundColor: cAccent,
        foregroundColor: AppTheme.onAccent,
        icon: const Icon(Icons.bedtime_rounded),
        label: const Text('Log'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          children: [
            Text(kProductTitle, style: AppTheme.display(26)),
            const SizedBox(height: 2),
            Text(
              kProductTagline,
              style: AppTheme.text(13.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            if (_nights.isNotEmpty) _summary(),
            if (_nights.isNotEmpty) const SizedBox(height: 22),
            if (_nights.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: AppTheme.panel(),
                child: Text(
                  'No nights logged yet. Tap the button to add the first one.',
                  style: AppTheme.text(
                    14,
                    color: AppTheme.textSecondary,
                    height: 1.4,
                  ),
                ),
              )
            else
              for (final n in _nights) _nightRow(n),
          ],
        ),
      ),
    );
  }

  Widget _summary() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.panel(accented: true),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Average',
                  style: AppTheme.text(12.5, color: AppTheme.textSecondary),
                ),
                Text(
                  '${_averageHours.toStringAsFixed(1)} h',
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontSize: 34,
                    height: 1.1,
                    color: cAlt,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_nights.length} night${_nights.length == 1 ? '' : 's'}',
                style: AppTheme.text(13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                'quality ${_averageQuality.toStringAsFixed(1)} / 5',
                style: AppTheme.text(13, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nightRow(_Night n) {
    final date = DateTime.fromMillisecondsSinceEpoch(n.stamp);
    // Полоса относительно девяти часов: столько занимает вся ширина
    final fill = (n.minutes / 540).clamp(0.05, 1.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.panel(outlined: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${date.day} ${_months[date.month - 1]}',
                style: AppTheme.text(
                  14,
                  weight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${n.minutes ~/ 60}h ${(n.minutes % 60).toString().padLeft(2, '0')}m',
                style: AppTheme.text(
                  14,
                  color: cAlt,
                  weight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= n.quality ? cAlt : AppTheme.border,
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                onPressed: () => _delete(n),
                icon: const Icon(Icons.close_rounded, size: 17),
                color: AppTheme.textMuted,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: AppTheme.border,
                  ),
                ),
                Container(
                  height: 8,
                  width: math.max(8, c.maxWidth * fill),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: cAlt,
                  ),
                ),
              ],
            ),
          ),
          if (n.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              n.note,
              style: AppTheme.text(
                13,
                color: AppTheme.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
