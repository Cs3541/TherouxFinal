import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../models/plan_event.dart';
import 'plan_event_form.dart';

/// Calendar of the user's applications, interviews and prep sessions.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  static final DateTime _firstDay = DateTime.utc(2020, 1, 1);
  static final DateTime _lastDay = DateTime.utc(2035, 12, 31);

  final _repository = PlanEventRepository.instance;

  /// Events grouped by day (keys are midnight UTC, like table_calendar's).
  Map<DateTime, List<PlanEvent>> _eventsByDay = {};
  CalendarFormat _format = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  static DateTime _dayKey(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _loadEvents() async {
    try {
      final events = await _repository.getAll();
      final grouped = <DateTime, List<PlanEvent>>{};
      for (final event in events) {
        grouped.putIfAbsent(_dayKey(event.dateTime), () => []).add(event);
      }
      if (!mounted) return;
      setState(() {
        _eventsByDay = grouped;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Couldn\'t load your plan: $e';
      });
    }
  }

  List<PlanEvent> _eventsFor(DateTime day) =>
      _eventsByDay[_dayKey(day)] ?? const [];

  Future<void> _openForm({PlanEvent? event}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlanEventForm(
          event: event,
          initialDate: _selectedDay,
        ),
      ),
    );
    if (changed == true) await _loadEvents();
  }

  void _goToToday() {
    final now = DateTime.now();
    setState(() {
      _selectedDay = now;
      _focusedDay = now;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selectedEvents = _eventsFor(_selectedDay);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan'),
        actions: [
          IconButton(
            tooltip: 'Today',
            icon: const Icon(Icons.today),
            onPressed: _goToToday,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: Column(
        children: [
          TableCalendar<PlanEvent>(
            firstDay: _firstDay,
            lastDay: _lastDay,
            focusedDay: _focusedDay,
            calendarFormat: _format,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Month',
              CalendarFormat.twoWeeks: '2 weeks',
              CalendarFormat.week: 'Week',
            },
            startingDayOfWeek: StartingDayOfWeek.sunday,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            eventLoader: _eventsFor,
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
              });
            },
            onFormatChanged: (format) => setState(() => _format = format),
            // No setState here (per table_calendar's docs); just remember it.
            onPageChanged: (focusedDay) => _focusedDay = focusedDay,
            headerStyle: const HeaderStyle(
              titleCentered: true,
              formatButtonShowsNext: false,
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              selectedDecoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: TextStyle(color: colors.onPrimary),
              todayDecoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.primary, width: 2),
              ),
              todayTextStyle: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
            calendarBuilders: CalendarBuilders<PlanEvent>(
              markerBuilder: (context, day, events) =>
                  events.isEmpty ? null : _DayMarkers(events: events),
            ),
          ),
          const _PurposeLegend(),
          const Divider(height: 1),
          Expanded(child: _buildDayList(selectedEvents)),
        ],
      ),
    );
  }

  Widget _buildDayList(List<PlanEvent> events) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }

    final dateLabel =
        MaterialLocalizations.of(context).formatFullDate(_selectedDay);

    return ListView(
      // Leave room so the last card isn't hidden behind the Add button.
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            dateLabel,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (events.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('Nothing planned. Tap Add to plan this day.')),
          )
        else
          for (final event in events)
            _PlanEventCard(event: event, onTap: () => _openForm(event: event)),
      ],
    );
  }
}

/// Key to the purpose colors, shown under the calendar.
class _PurposeLegend extends StatelessWidget {
  const _PurposeLegend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final purpose in PlanPurpose.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: purpose.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(purpose.label, style: style),
              ],
            ),
        ],
      ),
    );
  }
}

/// One colored dot under a day for each purpose planned that day.
class _DayMarkers extends StatelessWidget {
  const _DayMarkers({required this.events});

  final List<PlanEvent> events;

  @override
  Widget build(BuildContext context) {
    final purposes = [
      for (final purpose in PlanPurpose.values)
        if (events.any((e) => e.purpose == purpose)) purpose,
    ];
    return Positioned(
      bottom: 4,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final purpose in purposes)
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: purpose.color,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanEventCard extends StatelessWidget {
  const _PlanEventCard({required this.event, required this.onTap});

  final PlanEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(event.dateTime));
    final purpose = event.purpose;
    final details = [
      time,
      if (event.location != null) event.location!,
    ].join(' · ');

    // Tinted card with a solid stripe down the left in the purpose color.
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: Color.alphaBlend(
        purpose.color.withValues(alpha: 0.08),
        Theme.of(context).colorScheme.surface,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: purpose.color.withValues(alpha: 0.4)),
      ),
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: purpose.color, width: 6)),
        ),
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: purpose.color,
            foregroundColor: purpose.onColor,
            child: Icon(purpose.icon),
          ),
          title: Text(event.jobTitle),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(event.company),
              Text(details),
              if (event.notes != null)
                Text(
                  event.notes!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
            ],
          ),
          isThreeLine: true,
          trailing: Text(
            purpose.label,
            style: TextStyle(color: purpose.color, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
