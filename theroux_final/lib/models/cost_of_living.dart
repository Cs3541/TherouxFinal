import 'package:sqflite/sqflite.dart';

/// Cost of living for one state, from MERIC's Cost of Living Data Series
/// (third quarter 2026). Every index is relative to the U.S. average = 100,
/// so 120.0 means about 20% more expensive than average.
///
/// Source: Missouri Economic Research and Information Center (MERIC),
/// Cost of Living Data Series, based on the C2ER Cost of Living Index.
/// https://meric.mo.gov/cost-living-data-series
class CostOfLiving {
  const CostOfLiving({
    required this.stateCode,
    required this.stateName,
    required this.compositeIndex,
    required this.grocery,
    required this.housing,
    required this.utilities,
    required this.transportation,
    required this.health,
    required this.misc,
  });

  /// Two-letter code matching the salaries table's state column ("TX").
  final String stateCode;
  final String stateName;

  /// Overall cost of living index.
  final double compositeIndex;
  final double grocery;
  final double housing;
  final double utilities;
  final double transportation;
  final double health;
  final double misc;

  static const String table = 'cost_of_living';
  static const String colStateCode = 'state_code';
  static const String colStateName = 'state_name';
  static const String colComposite = 'composite_index';
  static const String colGrocery = 'grocery';
  static const String colHousing = 'housing';
  static const String colUtilities = 'utilities';
  static const String colTransportation = 'transportation';
  static const String colHealth = 'health';
  static const String colMisc = 'misc';

  /// The bundled CSV and the period it covers.
  static const String assetPath =
      'assets/data/cost_of_living_meric_2026q3.csv';
  static const String period = 'Third quarter 2026';

  static const String sourceName =
      'Missouri Economic Research and Information Center (MERIC), '
      'Cost of Living Data Series';
  static const String sourceUrl = 'https://meric.mo.gov/cost-living-data-series';

  /// Creates the cost_of_living table. Called by DataUpload when the
  /// database is created or upgraded.
  static Future<void> createTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $table (
        $colStateCode      TEXT PRIMARY KEY,
        $colStateName      TEXT NOT NULL,
        $colComposite      REAL NOT NULL,
        $colGrocery        REAL NOT NULL,
        $colHousing        REAL NOT NULL,
        $colUtilities      REAL NOT NULL,
        $colTransportation REAL NOT NULL,
        $colHealth         REAL NOT NULL,
        $colMisc           REAL NOT NULL
      )
    ''');
  }

  Map<String, Object?> toMap() => {
        colStateCode: stateCode,
        colStateName: stateName,
        colComposite: compositeIndex,
        colGrocery: grocery,
        colHousing: housing,
        colUtilities: utilities,
        colTransportation: transportation,
        colHealth: health,
        colMisc: misc,
      };

  factory CostOfLiving.fromMap(Map<String, Object?> map) => CostOfLiving(
        stateCode: map[colStateCode] as String,
        stateName: map[colStateName] as String,
        compositeIndex: (map[colComposite] as num).toDouble(),
        grocery: (map[colGrocery] as num).toDouble(),
        housing: (map[colHousing] as num).toDouble(),
        utilities: (map[colUtilities] as num).toDouble(),
        transportation: (map[colTransportation] as num).toDouble(),
        health: (map[colHealth] as num).toDouble(),
        misc: (map[colMisc] as num).toDouble(),
      );
}
