import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/portal_config.dart';
import '../models/class_reminder.dart';
import '../models/spada_deadline.dart';
import '../services/notification_service.dart';
import '../services/spada_sync_service.dart';

class ToolsScreen extends StatefulWidget {
  final void Function(int tabIndex, String url) onOpenPortalUrl;
  final Future<void> Function() onClearSession;
  final Future<void> Function() onSyncSpadaNow;

  const ToolsScreen({
    super.key,
    required this.onOpenPortalUrl,
    required this.onClearSession,
    required this.onSyncSpadaNow,
  });

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  static const String _storageKey = 'ummetro_class_reminders_v1';
  List<ClassReminder> _reminders = [];
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    SpadaSyncService.instance.ensureLoaded();
    _loadReminders();
  }

  Future<void> _loadReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _reminders = ClassReminder.decodeList(raw);
      } catch (_) {
        _reminders = [];
      }
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _saveReminders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, ClassReminder.encodeList(_reminders));
  }

  Future<void> _handleSyncSpada() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await widget.onSyncSpadaNow();
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
      }
    }
  }

  Future<void> _addReminderDialog() async {
    final courseController = TextEditingController();
    final noteController = TextEditingController();
    String portalTarget = 'spada';
    int selectedDay = DateTime.now().weekday;
    TimeOfDay selectedTime = const TimeOfDay(hour: 8, minute: 0);

    final created = await showModalBottomSheet<ClassReminder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tambah Pengingat Absen / Kuliah',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: courseController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama Mata Kuliah / Kegiatan',
                        hintText: 'Contoh: Pemrograman Mobile',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'spada',
                          label: Text('SPADA'),
                          icon: Icon(Icons.school_outlined),
                        ),
                        ButtonSegment(
                          value: 'siakad',
                          label: Text('SIAKAD'),
                          icon: Icon(Icons.account_balance_outlined),
                        ),
                      ],
                      selected: {portalTarget},
                      onSelectionChanged: (val) {
                        setModalState(() => portalTarget = val.first);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedDay,
                            decoration: const InputDecoration(
                              labelText: 'Hari',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(value: 1, child: Text('Senin')),
                              DropdownMenuItem(value: 2, child: Text('Selasa')),
                              DropdownMenuItem(value: 3, child: Text('Rabu')),
                              DropdownMenuItem(value: 4, child: Text('Kamis')),
                              DropdownMenuItem(value: 5, child: Text('Jumat')),
                              DropdownMenuItem(value: 6, child: Text('Sabtu')),
                              DropdownMenuItem(value: 7, child: Text('Minggu')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedDay = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: ctx,
                                initialTime: selectedTime,
                              );
                              if (picked != null) {
                                setModalState(() => selectedTime = picked);
                              }
                            },
                            icon: const Icon(Icons.access_time),
                            label: Text(
                              '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Catatan (opsional)',
                        hintText: 'Contoh: Cek presensi & kumpul tugas',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () {
                        final course = courseController.text.trim();
                        if (course.isEmpty) return;
                        final nowMs = DateTime.now().millisecondsSinceEpoch;
                        Navigator.of(ctx).pop(
                          ClassReminder(
                            id: '$nowMs',
                            notificationId: 100000000 + (nowMs % 90000000),
                            courseName: course,
                            portalTarget: portalTarget,
                            dayOfWeek: selectedDay,
                            hour: selectedTime.hour,
                            minute: selectedTime.minute,
                            enabled: true,
                            note: noteController.text.trim(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Simpan Pengingat'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    courseController.dispose();
    noteController.dispose();

    if (created == null) return;

    setState(() {
      _reminders = [..._reminders, created];
    });
    await _saveReminders();
    try {
      await NotificationService.instance.syncReminder(created);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pengingat ${created.courseName} aktif setiap ${created.dayLabel} ${created.formattedTime}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Jadwal tersimpan, izin notifikasi gagal: $e')),
        );
      }
    }
  }

  Future<void> _toggleReminder(ClassReminder item, bool value) async {
    final updated = item.copyWith(enabled: value);
    setState(() {
      _reminders = _reminders
          .map((e) => e.id == item.id ? updated : e)
          .toList();
    });
    await _saveReminders();
    await NotificationService.instance.syncReminder(updated);
  }

  Future<void> _deleteReminder(ClassReminder item) async {
    setState(() {
      _reminders = _reminders.where((e) => e.id != item.id).toList();
    });
    await _saveReminders();
    await NotificationService.instance.cancelReminder(item.notificationId);
  }

  Future<void> _confirmClearSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Cache & Cookie Sesi?'),
        content: const Text(
          'Semua sesi login SIAKAD dan SPADA (termasuk daftar sinkronisasi deadline) akan dikeluarkan. '
          'Gunakan ini jika ingin ganti akun atau halaman mengalami kendala sesi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus Sesi'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.onClearSession();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cache & cookie sesi berhasil dibersihkan.')),
        );
      }
    }
  }

  String _formatSyncTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return 'Terakhir sinkron: ${dt.day}/${dt.month} $hh:$mm WIB';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pintasan Portal UM Metro',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Langsung buka halaman absen, tugas, atau akademik.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.school_outlined, size: 18),
                      label: const Text('SPADA Beranda'),
                      onPressed: () =>
                          widget.onOpenPortalUrl(0, PortalConfig.spadaHomeUrl),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.dashboard_outlined, size: 18),
                      label: const Text('SPADA Dashboard'),
                      onPressed: () => widget.onOpenPortalUrl(
                        0,
                        PortalConfig.spadaDashboardUrl,
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.login, size: 18),
                      label: const Text('SPADA Login'),
                      onPressed: () =>
                          widget.onOpenPortalUrl(0, PortalConfig.spadaLoginUrl),
                    ),
                    ActionChip(
                      avatar:
                          const Icon(Icons.account_balance_outlined, size: 18),
                      label: const Text('SIAKAD Login'),
                      onPressed: () =>
                          widget.onOpenPortalUrl(1, PortalConfig.siakadLoginUrl),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Deadline & Absen SPADA (Otomatis)',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          ValueListenableBuilder<DateTime?>(
                            valueListenable:
                                SpadaSyncService.instance.lastSyncedNotifier,
                            builder: (context, lastSync, _) {
                              return Text(
                                lastSync != null
                                    ? _formatSyncTime(lastSync)
                                    : 'Otomatis mendeteksi tugas/absen saat Anda login di tab SPADA (notif H-1 hari & H-2 jam).',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: _syncing ? null : _handleSyncSpada,
                      icon: _syncing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync, size: 18),
                      label: const Text('Sinkron'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<List<SpadaDeadline>>(
                  valueListenable: SpadaSyncService.instance.deadlinesNotifier,
                  builder: (context, items, _) {
                    if (items.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest
                              .withAlpha(110),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Belum ada deadline/absen SPADA yang tersinkron.\n'
                          'Masuk ke tab SPADA dan login akun Anda, maka tugas & absen mendatang otomatis muncul dan dijadwalkan ke notifikasi HP.',
                        ),
                      );
                    }
                    return Column(
                      children: items.map((item) {
                        return Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: () => widget.onOpenPortalUrl(0, item.url),
                            leading: CircleAvatar(
                              backgroundColor: colorScheme.primaryContainer,
                              foregroundColor: colorScheme.onPrimaryContainer,
                              child: Icon(
                                item.moduleType == 'attendance'
                                    ? Icons.fact_check_outlined
                                    : item.moduleType == 'quiz'
                                        ? Icons.quiz_outlined
                                        : Icons.assignment_outlined,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              item.title,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${item.typeLabel} • ${item.courseName}\nBatas: ${item.formattedDueDate}',
                            ),
                            isThreeLine: true,
                            trailing: Switch(
                              value: item.enabled,
                              onChanged: (v) => SpadaSyncService.instance
                                  .toggleDeadline(item, v),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pengingat Jadwal Kuliah (Manual)',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pengingat mingguan lokal sesuai jadwal KRS Anda.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _addReminderDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_reminders.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withAlpha(110),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Belum ada jadwal pengingat mingguan.\nTekan "Tambah" untuk membuat jadwal kuliah rutin.',
                    ),
                  )
                else
                  ..._reminders.map(
                    (item) => Card(
                      elevation: 0,
                      color: colorScheme.surfaceContainerLow,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          item.courseName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${item.dayLabel}, ${item.formattedTime} • ${item.portalTarget.toUpperCase()}'
                          '${item.note.isNotEmpty ? '\n${item.note}' : ''}',
                        ),
                        isThreeLine: item.note.isNotEmpty,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: item.enabled,
                              onChanged: (v) => _toggleReminder(item, v),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteReminder(item),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await NotificationService.instance.showTestNotification();
                  },
                  icon: const Icon(Icons.notifications_none),
                  label: const Text('Tes Notifikasi Sekarang'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: const Text('Hapus Cache & Cookie Sesi'),
                subtitle: const Text(
                  'Logout dari semua sesi SIAKAD/SPADA di aplikasi ini',
                ),
                onTap: _confirmClearSession,
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.verified_user_outlined),
                title: Text('Keamanan & Privasi'),
                subtitle: Text(
                  'Login terjadi langsung antara perangkat Anda dan server resmi ummetro.ac.id. '
                  'Aplikasi ini tidak mengirim NIM atau kata sandi ke server mana pun.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
