import 'dart:convert';
import 'dart:core' as core;
import 'dart:core';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

// =========================================================================
// SERVIZIO NOTIFICHE (Android / iOS + gestione sicura su Web)
// =========================================================================
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    tz.initializeTimeZones();

    const androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> scheduleDailyNotifications({
    required bool morningEnabled,
    required TimeOfDay morningTime,
    required bool eveningEnabled,
    required TimeOfDay eveningTime,
  }) async {
    if (kIsWeb) return;
    await init();

    await _plugin.cancel(101);
    await _plugin.cancel(102);

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'one_percent_checkins',
        'Promemoria Check-in 1%',
        channelDescription: 'Notifiche giornaliere mattutine e serali',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    if (morningEnabled) {
      await _plugin.zonedSchedule(
        101,
        '☀️ Check-in Mattutino — 1%',
        'Buongiorno! Registra quante ore hai dormito stanotte.',
        _nextInstanceOfTime(morningTime),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }

    if (eveningEnabled) {
      await _plugin.zonedSchedule(
        102,
        '🌙 Check-in Serale — 1%',
        'Com\'è andata la giornata? Completa i tuoi obiettivi e registra l\'umore.',
        _nextInstanceOfTime(eveningTime),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  tz.TZDateTime _nextInstanceOfTime(TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT', null);
  Intl.defaultLocale = 'it_IT';
  await NotificationService.instance.init();
  runApp(const OnePercentApp());
}

class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };
}

class OnePercentApp extends StatelessWidget {
  const OnePercentApp({super.key});

  @override
  Widget build(BuildContext context) {
    const bgDark = Color(0xFF090D16);
    const cardDark = Color(0xFF111827);
    const borderDark = Color(0xFF1E293B);

    return MaterialApp(
      title: '1% — Crescita Personale',
      debugShowCheckedModeBanner: false,
      scrollBehavior: AppScrollBehavior(),
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bgDark,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          onPrimary: Color(0xFF052E16),
          secondary: Color(0xFF3B82F6),
          tertiary: Color(0xFF8B5CF6),
          error: Color(0xFFEF4444),
          surface: cardDark,
          onSurface: Color(0xFFF1F5F9),
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          ThemeData.dark().textTheme,
        ).apply(
          bodyColor: const Color(0xFFF1F5F9),
          displayColor: const Color(0xFFF8FAFC),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cardDark,
          surfaceTintColor: cardDark,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: cardDark,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: borderDark),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: cardDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: borderDark),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: cardDark,
          indicatorColor: const Color(0xFF10B981).withValues(alpha: 0.2),
        ),
        navigationRailTheme: NavigationRailThemeData(
          backgroundColor: cardDark,
          indicatorColor: const Color(0xFF10B981).withValues(alpha: 0.2),
        ),
      ),
      home: const MainShell(),
    );
  }
}

class DailyActivity {
  final String title;
  final String time;

  DailyActivity({required this.title, required this.time});

  core.Map<String, dynamic> toJson() => {'title': title, 'time': time};

  factory DailyActivity.fromJson(core.Map<String, dynamic> json) =>
      DailyActivity(
        title: (json['title'] ?? '').toString(),
        time: (json['time'] ?? '').toString(),
      );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _navIndex = 0;
  DateTime _selectedDate = DateTime.now();

  bool _morningNotifEnabled = true;
  TimeOfDay _morningNotifTime = const TimeOfDay(hour: 8, minute: 0);
  bool _eveningNotifEnabled = true;
  TimeOfDay _eveningNotifTime = const TimeOfDay(hour: 21, minute: 30);

  List<String> _habits = [
    'Sveglia alle 5:00',
    '5 preghiere giornaliere',
    'Leggere il Corano',
    'Mangiare sano',
    '10.000 passi',
    'Bere acqua (2L)',
    'Plank > 2 min',
    'Studiare > 2 ore',
    'Ripassare argomenti',
    'Schermo < 3 ore',
    'Sistemare la stanza',
    'Preparare il giorno dopo',
    'Niente bibite zuccherate',
    'Doccia',
    'Zero procrastinazione',
  ];

  core.Map<String, int> _habitLogs = {};
  core.Map<String, double> _sleepLogs = {};
  core.Map<String, int> _moodLogs = {};
  core.Map<String, String> _eveningNotes = {};
  core.Map<String, List<DailyActivity>> _dailyActivities = {};

  final ScrollController _dayScrollController = ScrollController();
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _dayScrollController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);
  String get _monthKey => DateFormat('yyyy-MM').format(_selectedDate);
  int get _daysInMonth =>
      DateUtils.getDaysInMonth(_selectedDate.year, _selectedDate.month);

  String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  void _selectDate(DateTime newDate) {
    setState(() {
      _selectedDate = newDate;
      _noteController.text = _eveningNotes[_dateKey] ?? '';
    });
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      final savedHabits = prefs.getStringList('habits_it');
      if (savedHabits != null && savedHabits.isNotEmpty) {
        _habits = savedHabits;
      }

      final hJson = prefs.getString('habitLogs_v2');
      if (hJson != null) {
        final decoded = jsonDecode(hJson) as core.Map<String, dynamic>;
        _habitLogs = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }

      final sJson = prefs.getString('sleepLogs_v2');
      if (sJson != null) {
        final decoded = jsonDecode(sJson) as core.Map<String, dynamic>;
        _sleepLogs =
            decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
      }

      final mJson = prefs.getString('moodLogs_v2');
      if (mJson != null) {
        final decoded = jsonDecode(mJson) as core.Map<String, dynamic>;
        _moodLogs = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }

      final nJson = prefs.getString('eveningNotes_v2');
      if (nJson != null) {
        final decoded = jsonDecode(nJson) as core.Map<String, dynamic>;
        _eveningNotes = decoded.map((k, v) => MapEntry(k, v.toString()));
      }

      final aJson = prefs.getString('dailyActivities_v2');
      if (aJson != null) {
        final decoded = jsonDecode(aJson) as core.Map<String, dynamic>;
        _dailyActivities = decoded.map((k, v) {
          final list = (v as List)
              .map((item) =>
              DailyActivity.fromJson(item as core.Map<String, dynamic>))
              .toList();
          return MapEntry(k, list);
        });
      }

      _morningNotifEnabled = prefs.getBool('morningNotifEnabled') ?? true;
      _morningNotifTime = TimeOfDay(
        hour: prefs.getInt('morningNotifHour') ?? 8,
        minute: prefs.getInt('morningNotifMin') ?? 0,
      );
      _eveningNotifEnabled = prefs.getBool('eveningNotifEnabled') ?? true;
      _eveningNotifTime = TimeOfDay(
        hour: prefs.getInt('eveningNotifHour') ?? 21,
        minute: prefs.getInt('eveningNotifMin') ?? 30,
      );

      _noteController.text = _eveningNotes[_dateKey] ?? '';
    });

    await _applyNotificationSchedule();
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('habits_it', _habits);
    await prefs.setString('habitLogs_v2', jsonEncode(_habitLogs));
    await prefs.setString('sleepLogs_v2', jsonEncode(_sleepLogs));
    await prefs.setString('moodLogs_v2', jsonEncode(_moodLogs));
    await prefs.setString('eveningNotes_v2', jsonEncode(_eveningNotes));

    final encodedActivities = _dailyActivities.map(
          (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
    );
    await prefs.setString('dailyActivities_v2', jsonEncode(encodedActivities));
  }

  Future<void> _saveNotificationPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('morningNotifEnabled', _morningNotifEnabled);
    await prefs.setInt('morningNotifHour', _morningNotifTime.hour);
    await prefs.setInt('morningNotifMin', _morningNotifTime.minute);
    await prefs.setBool('eveningNotifEnabled', _eveningNotifEnabled);
    await prefs.setInt('eveningNotifHour', _eveningNotifTime.hour);
    await prefs.setInt('eveningNotifMin', _eveningNotifTime.minute);
    await _applyNotificationSchedule();
  }

  Future<void> _applyNotificationSchedule() async {
    await NotificationService.instance.scheduleDailyNotifications(
      morningEnabled: _morningNotifEnabled,
      morningTime: _morningNotifTime,
      eveningEnabled: _eveningNotifEnabled,
      eveningTime: _eveningNotifTime,
    );
  }

  void _setHabitState(int habitIdx, String dateKey, int newState) {
    setState(() {
      _habitLogs['${dateKey}_$habitIdx'] = newState;
    });
    _saveData();
  }

  void _cycleHabitState(int habitIdx, String dateKey) {
    final current = _habitLogs['${dateKey}_$habitIdx'] ?? 0;
    _setHabitState(habitIdx, dateKey, (current + 1) % 3);
  }

  // Elimina un obiettivo mensile riallineando gli indici dei log
  void _deleteHabitWithConfirm(int targetIdx) {
    final habitName = _habits[targetIdx];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina Obiettivo'),
        content: Text(
          'Vuoi eliminare "$habitName" dalla lista degli obiettivi mensili?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              setState(() {
                final updatedLogs = <String, int>{};
                _habitLogs.forEach((key, val) {
                  final lastUnderscore = key.lastIndexOf('_');
                  if (lastUnderscore != -1) {
                    final datePart = key.substring(0, lastUnderscore);
                    final idxPart =
                    int.tryParse(key.substring(lastUnderscore + 1));
                    if (idxPart != null) {
                      if (idxPart < targetIdx) {
                        updatedLogs[key] = val;
                      } else if (idxPart > targetIdx) {
                        updatedLogs['${datePart}_${idxPart - 1}'] = val;
                      }
                    }
                  }
                });
                _habits.removeAt(targetIdx);
                _habitLogs = updatedLogs;
              });
              _saveData();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Obiettivo "$habitName" eliminato')),
              );
            },
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
  }

  // Elimina un'attività extra svolta durante il giorno
  void _deleteDailyActivityWithConfirm(int activityIdx) {
    final activities = _dailyActivities[_dateKey] ?? [];
    if (activityIdx < 0 || activityIdx >= activities.length) return;
    final activityTitle = activities[activityIdx].title;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina Attività'),
        content: Text('Vuoi eliminare "$activityTitle"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              setState(() {
                activities.removeAt(activityIdx);
                _dailyActivities[_dateKey] = activities;
              });
              _saveData();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Attività "$activityTitle" eliminata')),
              );
            },
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _showNotificationsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.notifications_active_outlined,
                  color: Color(0xFF10B981)),
              SizedBox(width: 10),
              Expanded(
                child: Text('Promemoria Giornalieri',
                    style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kIsWeb)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Nota Web: Le notifiche push programmate funzionano su Android e iOS. Sul browser vengono salvate nelle preferenze.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Check-in Mattutino',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Ricorda di registrare le ore di sonno'),
                  value: _morningNotifEnabled,
                  onChanged: (val) =>
                      setModalState(() => _morningNotifEnabled = val),
                ),
                if (_morningNotifEnabled)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 8),
                    leading: const Icon(Icons.wb_sunny_outlined,
                        color: Color(0xFF3B82F6)),
                    title: const Text('Orario mattina'),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _morningNotifTime,
                        );
                        if (picked != null) {
                          setModalState(() => _morningNotifTime = picked);
                        }
                      },
                      child: Text(_formatTime(_morningNotifTime)),
                    ),
                  ),
                const Divider(height: 24, color: Color(0xFF1E293B)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Check-in Serale',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle:
                  const Text('Ricorda di chiudere obiettivi e umore'),
                  value: _eveningNotifEnabled,
                  onChanged: (val) =>
                      setModalState(() => _eveningNotifEnabled = val),
                ),
                if (_eveningNotifEnabled)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 8),
                    leading: const Icon(Icons.nights_stay_outlined,
                        color: Color(0xFF8B5CF6)),
                    title: const Text('Orario sera'),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _eveningNotifTime,
                        );
                        if (picked != null) {
                          setModalState(() => _eveningNotifTime = picked);
                        }
                      },
                      child: Text(_formatTime(_eveningNotifTime)),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla')),
            FilledButton(
              onPressed: () async {
                setState(() {});
                await _saveNotificationPrefs();
                if (context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Promemoria aggiornati con successo')),
                  );
                }
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddHabitDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuovo Obiettivo Mensile'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Es. Leggere 20 pagine',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() => _habits.add(controller.text.trim()));
                _saveData();
                Navigator.pop(ctx);
              }
            },
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
  }

  void _showAddDailyActivityDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            'Attività del ${DateFormat('d MMM', 'it_IT').format(_selectedDate)}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Es. Corsa 5 km, Call progetto, Meditazione...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  final list = _dailyActivities[_dateKey] ?? [];
                  list.add(DailyActivity(
                    title: controller.text.trim(),
                    time: DateFormat('HH:mm').format(DateTime.now()),
                  ));
                  _dailyActivities[_dateKey] = list;
                });
                _saveData();
                Navigator.pop(ctx);
              }
            },
            child: const Text('Salva Attività'),
          ),
        ],
      ),
    );
  }

  void _showBackupDialog() {
    final exportStr = jsonEncode({
      'habits': _habits,
      'habitLogs': _habitLogs,
      'sleepLogs': _sleepLogs,
      'moodLogs': _moodLogs,
      'eveningNotes': _eveningNotes,
      'dailyActivities': _dailyActivities.map(
            (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
      ),
    });
    final importCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup e Sincronizzazione'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Copia i tuoi dati per salvarli o trasferirli su un altro dispositivo:',
                  style: TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: exportStr));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Codice backup copiato negli appunti')),
                  );
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copia Codice Backup'),
              ),
              const Divider(height: 24, color: Color(0xFF1E293B)),
              const Text('Incolla qui un backup esistente:',
                  style: TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: importCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '{"habits": ...}',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi')),
          FilledButton(
            onPressed: () {
              try {
                final d = jsonDecode(importCtrl.text.trim())
                as core.Map<String, dynamic>;
                setState(() {
                  _habits = List<String>.from(d['habits'] as List);
                  _habitLogs = (d['habitLogs'] as core.Map<String, dynamic>)
                      .map((k, v) => MapEntry(k, (v as num).toInt()));
                  _sleepLogs = (d['sleepLogs'] as core.Map<String, dynamic>)
                      .map((k, v) => MapEntry(k, (v as num).toDouble()));
                  _moodLogs = (d['moodLogs'] as core.Map<String, dynamic>)
                      .map((k, v) => MapEntry(k, (v as num).toInt()));
                  _eveningNotes =
                      ((d['eveningNotes'] as core.Map<String, dynamic>?) ?? {})
                          .map((k, v) => MapEntry(k, v.toString()));

                  final rawAct =
                      (d['dailyActivities'] as core.Map<String, dynamic>?) ??
                          {};
                  _dailyActivities = rawAct.map((k, v) {
                    final list = (v as List)
                        .map((item) => DailyActivity.fromJson(
                        item as core.Map<String, dynamic>))
                        .toList();
                    return MapEntry(k, list);
                  });

                  _noteController.text = _eveningNotes[_dateKey] ?? '';
                });
                _saveData();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Dati ripristinati con successo')),
                );
              } catch (_) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Codice backup non valido')),
                );
              }
            },
            child: const Text('Ripristina'),
          ),
        ],
      ),
    );
  }

  core.Map<String, dynamic> _getMonthlyStats() {
    int checks = 0;
    int totalPossible = _habits.length * _daysInMonth;
    for (int d = 1; d <= _daysInMonth; d++) {
      final dk = '$_monthKey-${d.toString().padLeft(2, '0')}';
      for (int h = 0; h < _habits.length; h++) {
        if (_habitLogs['${dk}_$h'] == 1) checks++;
      }
    }
    double rate = totalPossible > 0 ? (checks / totalPossible) : 0;
    double eqDays = checks / (_habits.isEmpty ? 1 : _habits.length);
    double compound = (pow(1.01, eqDays) - 1) * 100;
    return {
      'checks': checks,
      'rate': (rate * 100).toStringAsFixed(1),
      'compound': compound.toStringAsFixed(1),
    };
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 900;
        final isTablet = width >= 620 && width < 900;
        final isCompactPhone = width < 420;

        final pages = [
          _buildDailyDashboard(isDesktop || isTablet, isCompactPhone),
          _buildMonthlyMatrixView(isCompactPhone),
          _buildAnalyticsView(isDesktop, isCompactPhone),
        ];

        final monthTitle = _capitalize(
          DateFormat(isCompactPhone ? 'MMM yyyy' : 'MMMM yyyy', 'it_IT')
              .format(_selectedDate),
        );

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 12,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(color: const Color(0xFF1E293B), height: 1),
            ),
            title: Row(
              children: [
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '1%',
                    style: TextStyle(
                      color: Color(0xFF052E16),
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    monthTitle,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: isCompactPhone ? 15 : 18,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Mese Precedente',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _selectDate(
                    DateTime(_selectedDate.year, _selectedDate.month - 1, 1)),
              ),
              if (isCompactPhone)
                IconButton(
                  tooltip: 'Vai a Oggi',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.today, size: 20),
                  onPressed: () => _selectDate(DateTime.now()),
                )
              else
                TextButton(
                  onPressed: () => _selectDate(DateTime.now()),
                  child: const Text('Oggi'),
                ),
              IconButton(
                tooltip: 'Mese Successivo',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _selectDate(
                    DateTime(_selectedDate.year, _selectedDate.month + 1, 1)),
              ),
              IconButton(
                tooltip: 'Notifiche Check-in',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  (_morningNotifEnabled || _eveningNotifEnabled)
                      ? Icons.notifications_active
                      : Icons.notifications_off_outlined,
                  size: 20,
                  color: (_morningNotifEnabled || _eveningNotifEnabled)
                      ? const Color(0xFF10B981)
                      : const Color(0xFF94A3B8),
                ),
                onPressed: _showNotificationsDialog,
              ),
              IconButton(
                tooltip: 'Backup e Sincronizzazione',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.cloud_sync_outlined, size: 20),
                onPressed: _showBackupDialog,
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Row(
            children: [
              if (isDesktop || isTablet)
                NavigationRail(
                  selectedIndex: _navIndex,
                  onDestinationSelected: (i) => setState(() => _navIndex = i),
                  extended: isDesktop,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.today_outlined),
                      selectedIcon: Icon(Icons.today),
                      label: Text('Giornata e Check-in'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.calendar_view_month_outlined),
                      selectedIcon: Icon(Icons.calendar_view_month),
                      label: Text('Tabella Mensile'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.insights_outlined),
                      selectedIcon: Icon(Icons.insights),
                      label: Text('Grafici e Trend'),
                    ),
                  ],
                ),
              if (isDesktop || isTablet)
                const VerticalDivider(width: 1, color: Color(0xFF1E293B)),
              Expanded(child: pages[_navIndex]),
            ],
          ),
          bottomNavigationBar: (isDesktop || isTablet)
              ? null
              : NavigationBar(
            selectedIndex: _navIndex,
            onDestinationSelected: (i) => setState(() => _navIndex = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.today_outlined),
                selectedIcon: Icon(Icons.today),
                label: 'Giornata',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_view_month_outlined),
                selectedIcon: Icon(Icons.calendar_view_month),
                label: 'Mese',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: 'Grafici',
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================================
  // 1. SCHERMATA GIORNALIERA
  // =========================================================================
  Widget _buildDailyDashboard(bool isWide, bool isCompactPhone) {
    final isToday = DateUtils.isSameDay(_selectedDate, DateTime.now());
    final stats = _getMonthlyStats();
    final dayLabel = isToday
        ? 'Oggi, ${DateFormat('d MMMM', 'it_IT').format(_selectedDate)}'
        : _capitalize(
        DateFormat('EEEE d MMMM', 'it_IT').format(_selectedDate));

    return Column(
      children: [
        Container(
          color: const Color(0xFF111827),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            height: 60,
            child: ListView.builder(
              controller: _dayScrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: _daysInMonth,
              itemBuilder: (context, idx) {
                final day = idx + 1;
                final date =
                DateTime(_selectedDate.year, _selectedDate.month, day);
                final isSelected = day == _selectedDate.day;
                final dk = DateFormat('yyyy-MM-dd').format(date);
                final hasCheckIn =
                    _sleepLogs.containsKey(dk) || _moodLogs.containsKey(dk);

                return GestureDetector(
                  onTap: () => _selectDate(date),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 46,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF10B981)
                          : const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: DateUtils.isSameDay(date, DateTime.now()) &&
                          !isSelected
                          ? Border.all(
                          color: const Color(0xFF10B981), width: 1.5)
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('E', 'it_IT')
                              .format(date)
                              .replaceAll('.', '')
                              .toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? const Color(0xFF052E16)
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? const Color(0xFF052E16)
                                : const Color(0xFFF8FAFC),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasCheckIn
                                ? (isSelected
                                ? const Color(0xFF052E16)
                                : const Color(0xFF10B981))
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const Divider(height: 1, color: Color(0xFF1E293B)),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isCompactPhone ? 12 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dayLabel,
                              style: TextStyle(
                                fontSize: isCompactPhone ? 18 : 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (!isToday)
                              const Text(
                                'Stai modificando un giorno precedente',
                                style: TextStyle(
                                    fontSize: 12, color: Color(0xFF94A3B8)),
                              ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color:
                            const Color(0xFF10B981).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            '+${stats['compound']}% questo mese',
                            style: const TextStyle(
                              color: Color(0xFF34D399),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                _buildMorningSleepCard(),
                                const SizedBox(height: 16),
                                _buildEveningCheckInCard(),
                                const SizedBox(height: 16),
                                _buildDailyExtraActivitiesCard(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 6,
                            child: _buildDailyHabitsCard(),
                          ),
                        ],
                      )
                    else
                      Column(
                        children: [
                          _buildMorningSleepCard(),
                          const SizedBox(height: 14),
                          _buildDailyHabitsCard(),
                          const SizedBox(height: 14),
                          _buildDailyExtraActivitiesCard(),
                          const SizedBox(height: 14),
                          _buildEveningCheckInCard(),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMorningSleepCard() {
    final sleepHours = _sleepLogs[_dateKey] ?? 7.0;
    final hasLoggedSleep = _sleepLogs.containsKey(_dateKey);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.wb_sunny_outlined,
                      color: Color(0xFF60A5FA), size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Check-in Mattutino',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(
                        _morningNotifEnabled
                            ? 'Promemoria alle ${_formatTime(_morningNotifTime)}'
                            : 'Quante ore hai dormito stanotte?',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: hasLoggedSleep
                        ? const Color(0xFF3B82F6)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${sleepHours.toStringAsFixed(1)} h',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: hasLoggedSleep
                          ? Colors.white
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Slider(
              value: sleepHours,
              min: 0,
              max: 12,
              divisions: 24,
              activeColor: const Color(0xFF3B82F6),
              inactiveColor: const Color(0xFF1E293B),
              onChanged: (val) {
                setState(() => _sleepLogs[_dateKey] = val);
                _saveData();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyHabitsCard() {
    int doneCount = 0;
    for (int i = 0; i < _habits.length; i++) {
      if (_habitLogs['${_dateKey}_$i'] == 1) doneCount++;
    }

    return Card(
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
                      const Text('Obiettivi Giornalieri',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('$doneCount di ${_habits.length} completati',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF94A3B8))),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: _showAddHabitDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuovo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _habits.isEmpty ? 0 : doneCount / _habits.length,
                minHeight: 6,
                backgroundColor: const Color(0xFF1E293B),
                color: const Color(0xFF10B981),
              ),
            ),
            const SizedBox(height: 12),
            if (_habits.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Nessun obiettivo presente. Tocca "+ Nuovo" per aggiungerne uno.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              )
            else
              ...List.generate(_habits.length, (idx) {
                final state = _habitLogs['${_dateKey}_$idx'] ?? 0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: state == 1
                        ? const Color(0xFF10B981).withValues(alpha: 0.12)
                        : (state == 2
                        ? const Color(0xFFEF4444).withValues(alpha: 0.12)
                        : const Color(0xFF0F172A)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: state == 1
                          ? const Color(0xFF10B981).withValues(alpha: 0.45)
                          : (state == 2
                          ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                          : const Color(0xFF1E293B)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _habits[idx],
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            decoration: state == 1
                                ? TextDecoration.lineThrough
                                : null,
                            color: state == 1
                                ? const Color(0xFF34D399)
                                : const Color(0xFFF1F5F9),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Completato',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            _setHabitState(idx, _dateKey, state == 1 ? 0 : 1),
                        icon: Icon(
                          state == 1
                              ? Icons.check_circle
                              : Icons.check_circle_outline,
                          size: 20,
                          color: state == 1
                              ? const Color(0xFF10B981)
                              : const Color(0xFF64748B),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Non completato',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            _setHabitState(idx, _dateKey, state == 2 ? 0 : 2),
                        icon: Icon(
                          state == 2 ? Icons.cancel : Icons.cancel_outlined,
                          size: 20,
                          color: state == 2
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF64748B),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Elimina obiettivo',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _deleteHabitWithConfirm(idx),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 19,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyExtraActivitiesCard() {
    final activities = _dailyActivities[_dateKey] ?? [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Attività Svolte Oggi',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('Aggiungi task o traguardi extra della giornata',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF94A3B8))),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _showAddDailyActivityDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Aggiungi'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (activities.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Nessuna attività extra registrata per questo giorno.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              )
            else
              ...List.generate(activities.length, (i) {
                final item = activities[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1E293B)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.bolt,
                          color: Color(0xFFFBBF24), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style:
                              const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Registrata alle ${item.time}',
                              style: const TextStyle(
                                  fontSize: 11, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Elimina attività',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline,
                            size: 20, color: Color(0xFFF87171)),
                        onPressed: () => _deleteDailyActivityWithConfirm(i),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildEveningCheckInCard() {
    final currentMood = _moodLogs[_dateKey] ?? 0;

    final moods = [
      {'val': 1, 'emoji': '😢', 'label': 'Giù'},
      {'val': 2, 'emoji': '😴', 'label': 'Stanco'},
      {'val': 3, 'emoji': '😐', 'label': 'Neutro'},
      {'val': 4, 'emoji': '🙂', 'label': 'Bene'},
      {'val': 5, 'emoji': '😄', 'label': 'Ottimo'},
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.nights_stay_outlined,
                      color: Color(0xFFA78BFA), size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Check-in Serale',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(
                        _eveningNotifEnabled
                            ? 'Promemoria alle ${_formatTime(_eveningNotifTime)}'
                            : 'Com\'è andata la giornata?',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: moods.map((m) {
                final val = m['val'] as int;
                final selected = currentMood == val;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _moodLogs[_dateKey] = val);
                      _saveData();
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 2),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF8B5CF6)
                            : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFFA78BFA)
                              : const Color(0xFF1E293B),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(m['emoji'] as String,
                              style: const TextStyle(fontSize: 19)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              m['label'] as String,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Scrivi una nota su cosa ha funzionato oggi...',
                hintStyle:
                const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF1E293B)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF1E293B)),
                ),
              ),
              onChanged: (text) {
                _eveningNotes[_dateKey] = text;
                _saveData();
              },
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 2. TABELLA MENSILE
  // =========================================================================
  Widget _buildMonthlyMatrixView(bool isCompactPhone) {
    final labelColWidth = isCompactPhone ? 120.0 : 170.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isCompactPhone ? 10 : 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: labelColWidth,
                    height: 38,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 6),
                    child: const Text('Obiettivo',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF94A3B8))),
                  ),
                  ...List.generate(_habits.length, (hIdx) {
                    return InkWell(
                      onLongPress: () => _deleteHabitWithConfirm(hIdx),
                      child: Container(
                        width: labelColWidth,
                        height: 36,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: const BoxDecoration(
                          border: Border(
                              top: BorderSide(color: Color(0xFF1E293B))),
                        ),
                        child: Text(
                          _habits[hIdx],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: isCompactPhone ? 12 : 13,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    );
                  }),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    children: [
                      Row(
                        children: List.generate(_daysInMonth, (dIdx) {
                          final day = dIdx + 1;
                          return InkWell(
                            onTap: () {
                              _selectDate(DateTime(
                                  _selectedDate.year, _selectedDate.month, day));
                              setState(() => _navIndex = 0);
                            },
                            child: Container(
                              width: 34,
                              height: 38,
                              alignment: Alignment.center,
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: day == _selectedDate.day
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: day == _selectedDate.day
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      ...List.generate(_habits.length, (hIdx) {
                        return Row(
                          children: List.generate(_daysInMonth, (dIdx) {
                            final day = dIdx + 1;
                            final dk =
                                '$_monthKey-${day.toString().padLeft(2, '0')}';
                            final state = _habitLogs['${dk}_$hIdx'] ?? 0;

                            return GestureDetector(
                              onTap: () => _cycleHabitState(hIdx, dk),
                              child: Container(
                                width: 34,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: Color(0xFF1E293B)),
                                    left: BorderSide(color: Color(0xFF0F172A)),
                                  ),
                                ),
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: state == 1
                                        ? const Color(0xFF10B981)
                                        .withValues(alpha: 0.2)
                                        : (state == 2
                                        ? const Color(0xFFEF4444)
                                        .withValues(alpha: 0.2)
                                        : const Color(0xFF0F172A)),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: state == 1
                                      ? const Icon(Icons.check,
                                      size: 16, color: Color(0xFF34D399))
                                      : (state == 2
                                      ? const Icon(Icons.close,
                                      size: 16,
                                      color: Color(0xFFF87171))
                                      : null),
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // 3. GRAFICI E ANALISI MENSILE
  // =========================================================================
  Widget _buildAnalyticsView(bool isWide, bool isCompactPhone) {
    final stats = _getMonthlyStats();
    List<FlSpot> sleepSpots = [];
    List<FlSpot> moodSpots = [];
    List<FlSpot> habitSpots = [];

    for (int d = 1; d <= _daysInMonth; d++) {
      final dk = '$_monthKey-${d.toString().padLeft(2, '0')}';
      if (_sleepLogs.containsKey(dk)) {
        sleepSpots.add(FlSpot(d.toDouble(), _sleepLogs[dk]!));
      }
      if (_moodLogs.containsKey(dk)) {
        moodSpots.add(FlSpot(d.toDouble(), _moodLogs[dk]!.toDouble()));
      }
      int done = 0;
      for (int h = 0; h < _habits.length; h++) {
        if (_habitLogs['${dk}_$h'] == 1) done++;
      }
      if (done > 0 && _habits.isNotEmpty) {
        habitSpots.add(FlSpot(d.toDouble(), (done / _habits.length) * 100));
      }
    }

    final charts = [
      _buildChartCard(
        title: 'Monitoraggio Sonno (Ore)',
        spots: sleepSpots,
        minY: 0,
        maxY: 12,
        color: const Color(0xFF3B82F6),
        leftLabel: (v) => v % 2 == 0 ? '${v.toInt()}h' : '',
      ),
      _buildChartCard(
        title: 'Andamento Umore',
        spots: moodSpots,
        minY: 1,
        maxY: 5,
        color: const Color(0xFF8B5CF6),
        leftReserved: 52,
        leftLabel: (v) {
          switch (v.toInt()) {
            case 5:
              return 'Ottimo';
            case 4:
              return 'Bene';
            case 3:
              return 'Neutro';
            case 2:
              return 'Stanco';
            case 1:
              return 'Giù';
            default:
              return '';
          }
        },
      ),
      _buildChartCard(
        title: 'Costanza Obiettivi (%)',
        spots: habitSpots,
        minY: 0,
        maxY: 100,
        color: const Color(0xFF10B981),
        leftLabel: (v) => v % 25 == 0 ? '${v.toInt()}%' : '',
      ),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.all(isCompactPhone ? 12 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _kpiCard('Crescita 1%', '+${stats['compound']}%',
                        const Color(0xFF34D399)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _kpiCard('Completati', '${stats['rate']}%',
                        const Color(0xFFF8FAFC)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _kpiCard('Spunte', '${stats['checks']}',
                        const Color(0xFF60A5FA)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isWide)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.6,
                  children: charts,
                )
              else
                ...charts.map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 14), child: c)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiCard(String title, String value, Color accent) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: accent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartCard({
    required String title,
    required List<FlSpot> spots,
    required double minY,
    required double maxY,
    required Color color,
    required String Function(double) leftLabel,
    double leftReserved = 36,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: spots.isEmpty
                  ? const Center(
                  child: Text('Nessun dato registrato per questo mese',
                      style: TextStyle(color: Color(0xFF64748B))))
                  : LineChart(
                LineChartData(
                  minX: 1,
                  maxX: _daysInMonth.toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                        color: Color(0xFF1E293B), strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 5,
                        getTitlesWidget: (v, _) => Text('${v.toInt()}',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF94A3B8))),
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: leftReserved,
                        getTitlesWidget: (v, _) => Text(leftLabel(v),
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF94A3B8))),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: color,
                      barWidth: 3,
                      belowBarData: BarAreaData(
                        show: true,
                        color: color.withValues(alpha: 0.15),
                      ),
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}