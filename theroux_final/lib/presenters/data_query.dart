import '../models/data_upload.dart';
import '../models/location_cost.dart';
import '../models/salary_listing.dart';

/// How search results are ordered.
enum SalarySort {
  highestPay('Highest pay'),
  lowestPay('Lowest pay'),
  companyName('Company A–Z'),
  companyRating('Company rating');

  const SalarySort(this.label);
  final String label;
}

/// What the user is searching for. Every field is optional; blank or null
/// fields are ignored, and the filled-in ones are combined (all must match).
class SalarySearchCriteria {
  const SalarySearchCriteria({
    this.company,
    this.location,
    this.jobTitle,
    this.minSalary,
    this.maxSalary,
    this.sort = SalarySort.highestPay,
  });

  /// Matches any part of the company name ("garmin" finds
  /// "Garmin International, Inc.").
  final String? company;

  /// A city ("Austin"), a state code ("TX"), both ("Austin, TX"), or
  /// "Remote".
  final String? location;

  /// Matches any part of the job title ("backend", "senior").
  final String? jobTitle;

  /// Salary range the user is interested in. A posting matches if its pay
  /// range overlaps this range at all, e.g. a $90K–$120K posting matches a
  /// search for $100K–$150K.
  final int? minSalary;
  final int? maxSalary;

  final SalarySort sort;

  bool get hasFilters =>
      _hasText(company) ||
      _hasText(location) ||
      _hasText(jobTitle) ||
      minSalary != null ||
      maxSalary != null;

  static bool _hasText(String? s) => s != null && s.trim().isNotEmpty;
}

/// Read-only lookups against the salary data.
class DataQuery {
  DataQuery._();
  static final DataQuery instance = DataQuery._();

  List<String>? _companies;
  Map<String, List<String>>? _titlesByCompany;
  List<String>? _allTitles;
  ({int min, int max})? _salaryBounds;

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------

  /// Finds postings matching [criteria]. With no filters, returns every
  /// posting in the chosen order.
  Future<List<SalaryListing>> searchSalaries(
    SalarySearchCriteria criteria,
  ) async {
    final where = <String>[];
    final args = <Object?>[];

    void addContains(String column, String? text) {
      final value = text?.trim() ?? '';
      if (value.isEmpty) return;
      where.add("$column LIKE ? ESCAPE '\\'");
      args.add('%${_escapeLike(value)}%');
    }

    addContains(DataUpload.colCompany, criteria.company);
    addContains(DataUpload.colJobTitle, criteria.jobTitle);
    _addLocation(criteria.location, where, args);

    if (criteria.minSalary != null) {
      where.add('${DataUpload.colMaxSalary} >= ?');
      args.add(criteria.minSalary);
    }
    if (criteria.maxSalary != null) {
      where.add('${DataUpload.colMinSalary} <= ?');
      args.add(criteria.maxSalary);
    }

    // Each posting joined to its location's cost of living. Wrapped in a
    // subquery so the filters and sort below can use plain column names.
    final postings = '''
      (SELECT s.*,
              l.${LocationCost.colRppAll}   AS ${SalaryListing.colCostOfLiving},
              l.${LocationCost.colAreaName} AS ${SalaryListing.colCostOfLivingArea}
       FROM ${DataUpload.tableSalaries} s
       LEFT JOIN ${LocationCost.table} l
         ON l.${LocationCost.colId} = s.${DataUpload.colLocationId})
    ''';

    final db = await DataUpload.instance.database;
    final rows = await db.rawQuery(
      'SELECT * FROM $postings'
      '${where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}'}'
      ' ORDER BY ${_orderBy(criteria.sort)}',
      args,
    );
    return rows.map(SalaryListing.fromMap).toList();
  }

  double? _medianSalary;

  /// Median salary across every posting, using each posting's midpoint
  /// ((min + max) / 2). Cached; the salary data doesn't change at runtime.
  Future<double?> medianSalary() async {
    if (_medianSalary != null) return _medianSalary;
    final db = await DataUpload.instance.database;
    final rows = await db.rawQuery(
      'SELECT (${DataUpload.colMinSalary} + ${DataUpload.colMaxSalary}) / 2.0 '
      'AS mid FROM ${DataUpload.tableSalaries}',
    );
    return _medianSalary =
        _median(rows.map((r) => (r['mid'] as num).toDouble()).toList());
  }

  /// Lowest and highest salaries in the data, rounded out to the nearest
  /// $10K, for the salary slider's ends.
  Future<({int min, int max})> salaryBounds() async {
    if (_salaryBounds != null) return _salaryBounds!;
    final db = await DataUpload.instance.database;
    final row = (await db.rawQuery('''
      SELECT MIN(${DataUpload.colMinSalary}) AS low,
             MAX(${DataUpload.colMaxSalary}) AS high
      FROM ${DataUpload.tableSalaries}
    ''')).first;
    const step = 10000;
    final low = (row['low'] as int?) ?? 0;
    final high = (row['high'] as int?) ?? step;
    return _salaryBounds = (
      min: (low ~/ step) * step,
      max: ((high + step - 1) ~/ step) * step,
    );
  }

  /// "Austin, TX" -> city contains "Austin" AND state is "TX".
  /// "TX" or "Austin" -> state is it OR city contains it.
  void _addLocation(String? text, List<String> where, List<Object?> args) {
    final value = text?.trim() ?? '';
    if (value.isEmpty) return;

    final comma = value.indexOf(',');
    if (comma != -1) {
      final city = value.substring(0, comma).trim();
      final state = value.substring(comma + 1).trim();
      if (city.isNotEmpty) {
        where.add("${DataUpload.colCity} LIKE ? ESCAPE '\\'");
        args.add('%${_escapeLike(city)}%');
      }
      if (state.isNotEmpty) {
        where.add('${DataUpload.colState} = ? COLLATE NOCASE');
        args.add(state);
      }
      return;
    }

    where.add(
      "(${DataUpload.colState} = ? COLLATE NOCASE "
      "OR ${DataUpload.colCity} LIKE ? ESCAPE '\\')",
    );
    args
      ..add(value)
      ..add('%${_escapeLike(value)}%');
  }

  static String _orderBy(SalarySort sort) {
    const company = '${DataUpload.colCompany} COLLATE NOCASE';
    switch (sort) {
      case SalarySort.highestPay:
        return '${DataUpload.colMaxSalary} DESC, '
            '${DataUpload.colMinSalary} DESC';
      case SalarySort.lowestPay:
        return '${DataUpload.colMinSalary} ASC, '
            '${DataUpload.colMaxSalary} ASC';
      case SalarySort.companyName:
        return '$company ASC, ${DataUpload.colJobTitle} COLLATE NOCASE ASC';
      case SalarySort.companyRating:
        return '${DataUpload.colCompanyScore} DESC, '
            '${DataUpload.colMaxSalary} DESC';
    }
  }

  /// Makes %, _ and \ in the user's text match literally in a LIKE pattern.
  static String _escapeLike(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  // ---------------------------------------------------------------------------
  // Cost of living (BEA Regional Price Parities, per location)
  // ---------------------------------------------------------------------------

  /// Cost of living for a posting's location, or null if it isn't linked.
  Future<LocationCost?> costOfLivingFor(SalaryListing listing) async {
    final id = listing.locationId;
    if (id == null) return null;
    final db = await DataUpload.instance.database;
    final rows = await db.query(
      LocationCost.table,
      where: '${LocationCost.colId} = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : LocationCost.fromMap(rows.first);
  }

  /// Every location with its cost of living, most expensive first.
  Future<List<LocationCost>> allLocationCosts() async {
    final db = await DataUpload.instance.database;
    final rows = await db.query(
      LocationCost.table,
      orderBy: '${LocationCost.colRppAll} DESC',
    );
    return rows.map(LocationCost.fromMap).toList();
  }

  /// Median cost of living (RPP, all items) across postings and locations.
  ///
  /// - [byPosting]: over every posting with a value, so places with more
  ///   postings count more.
  /// - [byLocation]: over distinct locations, each once, excluding the
  ///   national "Remote"/"United States" rows.
  Future<({double? byPosting, double? byLocation, int postingsWithValue})>
      medianCostOfLiving() async {
    final db = await DataUpload.instance.database;
    final l = LocationCost.table;
    final perPosting = (await db.rawQuery('''
      SELECT loc.${LocationCost.colRppAll} AS v
      FROM ${DataUpload.tableSalaries} s
      JOIN $l loc ON loc.${LocationCost.colId} = s.${DataUpload.colLocationId}
      WHERE loc.${LocationCost.colRppAll} IS NOT NULL
    ''')).map((r) => (r['v'] as num).toDouble()).toList();
    final perLocation = (await db.rawQuery('''
      SELECT ${LocationCost.colRppAll} AS v FROM $l
      WHERE ${LocationCost.colRppAll} IS NOT NULL
        AND ${LocationCost.colGeoLevel} != 'national'
    ''')).map((r) => (r['v'] as num).toDouble()).toList();
    return (
      byPosting: _median(perPosting),
      byLocation: _median(perLocation),
      postingsWithValue: perPosting.length,
    );
  }

  static double? _median(List<double> values) {
    if (values.isEmpty) return null;
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2;
  }

  // ---------------------------------------------------------------------------
  // Name lists (used for suggestions in the Plan form)
  // ---------------------------------------------------------------------------

  /// Every company in the salary data, A–Z.
  Future<List<String>> companies() async {
    await _loadNames();
    return _companies!;
  }

  /// Every job title in the salary data, A–Z.
  Future<List<String>> jobTitles() async {
    await _loadNames();
    return _allTitles!;
  }

  /// Job titles listed for [company] (exact name), A–Z. Empty if unknown.
  Future<List<String>> jobTitlesFor(String company) async {
    await _loadNames();
    return _titlesByCompany![company.trim()] ?? const [];
  }

  /// Loads company and job-title names once and keeps them in memory; the
  /// salary data doesn't change while the app runs.
  Future<void> _loadNames() async {
    if (_companies != null) return;

    final db = await DataUpload.instance.database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT ${DataUpload.colCompany}  AS company,
                      ${DataUpload.colJobTitle} AS job_title
      FROM ${DataUpload.tableSalaries}
      ORDER BY company COLLATE NOCASE, job_title COLLATE NOCASE
    ''');

    final byCompany = <String, List<String>>{};
    final titles = <String>{};
    for (final row in rows) {
      final company = row['company'] as String;
      final title = row['job_title'] as String;
      byCompany.putIfAbsent(company, () => []).add(title);
      titles.add(title);
    }

    _titlesByCompany = byCompany;
    _companies = byCompany.keys.toList();
    _allTitles = titles.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }
}
