import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'data_upload.dart';

/// Why the user scheduled a plan item. The order here is the order shown
/// in the form and the calendar legend.
enum PlanPurpose {
  apply('apply', 'Apply', Icons.send_outlined, Color(0xFF1565C0)),
  prepare('prepare', 'Prepare', Icons.menu_book_outlined, Color(0xFFEF6C00)),
  interview('interview', 'Interview', Icons.groups_outlined, Color(0xFF2E7D32)),
  respond('respond', 'Respond', Icons.reply_outlined, Color(0xFF6A1B9A)),
  followup('followup', 'Followup', Icons.update, Color(0xFF00838F));

  const PlanPurpose(this.dbValue, this.label, this.icon, this.color);

  /// What's stored in the database. Kept separate from the Dart name so
  /// renaming an enum value never breaks saved data.
  final String dbValue;
  final String label;
  final IconData icon;

  /// Used for the calendar dots, the day's entries and the form choices.
  final Color color;

  /// Black or white, whichever reads better on [color].
  Color get onColor =>
      ThemeData.estimateBrightnessForColor(color) == Brightness.dark
          ? Colors.white
          : Colors.black;

  static PlanPurpose fromDbValue(String value) => PlanPurpose.values.firstWhere(
        (p) => p.dbValue == value,
        orElse: () => PlanPurpose.apply,
      );

  /// SQL list of the allowed stored values, for the table's CHECK rule.
  static String get sqlValueList =>
      PlanPurpose.values.map((p) => "'${p.dbValue}'").join(', ');
}

/// One item on the user's job-search calendar.
class PlanEvent {
  const PlanEvent({
    this.id,
    required this.company,
    required this.jobTitle,
    required this.dateTime,
    required this.purpose,
    this.location,
    this.notes,
  });

  final int? id;
  final String company;
  final String jobTitle;

  /// Local date and time of the event.
  final DateTime dateTime;
  final PlanPurpose purpose;
  final String? location;
  final String? notes;

  static const String table = 'plan_events';
  static const String colId = 'id';
  static const String colCompany = 'company';
  static const String colJobTitle = 'job_title';
  static const String colDateTime = 'date_time';
  static const String colPurpose = 'purpose';
  static const String colLocation = 'location';
  static const String colNotes = 'notes';

  static const String _dateIndex = 'idx_${table}_date_time';

  /// Creates the plan_events table. Called by [DataUpload] when the database
  /// is created or upgraded.
  static Future<void> createTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $table (
        $colId       INTEGER PRIMARY KEY AUTOINCREMENT,
        $colCompany  TEXT NOT NULL,
        $colJobTitle TEXT NOT NULL,
        $colDateTime TEXT NOT NULL,
        $colPurpose  TEXT NOT NULL
                     CHECK ($colPurpose IN (${PlanPurpose.sqlValueList})),
        $colLocation TEXT,
        $colNotes    TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS $_dateIndex ON $table ($colDateTime)',
    );
  }

  /// Database version 3: the purposes changed from apply/interview/prep to
  /// apply/prepare/interview/respond/followup. SQLite can't change a CHECK
  /// rule in place, so the table is rebuilt and saved items are copied
  /// across ("prep" becomes "prepare").
  static Future<void> migrateToVersion3(DatabaseExecutor db) async {
    const oldTable = '${table}_old';
    await db.execute('DROP INDEX IF EXISTS $_dateIndex');
    await db.execute('ALTER TABLE $table RENAME TO $oldTable');
    await createTable(db);
    await db.execute('''
      INSERT INTO $table ($colId, $colCompany, $colJobTitle, $colDateTime,
                          $colPurpose, $colLocation, $colNotes)
      SELECT $colId, $colCompany, $colJobTitle, $colDateTime,
             CASE $colPurpose WHEN 'prep' THEN 'prepare' ELSE $colPurpose END,
             $colLocation, $colNotes
      FROM $oldTable
    ''');
    await db.execute('DROP TABLE $oldTable');
  }

  /// Stored as local ISO-8601 text ("2026-12-14T09:30:00.000"), which sorts
  /// in date order.
  Map<String, Object?> toMap() => {
        if (id != null) colId: id,
        colCompany: company,
        colJobTitle: jobTitle,
        colDateTime: dateTime.toIso8601String(),
        colPurpose: purpose.dbValue,
        colLocation: location,
        colNotes: notes,
      };

  factory PlanEvent.fromMap(Map<String, Object?> map) => PlanEvent(
        id: map[colId] as int?,
        company: map[colCompany] as String,
        jobTitle: map[colJobTitle] as String,
        dateTime: DateTime.parse(map[colDateTime] as String),
        purpose: PlanPurpose.fromDbValue(map[colPurpose] as String),
        location: map[colLocation] as String?,
        notes: map[colNotes] as String?,
      );
}

/// Reads and writes [PlanEvent]s in the app database.
class PlanEventRepository {
  PlanEventRepository._();
  static final PlanEventRepository instance = PlanEventRepository._();

  Future<Database> get _db => DataUpload.instance.database;

  /// Every plan item, earliest first.
  Future<List<PlanEvent>> getAll() async {
    final rows = await (await _db).query(
      PlanEvent.table,
      orderBy: '${PlanEvent.colDateTime} ASC',
    );
    return rows.map(PlanEvent.fromMap).toList();
  }

  /// Adds [event] and returns its new id.
  Future<int> insert(PlanEvent event) async {
    return (await _db).insert(PlanEvent.table, event.toMap());
  }

  Future<void> update(PlanEvent event) async {
    assert(event.id != null, 'Only saved events can be updated.');
    await (await _db).update(
      PlanEvent.table,
      event.toMap(),
      where: '${PlanEvent.colId} = ?',
      whereArgs: [event.id],
    );
  }

  Future<void> delete(int id) async {
    await (await _db).delete(
      PlanEvent.table,
      where: '${PlanEvent.colId} = ?',
      whereArgs: [id],
    );
  }
}
