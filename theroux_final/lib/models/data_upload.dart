import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'location_cost.dart';
import 'plan_event.dart';

/// Creates the local SQLite database that holds the
/// Software_Engineer_Salaries_cleaned.csv data and uploads the CSV into it.
///
/// CSV column            -> table column
/// Company               -> company        TEXT    (required)
/// Company Score         -> company_score  REAL    (1.0 - 5.0)
/// Job Title             -> job_title      TEXT    (required)
/// City                  -> city           TEXT    (blank in some rows -> NULL)
/// State                 -> state          TEXT    (blank in some rows -> NULL)
/// Date                  -> date_posted    TEXT    (relative age, e.g. "2d", "24h", "30d+")
/// Min Salary            -> min_salary     INTEGER
/// Max Salary            -> max_salary     INTEGER
/// Pay Type              -> pay_type       TEXT    (e.g. "Annual")
class DataUpload {
  DataUpload._();
  static final DataUpload instance = DataUpload._();

  static const String databaseName = 'salaries.db';
  /// 1: salaries table. 2: adds plan_events (Plan screen).
  /// 3: plan_events purposes become apply/prepare/interview/respond/followup.
  /// 4: adds locations (cost of living per location) and
  ///    salaries.location_id linking each posting to its location.
  static const int databaseVersion = 4;

  /// Location of the CSV inside the app bundle (registered in pubspec.yaml).
  static const String csvAssetPath =
      'assets/data/Software_Engineer_Salaries_cleaned.csv';

  static const String tableSalaries = 'salaries';

  static const String colId = 'id';
  static const String colCompany = 'company';
  static const String colCompanyScore = 'company_score';
  static const String colJobTitle = 'job_title';
  static const String colCity = 'city';
  static const String colState = 'state';
  static const String colDatePosted = 'date_posted';
  static const String colMinSalary = 'min_salary';
  static const String colMaxSalary = 'max_salary';
  static const String colPayType = 'pay_type';

  /// Foreign key to [LocationCost.table] (the posting's cost of living).
  static const String colLocationId = LocationCost.salariesForeignKey;

  /// Maps each CSV header to its table column.
  static const Map<String, String> _csvHeaderToColumn = {
    'Company': colCompany,
    'Company Score': colCompanyScore,
    'Job Title': colJobTitle,
    'City': colCity,
    'State': colState,
    'Date': colDatePosted,
    'Min Salary': colMinSalary,
    'Max Salary': colMaxSalary,
    'Pay Type': colPayType,
  };

  Database? _database;

  /// Returns the open database, creating it (and the table) on first use.
  Future<Database> get database async {
    return _database ??= await _initDatabase();
  }

  Future<Database> _initDatabase() async {
    final dbPath = join(await getDatabasesPath(), databaseName);
    return openDatabase(
      dbPath,
      version: databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await LocationCost.createTable(db);
    await createSalariesTable(db);
    await PlanEvent.createTable(db);
  }

  /// Brings an older database up to [databaseVersion] without losing data.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Creates plan_events with the current (version 3) purposes.
      await PlanEvent.createTable(db);
    } else if (oldVersion < 3) {
      await PlanEvent.migrateToVersion3(db);
    }
    if (oldVersion < 4) {
      await LocationCost.createTable(db);
      await LocationCost.addSalariesLink(db, tableSalaries);
    }
  }

  /// Creates the salaries table and its indexes if they don't already exist.
  static Future<void> createSalariesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSalaries (
        $colId           INTEGER PRIMARY KEY AUTOINCREMENT,
        $colCompany      TEXT    NOT NULL,
        $colCompanyScore REAL    CHECK ($colCompanyScore IS NULL OR
                                        ($colCompanyScore >= 0 AND $colCompanyScore <= 5)),
        $colJobTitle     TEXT    NOT NULL,
        $colCity         TEXT,
        $colState        TEXT,
        $colDatePosted   TEXT,
        $colMinSalary    INTEGER NOT NULL CHECK ($colMinSalary >= 0),
        $colMaxSalary    INTEGER NOT NULL CHECK ($colMaxSalary >= $colMinSalary),
        $colPayType      TEXT    NOT NULL DEFAULT 'Annual',
        $colLocationId   INTEGER REFERENCES ${LocationCost.table}(${LocationCost.colId})
      )
    ''');
    await LocationCost.createSalariesLinkIndex(db, tableSalaries);

    // Indexes for the columns most likely to be searched or filtered on.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${tableSalaries}_company '
      'ON $tableSalaries ($colCompany)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${tableSalaries}_job_title '
      'ON $tableSalaries ($colJobTitle)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${tableSalaries}_state_city '
      'ON $tableSalaries ($colState, $colCity)',
    );
  }

  // ---------------------------------------------------------------------------
  // CSV upload
  // ---------------------------------------------------------------------------

  /// Loads the bundled CSV into the salaries table.
  ///
  /// By default this only runs when the table is empty, so it is safe to call
  /// on every app start. Pass [replaceExisting] = true to wipe the table and
  /// load the CSV again.
  ///
  /// Returns the number of rows inserted (0 if the table was already filled).
  Future<int> uploadCsv({bool replaceExisting = false}) async {
    final db = await database;

    if (!replaceExisting && await rowCount() > 0) {
      return 0;
    }

    final csvText = await rootBundle.loadString(csvAssetPath);
    final rows = parseCsvRows(csvText);
    return insertRows(db, rows, replaceExisting: replaceExisting);
  }

  /// Loads the bundled per-location cost of living CSV into the locations
  /// table (only when it's empty, unless [replaceExisting] is true), then
  /// links every unlinked salary row to its location via location_id.
  ///
  /// Call after [uploadCsv]. Returns the number of location rows inserted.
  Future<int> uploadLocations({bool replaceExisting = false}) async {
    final db = await database;

    var inserted = 0;
    final existing = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM ${LocationCost.table}'),
        ) ??
        0;

    if (existing == 0 || replaceExisting) {
      final records = parseCsv(
        await rootBundle.loadString(LocationCost.assetPath),
      );
      if (records.isEmpty) {
        throw const FormatException('The locations CSV is empty.');
      }
      final header = records.first.map((h) => h.trim()).toList();
      int column(String name) {
        final i = header.indexOf(name);
        if (i == -1) {
          throw FormatException('Locations CSV is missing the "$name" column.');
        }
        return i;
      }

      final iCity = column('city'), iState = column('state');
      final iStateUsed = column('state_used'), iCounty = column('county');
      final iCbsa = column('cbsa_code'), iArea = column('area_name');
      final iLevel = column('geo_level'), iAll = column('rpp_all');
      final iGoods = column('rpp_goods'), iHousing = column('rpp_housing');
      final iUtilities = column('rpp_utilities'), iOther = column('rpp_other');
      final iNote = column('note');

      final rows = <LocationCost>[];
      for (var i = 1; i < records.length; i++) {
        final r = records[i];
        if (r.every((field) => field.trim().isEmpty)) continue;
        String? text(int index) {
          final value = r[index].trim();
          return value.isEmpty ? null : value;
        }

        double? number(int index) =>
            text(index) == null ? null : double.parse(text(index)!);

        rows.add(LocationCost(
          city: text(iCity),
          state: text(iState),
          stateUsed: text(iStateUsed),
          county: text(iCounty),
          cbsaCode: text(iCbsa),
          areaName: text(iArea),
          geoLevel: text(iLevel) ?? 'none',
          rppAll: number(iAll),
          rppGoods: number(iGoods),
          rppHousing: number(iHousing),
          rppUtilities: number(iUtilities),
          rppOther: number(iOther),
          note: text(iNote),
        ));
      }

      await db.transaction((txn) async {
        if (replaceExisting) {
          await txn.rawUpdate(
            'UPDATE $tableSalaries SET $colLocationId = NULL',
          );
          await txn.delete(LocationCost.table);
        }
        final batch = txn.batch();
        for (final row in rows) {
          batch.insert(LocationCost.table, row.toMap());
        }
        await batch.commit(noResult: true);
      });
      inserted = rows.length;
    }

    await LocationCost.linkSalaries(db, tableSalaries);
    return inserted;
  }

  /// Converts the CSV text into maps ready to insert, keyed by table column.
  ///
  /// Throws a [FormatException] if a header is missing or a row is malformed.
  static List<Map<String, Object?>> parseCsvRows(String csvText) {
    final records = parseCsv(csvText);
    if (records.isEmpty) {
      throw const FormatException('The CSV file is empty.');
    }

    // Work out which position each expected header is in.
    final header = records.first.map((h) => h.trim()).toList();
    final indexOf = <String, int>{};
    for (final csvHeader in _csvHeaderToColumn.keys) {
      final index = header.indexOf(csvHeader);
      if (index == -1) {
        throw FormatException('CSV is missing the "$csvHeader" column.');
      }
      indexOf[_csvHeaderToColumn[csvHeader]!] = index;
    }

    final result = <Map<String, Object?>>[];
    for (var i = 1; i < records.length; i++) {
      final record = records[i];

      // Skip blank lines (e.g. a trailing newline at the end of the file).
      if (record.every((field) => field.trim().isEmpty)) continue;

      if (record.length != header.length) {
        throw FormatException(
          'CSV line ${i + 1} has ${record.length} fields, '
          'expected ${header.length}.',
        );
      }

      String? text(String column) {
        final value = record[indexOf[column]!].trim();
        return value.isEmpty ? null : value;
      }

      int requiredInt(String column) {
        final value = int.tryParse(text(column) ?? '');
        if (value == null) {
          throw FormatException(
            'CSV line ${i + 1}: "$column" is not a whole number.',
          );
        }
        return value;
      }

      final score = text(colCompanyScore);

      result.add({
        colCompany: text(colCompany) ?? '',
        colCompanyScore: score == null ? null : double.tryParse(score),
        colJobTitle: text(colJobTitle) ?? '',
        colCity: text(colCity),
        colState: text(colState),
        colDatePosted: text(colDatePosted),
        colMinSalary: requiredInt(colMinSalary),
        colMaxSalary: requiredInt(colMaxSalary),
        colPayType: text(colPayType) ?? 'Annual',
      });
    }
    return result;
  }

  /// Inserts [rows] in a single transaction using a batch, which is much
  /// faster than inserting them one at a time. If any row fails, nothing is
  /// saved.
  static Future<int> insertRows(
    Database db,
    List<Map<String, Object?>> rows, {
    bool replaceExisting = false,
  }) async {
    await db.transaction((txn) async {
      if (replaceExisting) {
        await txn.delete(tableSalaries);
      }
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(tableSalaries, row);
      }
      await batch.commit(noResult: true);
    });
    return rows.length;
  }

  /// Number of rows currently in the salaries table.
  Future<int> rowCount() async {
    final db = await database;
    final result =
        await db.rawQuery('SELECT COUNT(*) AS count FROM $tableSalaries');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Splits CSV text into records of fields.
  ///
  /// Handles quoted fields that contain commas or line breaks, doubled quotes
  /// inside quoted fields (`""` -> `"`), Windows or Unix line endings, and a
  /// UTF-8 byte-order mark at the start of the file.
  static List<List<String>> parseCsv(String text) {
    // Strip the byte-order mark, if present, so the first header matches.
    if (text.startsWith('﻿')) {
      text = text.substring(1);
    }

    final records = <List<String>>[];
    var record = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var i = 0;

    while (i < text.length) {
      final char = text[i];

      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"'); // Escaped quote.
            i += 2;
            continue;
          }
          inQuotes = false; // Closing quote.
        } else {
          field.write(char);
        }
        i++;
        continue;
      }

      switch (char) {
        case '"':
          inQuotes = true;
        case ',':
          record.add(field.toString());
          field.clear();
        case '\r':
          // Treat "\r\n" as one line break; a lone "\r" also ends the line.
          if (i + 1 < text.length && text[i + 1] == '\n') i++;
          record.add(field.toString());
          field.clear();
          records.add(record);
          record = <String>[];
        case '\n':
          record.add(field.toString());
          field.clear();
          records.add(record);
          record = <String>[];
        default:
          field.write(char);
      }
      i++;
    }

    // Last record when the file doesn't end with a line break.
    if (field.isNotEmpty || record.isNotEmpty) {
      record.add(field.toString());
      records.add(record);
    }
    return records;
  }

  /// Closes the database connection.
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
