import 'package:flutter/material.dart';

import '../theme/wahana_colors.dart';

class ScopeClusterOption {
  final int id;
  final String code;
  final String name;

  const ScopeClusterOption({
    required this.id,
    required this.code,
    required this.name,
  });

  factory ScopeClusterOption.fromJson(Map<String, dynamic> j) =>
      ScopeClusterOption(
        id: (j['id'] is num)
            ? (j['id'] as num).toInt()
            : int.tryParse('${j['id'] ?? 0}') ?? 0,
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
      );
}

class ScopeTapOption {
  final int id;
  final String code;
  final String name;
  final int? clusterId;

  const ScopeTapOption({
    required this.id,
    required this.code,
    required this.name,
    this.clusterId,
  });

  factory ScopeTapOption.fromJson(Map<String, dynamic> j) => ScopeTapOption(
        id: (j['id'] is num)
            ? (j['id'] as num).toInt()
            : int.tryParse('${j['id'] ?? 0}') ?? 0,
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        clusterId: j['cluster_id'] == null
            ? null
            : ((j['cluster_id'] is num)
                ? (j['cluster_id'] as num).toInt()
                : int.tryParse('${j['cluster_id']}')),
      );
}

class ScopeSalesOption {
  final int id;
  final String code;
  final String name;
  final int? tapId;
  final String tapName;
  final int? clusterId;

  const ScopeSalesOption({
    required this.id,
    required this.code,
    required this.name,
    this.tapId,
    this.tapName = '',
    this.clusterId,
  });

  factory ScopeSalesOption.fromJson(Map<String, dynamic> j) => ScopeSalesOption(
        id: (j['id'] is num)
            ? (j['id'] as num).toInt()
            : int.tryParse('${j['id'] ?? 0}') ?? 0,
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        tapId: j['tap_id'] == null
            ? null
            : ((j['tap_id'] is num)
                ? (j['tap_id'] as num).toInt()
                : int.tryParse('${j['tap_id']}')),
        tapName: (j['tap_name'] ?? '').toString(),
        clusterId: j['cluster_id'] == null
            ? null
            : ((j['cluster_id'] is num)
                ? (j['cluster_id'] as num).toInt()
                : int.tryParse('${j['cluster_id']}')),
      );
}

class MobileScopeFiltersData {
  final String level;
  final bool canFilter;
  final bool canFilterCluster;
  final int? lockedClusterId;
  final String? lockedClusterName;
  final List<ScopeClusterOption> clusters;
  final List<ScopeTapOption> taps;
  final List<ScopeSalesOption> sales;

  const MobileScopeFiltersData({
    required this.level,
    required this.canFilter,
    required this.canFilterCluster,
    this.lockedClusterId,
    this.lockedClusterName,
    this.clusters = const [],
    this.taps = const [],
    this.sales = const [],
  });

  factory MobileScopeFiltersData.fromJson(Map<String, dynamic> j) {
    final rawClusters = (j['clusters'] as List?) ?? const [];
    final rawTaps = (j['taps'] as List?) ?? const [];
    final rawSales = (j['sales'] as List?) ?? const [];

    return MobileScopeFiltersData(
      level: (j['level'] ?? 'SALES').toString().toUpperCase(),
      canFilter: j['can_filter'] == true,
      canFilterCluster: j['can_filter_cluster'] == true,
      lockedClusterId: j['locked_cluster_id'] == null
          ? null
          : ((j['locked_cluster_id'] is num)
              ? (j['locked_cluster_id'] as num).toInt()
              : int.tryParse('${j['locked_cluster_id']}')),
      lockedClusterName: j['locked_cluster_name']?.toString(),
      clusters: rawClusters
          .whereType<Map>()
          .map((e) => ScopeClusterOption.fromJson(e.cast<String, dynamic>()))
          .toList(),
      taps: rawTaps
          .whereType<Map>()
          .map((e) => ScopeTapOption.fromJson(e.cast<String, dynamic>()))
          .toList(),
      sales: rawSales
          .whereType<Map>()
          .map((e) => ScopeSalesOption.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}

class MobileScopeSelection {
  final int? clusterId;
  final int? tapId;
  final int? salesId;

  const MobileScopeSelection({
    this.clusterId,
    this.tapId,
    this.salesId,
  });

  bool get hasAnyFilter => clusterId != null || tapId != null || salesId != null;

  String buildPillLabel(MobileScopeFiltersData filters) {
    final List<String> parts = [];

    if (filters.canFilterCluster) {
      if (clusterId != null) {
        final match = filters.clusters.where((c) => c.id == clusterId);
        parts.add(match.isNotEmpty ? match.first.name : 'Cluster #$clusterId');
      } else {
        parts.add('Semua Cluster');
      }
    } else if (filters.lockedClusterName != null &&
        filters.lockedClusterName!.trim().isNotEmpty &&
        filters.lockedClusterName != '-') {
      parts.add(filters.lockedClusterName!.trim());
    }

    if (tapId != null) {
      final match = filters.taps.where((t) => t.id == tapId);
      parts.add(match.isNotEmpty ? match.first.name : 'TAP #$tapId');
    } else {
      parts.add('Semua TAP');
    }

    if (salesId != null) {
      final match = filters.sales.where((s) => s.id == salesId);
      parts.add(match.isNotEmpty ? match.first.name : 'Sales #$salesId');
    } else {
      parts.add('Semua Sales');
    }

    return parts.join(' • ');
  }
}

/// 1 baris tipis Scope Pill di atas Flip Card (Dashboard) & di Riwayat Penjualan.
class MobileScopeFilterPill extends StatelessWidget {
  final MobileScopeFiltersData filters;
  final MobileScopeSelection selection;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final bool loading;

  const MobileScopeFilterPill({
    super.key,
    required this.filters,
    required this.selection,
    required this.onTap,
    this.onClear,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!filters.canFilter) return const SizedBox.shrink();

    final bool active = selection.hasAnyFilter;
    final String label = selection.buildPillLabel(filters);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          decoration: BoxDecoration(
            color: active
                ? WahanaColors.maroon.withValues(alpha: 0.08)
                : WahanaColors.white,
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(
              color: active
                  ? WahanaColors.maroon.withValues(alpha: 0.35)
                  : WahanaColors.skeleton,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                filters.canFilterCluster
                    ? Icons.public_rounded
                    : Icons.location_on_rounded,
                size: 15.0,
                color: active ? WahanaColors.maroon : WahanaColors.textSecondary,
              ),
              const SizedBox(width: 7.0),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.0,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color: WahanaColors.maroon,
                  borderRadius: BorderRadius.circular(6.0),
                ),
                child: Text(
                  filters.level,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: WahanaColors.white,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 7.0),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? WahanaColors.maroon
                        : WahanaColors.textPrimary,
                  ),
                ),
              ),
              if (loading) ...[
                const SizedBox(width: 6.0),
                const SizedBox(
                  width: 13.0,
                  height: 13.0,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.0,
                    color: WahanaColors.maroon,
                  ),
                ),
              ] else if (active && onClear != null) ...[
                const SizedBox(width: 4.0),
                GestureDetector(
                  onTap: onClear,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.all(2.0),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16.0,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(width: 4.0),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18.0,
                  color: WahanaColors.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom Sheet Filter Scope (Cluster -> TAP -> Sales) dengan pencarian cepat.
Future<MobileScopeSelection?> showMobileScopeFilterSheet(
  BuildContext context, {
  required MobileScopeFiltersData filters,
  required MobileScopeSelection current,
}) {
  return showModalBottomSheet<MobileScopeSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ScopeFilterSheetContent(
      filters: filters,
      initial: current,
    ),
  );
}

class _ScopeFilterSheetContent extends StatefulWidget {
  final MobileScopeFiltersData filters;
  final MobileScopeSelection initial;

  const _ScopeFilterSheetContent({
    required this.filters,
    required this.initial,
  });

  @override
  State<_ScopeFilterSheetContent> createState() =>
      _ScopeFilterSheetContentState();
}

class _ScopeFilterSheetContentState extends State<_ScopeFilterSheetContent> {
  int? _clusterId;
  int? _tapId;
  int? _salesId;

  @override
  void initState() {
    super.initState();
    _clusterId = widget.filters.canFilterCluster
        ? widget.initial.clusterId
        : widget.filters.lockedClusterId;
    _tapId = widget.initial.tapId;
    _salesId = widget.initial.salesId;
  }

  List<ScopeTapOption> get _availableTaps {
    if (_clusterId == null) return widget.filters.taps;
    return widget.filters.taps
        .where((t) => t.clusterId == _clusterId)
        .toList();
  }

  List<ScopeSalesOption> get _availableSales {
    return widget.filters.sales.where((s) {
      if (_clusterId != null && s.clusterId != _clusterId) return false;
      if (_tapId != null && s.tapId != _tapId) return false;
      return true;
    }).toList();
  }

  String _clusterLabel() {
    if (!widget.filters.canFilterCluster) {
      return widget.filters.lockedClusterName ?? 'Cluster Anda';
    }
    if (_clusterId == null) return 'Semua Cluster';
    final m = widget.filters.clusters.where((c) => c.id == _clusterId);
    return m.isNotEmpty ? m.first.name : 'Semua Cluster';
  }

  String _tapLabel() {
    if (_tapId == null) return 'Semua TAP';
    final m = widget.filters.taps.where((t) => t.id == _tapId);
    return m.isNotEmpty ? m.first.name : 'Semua TAP';
  }

  String _salesLabel() {
    if (_salesId == null) return 'Semua Sales';
    final m = widget.filters.sales.where((s) => s.id == _salesId);
    return m.isNotEmpty
        ? '${m.first.name}${m.first.code.isNotEmpty ? ' (${m.first.code})' : ''}'
        : 'Semua Sales';
  }

  Future<void> _pickOption({
    required String title,
    required String allLabel,
    required List<({int id, String title, String subtitle})> items,
    required int? selectedId,
    required ValueChanged<int?> onSelected,
  }) async {
    final TextEditingController qCtrl = TextEditingController();
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = qCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? items
                : items
                    .where((it) =>
                        it.title.toLowerCase().contains(q) ||
                        it.subtitle.toLowerCase().contains(q))
                    .toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.68,
              decoration: const BoxDecoration(
                color: WahanaColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
              ),
              padding: EdgeInsets.only(
                left: 18.0,
                right: 18.0,
                top: 12.0,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40.0,
                      height: 4.0,
                      decoration: BoxDecoration(
                        color: WahanaColors.skeleton,
                        borderRadius: BorderRadius.circular(2.0),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12.0),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  TextField(
                    controller: qCtrl,
                    onChanged: (_) => setModalState(() {}),
                    style: const TextStyle(fontSize: 13.0),
                    decoration: InputDecoration(
                      hintText: 'Ketik untuk mencari...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18.0),
                      isDense: true,
                      filled: true,
                      fillColor: WahanaColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.0),
                        borderSide: const BorderSide(color: WahanaColors.skeleton),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.0),
                        borderSide: const BorderSide(color: WahanaColors.skeleton),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Expanded(
                    child: ListView(
                      children: [
                        ListTile(
                          dense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 6.0),
                          title: Text(
                            allLabel,
                            style: TextStyle(
                              fontSize: 13.0,
                              fontWeight: selectedId == null
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: selectedId == null
                                  ? WahanaColors.maroon
                                  : WahanaColors.textPrimary,
                            ),
                          ),
                          trailing: selectedId == null
                              ? const Icon(Icons.check_circle_rounded,
                                  color: WahanaColors.maroon, size: 18.0)
                              : null,
                          onTap: () => Navigator.of(ctx).pop(-1),
                        ),
                        const Divider(height: 1.0),
                        ...filtered.map((it) {
                          final isSel = selectedId == it.id;
                          return ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 6.0),
                            title: Text(
                              it.title,
                              style: TextStyle(
                                fontSize: 13.0,
                                fontWeight:
                                    isSel ? FontWeight.w800 : FontWeight.w600,
                                color: isSel
                                    ? WahanaColors.maroon
                                    : WahanaColors.textPrimary,
                              ),
                            ),
                            subtitle: it.subtitle.isNotEmpty
                                ? Text(
                                    it.subtitle,
                                    style: const TextStyle(
                                      fontSize: 11.0,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  )
                                : null,
                            trailing: isSel
                                ? const Icon(Icons.check_circle_rounded,
                                    color: WahanaColors.maroon, size: 18.0)
                                : null,
                            onTap: () => Navigator.of(ctx).pop(it.id),
                          );
                        }),
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24.0),
                            child: Center(
                              child: Text(
                                'Data tidak ditemukan',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    qCtrl.dispose();

    if (result == null) return;
    if (result == -1) {
      onSelected(null);
    } else {
      onSelected(result);
    }
  }

  Widget _buildSelectorTile({
    required String label,
    required String value,
    required IconData icon,
    bool locked = false,
    VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: WahanaColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6.0),
        InkWell(
          onTap: locked ? null : onTap,
          borderRadius: BorderRadius.circular(12.0),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 11.0,
            ),
            decoration: BoxDecoration(
              color: locked ? WahanaColors.background : WahanaColors.white,
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: WahanaColors.skeleton),
            ),
            child: Row(
              children: [
                Icon(icon, size: 16.0, color: WahanaColors.maroon),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: locked
                          ? WahanaColors.textSecondary
                          : WahanaColors.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  locked
                      ? Icons.lock_outline_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18.0,
                  color: WahanaColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WahanaColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 20.0),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: WahanaColors.skeleton,
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            const SizedBox(height: 14.0),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filter Cakupan Penjualan',
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: WahanaColors.maroon.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    'Level ${widget.filters.level}',
                    style: const TextStyle(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14.0),

            // 1. Cluster (Aktif untuk GM, Terkunci untuk BM/SPV)
            _buildSelectorTile(
              label: widget.filters.canFilterCluster
                  ? 'Cluster'
                  : 'Cluster (Wilayah Anda)',
              value: _clusterLabel(),
              icon: Icons.public_rounded,
              locked: !widget.filters.canFilterCluster,
              onTap: () => _pickOption(
                title: 'Pilih Cluster',
                allLabel: 'Semua Cluster',
                selectedId: _clusterId,
                items: widget.filters.clusters
                    .map((c) => (id: c.id, title: c.name, subtitle: c.code))
                    .toList(),
                onSelected: (val) {
                  setState(() {
                    _clusterId = val;
                    _tapId = null;
                    _salesId = null;
                  });
                },
              ),
            ),
            const SizedBox(height: 12.0),

            // 2. TAP
            _buildSelectorTile(
              label: 'TAP',
              value: _tapLabel(),
              icon: Icons.store_mall_directory_rounded,
              onTap: () => _pickOption(
                title: 'Pilih TAP',
                allLabel: 'Semua TAP',
                selectedId: _tapId,
                items: _availableTaps
                    .map((t) => (id: t.id, title: t.name, subtitle: t.code))
                    .toList(),
                onSelected: (val) {
                  setState(() {
                    _tapId = val;
                    _salesId = null;
                  });
                },
              ),
            ),
            const SizedBox(height: 12.0),

            // 3. Sales
            _buildSelectorTile(
              label: 'Sales',
              value: _salesLabel(),
              icon: Icons.person_rounded,
              onTap: () => _pickOption(
                title: 'Pilih Sales',
                allLabel: 'Semua Sales',
                selectedId: _salesId,
                items: _availableSales
                    .map((s) => (
                          id: s.id,
                          title: s.name,
                          subtitle:
                              '${s.code}${s.tapName.isNotEmpty ? ' • ${s.tapName}' : ''}',
                        ))
                    .toList(),
                onSelected: (val) {
                  setState(() {
                    _salesId = val;
                  });
                },
              ),
            ),

            const SizedBox(height: 18.0),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop(const MobileScopeSelection());
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WahanaColors.textPrimary,
                      side: const BorderSide(color: WahanaColors.skeleton),
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                    ),
                    child: const Text(
                      'Reset Semua',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop(
                        MobileScopeSelection(
                          clusterId: widget.filters.canFilterCluster
                              ? _clusterId
                              : null,
                          tapId: _tapId,
                          salesId: _salesId,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WahanaColors.maroon,
                      foregroundColor: WahanaColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                    ),
                    child: const Text(
                      'Terapkan Filter',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
