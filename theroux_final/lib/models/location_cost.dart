import 'package:sqflite/sqflite.dart';

/// Cost of living for one location (city + state) in the salary data.
///
/// Values are BEA Regional Price Parities (RPPs) for 2024, where the U.S.
/// average = 100 (so 110.0 means prices about 10% above average).
///
/// Each location uses the most specific RPP available:
/// - `metro`: the location's metropolitan statistical area (matched city ->
///   county -> metro area using the OMB July 2023 delineation).
/// - `state`: the state RPP, when the city is outside every metro area or the
///   posting only names a state.
/// - `national`: 100.0 for "Remote" / "United States" postings.
/// - `none`: no RPP exists (BEA doesn't cover Puerto Rico).
///
/// Linked to salaries by `salaries.location_id` -> `locations.id`.
class LocationCost {
  const LocationCost({
    this.id,
    required this.city,
    required this.state,
    required this.stateUsed,
    required this.county,
    required this.cbsaCode,
    required this.areaName,
    required this.geoLevel,
    required this.rppAll,
    required this.rppGoods,
    required this.rppHousing,
    required this.rppUtilities,
    required this.rppOther,
    required this.note,
  });

  final int? id;

  /// City and state exactly as they appear in the salaries table (either can
  /// be null). Together they are unique.
  final String? city;
  final String? state;

  /// The state used for the lookup (differs from [state] only when the
  /// source left the state blank and it was inferred).
  final String? stateUsed;
  final String? county;

  /// 5-digit metro area (CBSA) code when [geoLevel] is `metro`.
  final String? cbsaCode;

  /// Name of the area whose RPP is used ("Seattle-Tacoma-Bellevue, WA",
  /// "Vermont", "United States").
  final String? areaName;
  final String geoLevel;

  /// Overall cost of living (RPP, all items). Null when [geoLevel] is `none`.
  final double? rppAll;
  final double? rppGoods;
  final double? rppHousing;
  final double? rppUtilities;
  final double? rppOther;

  /// How the value was chosen, e.g. "City not given; state average used."
  final String? note;

  static const String table = 'locations';
  static const String colId = 'id';
  static const String colCity = 'city';
  static const String colState = 'state';
  static const String colStateUsed = 'state_used';
  static const String colCounty = 'county';
  static const String colCbsaCode = 'cbsa_code';
  static const String colAreaName = 'area_name';
  static const String colGeoLevel = 'geo_level';
  static const String colRppAll = 'rpp_all';
  static const String colRppGoods = 'rpp_goods';
  static const String colRppHousing = 'rpp_housing';
  static const String colRppUtilities = 'rpp_utilities';
  static const String colRppOther = 'rpp_other';
  static const String colNote = 'note';

  /// Column on the salaries table that points at [colId].
  static const String salariesForeignKey = 'location_id';

  static const String assetPath = 'assets/data/location_cost_of_living.csv';

  static const String sourceName =
      'U.S. Bureau of Economic Analysis (BEA), Regional Price Parities by '
      'State and Metro Area, 2024';
  static const String sourceUrl =
      'https://www.bea.gov/data/prices-inflation/regional-price-parities-state-and-metro-area';
  static const String crosswalkName =
      'OMB metropolitan area delineations (July 2023), via the NBER CBSA to '
      'FIPS County Crosswalk';
  static const String crosswalkUrl =
      'https://www.nber.org/research/data/census-core-based-statistical-area-cbsa-federal-information-processing-series-fips-county-crosswalk';

  /// Creates the locations table and its indexes.
  static Future<void> createTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $table (
        $colId           INTEGER PRIMARY KEY AUTOINCREMENT,
        $colCity         TEXT,
        $colState        TEXT,
        $colStateUsed    TEXT,
        $colCounty       TEXT,
        $colCbsaCode     TEXT,
        $colAreaName     TEXT,
        $colGeoLevel     TEXT NOT NULL
                         CHECK ($colGeoLevel IN ('metro', 'state', 'national', 'none')),
        $colRppAll       REAL,
        $colRppGoods     REAL,
        $colRppHousing   REAL,
        $colRppUtilities REAL,
        $colRppOther     REAL,
        $colNote         TEXT
      )
    ''');
    // One row per (city, state). IFNULL makes blank values compare equal,
    // since SQLite treats NULLs as distinct in a plain UNIQUE index.
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_${table}_city_state '
      "ON $table (IFNULL($colCity, ''), IFNULL($colState, ''))",
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${table}_cbsa ON $table ($colCbsaCode)',
    );
  }

  /// Adds salaries.location_id (a foreign key to locations.id) and its index
  /// to a database created before the locations table existed.
  static Future<void> addSalariesLink(DatabaseExecutor db, String salaries) async {
    await db.execute(
      'ALTER TABLE $salaries ADD COLUMN $salariesForeignKey INTEGER '
      'REFERENCES $table($colId)',
    );
    await createSalariesLinkIndex(db, salaries);
  }

  static Future<void> createSalariesLinkIndex(
    DatabaseExecutor db,
    String salaries,
  ) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_${salaries}_$salariesForeignKey '
      'ON $salaries ($salariesForeignKey)',
    );
  }

  /// Points every salary row at its location by matching city and state
  /// (`IS` treats two NULLs as equal). Only fills rows not yet linked.
  static Future<int> linkSalaries(DatabaseExecutor db, String salaries) {
    return db.rawUpdate('''
      UPDATE $salaries
      SET $salariesForeignKey = (
        SELECT l.$colId FROM $table l
        WHERE l.$colCity IS $salaries.city AND l.$colState IS $salaries.state
      )
      WHERE $salariesForeignKey IS NULL
    ''');
  }

  Map<String, Object?> toMap() => {
        if (id != null) colId: id,
        colCity: city,
        colState: state,
        colStateUsed: stateUsed,
        colCounty: county,
        colCbsaCode: cbsaCode,
        colAreaName: areaName,
        colGeoLevel: geoLevel,
        colRppAll: rppAll,
        colRppGoods: rppGoods,
        colRppHousing: rppHousing,
        colRppUtilities: rppUtilities,
        colRppOther: rppOther,
        colNote: note,
      };

  factory LocationCost.fromMap(Map<String, Object?> map) => LocationCost(
        id: map[colId] as int?,
        city: map[colCity] as String?,
        state: map[colState] as String?,
        stateUsed: map[colStateUsed] as String?,
        county: map[colCounty] as String?,
        cbsaCode: map[colCbsaCode] as String?,
        areaName: map[colAreaName] as String?,
        geoLevel: map[colGeoLevel] as String,
        rppAll: (map[colRppAll] as num?)?.toDouble(),
        rppGoods: (map[colRppGoods] as num?)?.toDouble(),
        rppHousing: (map[colRppHousing] as num?)?.toDouble(),
        rppUtilities: (map[colRppUtilities] as num?)?.toDouble(),
        rppOther: (map[colRppOther] as num?)?.toDouble(),
        note: map[colNote] as String?,
      );
}
