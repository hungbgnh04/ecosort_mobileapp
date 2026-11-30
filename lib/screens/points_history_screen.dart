import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../services/points_service.dart';

class PointsHistoryScreen extends StatefulWidget {
  const PointsHistoryScreen({super.key});

  @override
  State<PointsHistoryScreen> createState() => _PointsHistoryScreenState();
}

class _PointsHistoryScreenState extends State<PointsHistoryScreen> {
  List<PointsEvent> _events = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final events = await PointsService.instance.getHistory(limit: 50);
    if (!mounted) return;
    setState(() {
      _events = events;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử điểm')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: EcoTheme.surfaceLow,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(Icons.cloud_done_outlined, color: EcoTheme.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Lịch sử trên thiết bị. Kéo xuống để làm mới dữ liệu gần nhất.',
                      style: TextStyle(color: EcoTheme.muted, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_events.isEmpty)
              const _EmptyHistory()
            else
              for (final event in _events) ...[
                _HistoryRow(event: event),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: EcoTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EcoTheme.outlineVariant),
      ),
      child: const Column(
        children: [
          Icon(Icons.history_rounded, color: EcoTheme.muted, size: 38),
          SizedBox(height: 10),
          Text(
            'Chưa có lịch sử điểm',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 4),
          Text(
            'Hoàn thành hướng dẫn hoặc nhiệm vụ để nhận điểm xanh đầu tiên.',
            textAlign: TextAlign.center,
            style: TextStyle(color: EcoTheme.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final PointsEvent event;

  const _HistoryRow({required this.event});

  @override
  Widget build(BuildContext context) {
    final positive = event.points >= 0;
    final local = event.at.toLocal();
    final date =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EcoTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: EcoTheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (positive ? EcoTheme.success : Colors.redAccent)
                  .withValues(alpha: 0.1),
            ),
            child: Icon(
              positive ? Icons.add_rounded : Icons.remove_rounded,
              color: positive ? EcoTheme.success : Colors.redAccent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  date,
                  style: const TextStyle(color: EcoTheme.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : ''}${event.points}',
            style: TextStyle(
              color: positive ? EcoTheme.success : Colors.redAccent,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
