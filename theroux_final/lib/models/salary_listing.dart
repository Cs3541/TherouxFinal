import 'data_upload.dart';

/// One row of the salaries table: a single job posting.
class SalaryListing {
  const SalaryListing({
    required this.id,
    required this.company,
    required this.companyScore,
    required this.jobTitle,
    required this.city,
    required this.state,
    required this.datePosted,
    required this.minSalary,
    required this.maxSalary,
    required this.payType,
    this.locationId,
    this.costOfLiving,
    this.costOfLivingArea,
  });

  final int id;
  final String company;
  final double? companyScore;
  final String jobTitle;
  final String? city;
  final String? state;

  /// How long ago it was posted, as given in the data ("2d", "24h", "30d+").
  final String? datePosted;
  final int minSalary;
  final int maxSalary;
  final String payType;

  /// Row in the locations table holding this posting's cost of living.
  final int? locationId;

  /// Cost of living at this location (BEA RPP, U.S. average = 100), when the
  /// row was loaded with its location (see DataQuery.searchSalaries).
  final double? costOfLiving;

  /// The area that [costOfLiving] describes ("Seattle-Tacoma-Bellevue, WA").
  final String? costOfLivingArea;

  /// Middle of the pay range.
  double get midSalary => (minSalary + maxSalary) / 2;

  /// Column aliases used when a query joins in the location's cost of living.
  static const String colCostOfLiving = 'col_rpp';
  static const String colCostOfLivingArea = 'col_area';

  /// "Austin, TX", "Remote", "TX", or "Location not listed".
  String get location {
    final parts = [
      if (city != null) city!,
      if (state != null) state!,
    ];
    return parts.isEmpty ? 'Location not listed' : parts.join(', ');
  }

  factory SalaryListing.fromMap(Map<String, Object?> map) => SalaryListing(
        id: map[DataUpload.colId] as int,
        company: map[DataUpload.colCompany] as String,
        companyScore: (map[DataUpload.colCompanyScore] as num?)?.toDouble(),
        jobTitle: map[DataUpload.colJobTitle] as String,
        city: map[DataUpload.colCity] as String?,
        state: map[DataUpload.colState] as String?,
        datePosted: map[DataUpload.colDatePosted] as String?,
        minSalary: map[DataUpload.colMinSalary] as int,
        maxSalary: map[DataUpload.colMaxSalary] as int,
        payType: map[DataUpload.colPayType] as String,
        locationId: map[DataUpload.colLocationId] as int?,
        costOfLiving: (map[colCostOfLiving] as num?)?.toDouble(),
        costOfLivingArea: map[colCostOfLivingArea] as String?,
      );
}
