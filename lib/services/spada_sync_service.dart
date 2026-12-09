import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/spada_deadline.dart';
import 'notification_service.dart';

class SpadaSyncResult {
  final bool loggedIn;
  final int totalActive;
  final int newlyAdded;
  final int notificationsScheduled;

  const SpadaSyncResult({
    required this.loggedIn,
    required this.totalActive,
    required this.newlyAdded,
    required this.notificationsScheduled,
  });
}

class SpadaSyncService {
  SpadaSyncService._();
  static final SpadaSyncService instance = SpadaSyncService._();

  static const String _storageKey = 'ummetro_spada_deadlines_v1';
  static const String _lastSyncKey = 'ummetro_spada_last_sync_ms';

  final ValueNotifier<List<SpadaDeadline>> deadlinesNotifier =
      ValueNotifier<List<SpadaDeadline>>([]);
  final ValueNotifier<DateTime?> lastSyncedNotifier =
      ValueNotifier<DateTime?>(null);

  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = SpadaDeadline.decodeList(raw);
        final active = _pruneAndSort(decoded);
        deadlinesNotifier.value = active;
      } catch (_) {
        deadlinesNotifier.value = [];
      }
    }
    final lastMs = prefs.getInt(_lastSyncKey);
    if (lastMs != null) {
      lastSyncedNotifier.value = DateTime.fromMillisecondsSinceEpoch(lastMs);
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      SpadaDeadline.encodeList(deadlinesNotifier.value),
    );
    if (lastSyncedNotifier.value != null) {
      await prefs.setInt(
        _lastSyncKey,
        lastSyncedNotifier.value!.millisecondsSinceEpoch,
      );
    }
  }

  List<SpadaDeadline> _pruneAndSort(List<SpadaDeadline> list) {
    final cutoff = DateTime.now()
        .subtract(const Duration(hours: 12))
        .millisecondsSinceEpoch;
    final filtered = list.where((e) => e.dueDateMs >= cutoff).toList()
      ..sort((a, b) => a.dueDateMs.compareTo(b.dueDateMs));
    return filtered;
  }

  /// Runs inside the user's logged-in SPADA WebView using Moodle's own
  /// client-side AJAX service and visible DOM fallback.
  /// Formatted as an async function body for `callAsyncJavaScript`.
  static const String extractEventsJs = r'''
      try {
        const href = window.location.href || '';
        const isLoginPage = href.includes('/login/index.php') ||
          !!document.querySelector('form#login, input[name="username"][type="text"]');
        const sesskey = (window.M && window.M.cfg && window.M.cfg.sesskey) ? window.M.cfg.sesskey : '';
        const hasUserMenu = !!document.querySelector('.usermenu, [data-region="timeline-view"], #page-my-index');
        if (isLoginPage && !sesskey) {
          return JSON.stringify({ loggedIn: false, events: [] });
        }
        if (!sesskey && !hasUserMenu) {
          return JSON.stringify({ loggedIn: false, events: [] });
        }

        const collected = new Map();
        const addEvent = (item) => {
          if (!item || !item.title || !item.dueDateMs || isNaN(item.dueDateMs)) return;
          const key = item.id || (item.url + '|' + item.dueDateMs);
          if (!collected.has(key)) {
            collected.set(key, item);
          }
        };

        if (sesskey) {
          try {
            const nowSec = Math.floor(Date.now() / 1000);
            const payload = [{
              index: 0,
              methodname: 'core_calendar_get_action_events_by_timesort',
              args: {
                limitnum: 30,
                timesortfrom: nowSec - 3600,
                timesortto: nowSec + (21 * 86400),
                limittononsuspendedevents: true
              }
            }];
            const res = await fetch('/lib/ajax/service.php?sesskey=' + encodeURIComponent(sesskey) + '&info=core_calendar_get_action_events_by_timesort', {
              method: 'POST',
              credentials: 'same-origin',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify(payload)
            });
            if (res.ok) {
              const json = await res.json();
              const events = (json && json[0] && !json[0].error && json[0].data && json[0].data.events) ? json[0].data.events : [];
              for (const ev of events) {
                const ts = Number(ev.timesort || ev.timestart || 0);
                if (!ts) continue;
                const url = (ev.action && ev.action.url) ? ev.action.url : (ev.url || window.location.origin + '/my/');
                const mod = (ev.modulename || '').toLowerCase();
                const type = mod.includes('assign') ? 'assign'
                  : mod.includes('attendance') ? 'attendance'
                  : mod.includes('quiz') ? 'quiz'
                  : 'other';
                addEvent({
                  id: 'moodle_' + String(ev.id || url),
                  title: String(ev.name || ev.activityname || 'Aktivitas SPADA').trim(),
                  courseName: String((ev.course && (ev.course.fullname || ev.course.shortname)) || 'SPADA UM Metro').trim(),
                  moduleType: type,
                  dueDateMs: ts * 1000,
                  url: String(url)
                });
              }
            }
          } catch (_) {}
        }

        const domNodes = document.querySelectorAll('[data-region="event-list-item"], .block_calendar_upcoming .event, [data-event-id]');
        for (const node of domNodes) {
          try {
            const link = node.querySelector('a[href*="/mod/"], a[href*="/calendar/view.php"], a[href]');
            if (!link) continue;
            const title = (link.textContent || '').trim();
            if (!title) continue;
            const url = link.href || href;
            let dueMs = 0;

            const timeEl = node.querySelector('time[datetime], [data-timestamp]');
            if (timeEl) {
              const rawTs = timeEl.getAttribute('data-timestamp');
              const rawDt = timeEl.getAttribute('datetime');
              if (rawTs && !isNaN(Number(rawTs))) {
                dueMs = Number(rawTs) * 1000;
              } else if (rawDt) {
                dueMs = Date.parse(rawDt);
              }
            }
            if (!dueMs) {
              const m = url.match(/[?&]time=(\d{9,12})/);
              if (m) dueMs = Number(m[1]) * 1000;
            }
            if (!dueMs) continue;

            const courseEl = node.querySelector('.text-muted, .course, small');
            const courseName = courseEl ? courseEl.textContent.trim() : 'SPADA UM Metro';
            const lowerUrl = url.toLowerCase();
            const type = lowerUrl.includes('/mod/assign') ? 'assign'
              : lowerUrl.includes('/mod/attendance') ? 'attendance'
              : lowerUrl.includes('/mod/quiz') ? 'quiz'
              : 'other';

            addEvent({
              id: 'dom_' + (node.getAttribute('data-event-id') || url),
              title,
              courseName: courseName || 'SPADA UM Metro',
              moduleType: type,
              dueDateMs: dueMs,
              url
            });
          } catch (_) {}
        }

        return JSON.stringify({
          loggedIn: true,
          events: Array.from(collected.values())
        });
      } catch (e) {
        return JSON.stringify({ loggedIn: false, events: [], error: String(e) });
      }
  ''';

  Future<SpadaSyncResult> ingestRawResult(dynamic rawResult) async {
    await ensureLoaded();
    if (rawResult == null) {
      return SpadaSyncResult(
        loggedIn: false,
        totalActive: deadlinesNotifier.value.length,
        newlyAdded: 0,
        notificationsScheduled: 0,
      );
    }

    Map<String, dynamic> parsed;
    if (rawResult is String) {
      parsed = jsonDecode(rawResult) as Map<String, dynamic>;
    } else if (rawResult is Map) {
      parsed = Map<String, dynamic>.from(rawResult);
    } else {
      return SpadaSyncResult(
        loggedIn: false,
        totalActive: deadlinesNotifier.value.length,
        newlyAdded: 0,
        notificationsScheduled: 0,
      );
    }

    final loggedIn = parsed['loggedIn'] == true;
    if (!loggedIn) {
      return SpadaSyncResult(
        loggedIn: false,
        totalActive: deadlinesNotifier.value.length,
        newlyAdded: 0,
        notificationsScheduled: 0,
      );
    }

    final existingById = {
      for (final item in deadlinesNotifier.value) item.id: item,
    };

    final rawEvents = (parsed['events'] as List<dynamic>?) ?? const [];
    var newlyAdded = 0;

    for (final entry in rawEvents) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      final id = map['id']?.toString() ?? '';
      final title = map['title']?.toString().trim() ?? '';
      final url = map['url']?.toString().trim() ?? '';
      final dueMsRaw = map['dueDateMs'];
      final dueDateMs = dueMsRaw is num ? dueMsRaw.toInt() : 0;
      if (id.isEmpty || title.isEmpty || url.isEmpty || dueDateMs <= 0) {
        continue;
      }

      final previous = existingById[id];
      if (previous == null) {
        newlyAdded++;
      }
      existingById[id] = SpadaDeadline(
        id: id,
        title: title,
        courseName: map['courseName']?.toString().trim().isNotEmpty == true
            ? map['courseName'].toString().trim()
            : 'SPADA UM Metro',
        moduleType: map['moduleType']?.toString() ?? 'other',
        dueDateMs: dueDateMs,
        url: url,
        enabled: previous?.enabled ?? true,
      );
    }

    final updated = _pruneAndSort(existingById.values.toList());
    deadlinesNotifier.value = updated;
    lastSyncedNotifier.value = DateTime.now();
    await _persist();

    final scheduled = await NotificationService.instance.syncAllDeadlines(updated);

    return SpadaSyncResult(
      loggedIn: true,
      totalActive: updated.length,
      newlyAdded: newlyAdded,
      notificationsScheduled: scheduled,
    );
  }

  Future<void> toggleDeadline(SpadaDeadline item, bool enabled) async {
    await ensureLoaded();
    final updatedItem = item.copyWith(enabled: enabled);
    deadlinesNotifier.value = deadlinesNotifier.value
        .map((e) => e.id == item.id ? updatedItem : e)
        .toList();
    await _persist();
    await NotificationService.instance.syncSingleDeadline(updatedItem);
  }

  Future<void> clearAll() async {
    await ensureLoaded();
    for (final item in deadlinesNotifier.value) {
      await NotificationService.instance.cancelDeadlineNotifications(item);
    }
    deadlinesNotifier.value = [];
    lastSyncedNotifier.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    await prefs.remove(_lastSyncKey);
  }
}
