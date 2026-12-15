import '../models/salary_listing.dart';

/// How a posting compares on one measure. The view turns these into colors:
/// [low] = red, [mid] = yellow, [high] = green, [unknown] = grey.
enum IndicatorLevel { low, mid, high, unknown }

/// One indicator's result plus a sentence explaining it (used for tooltips
/// and screen readers, so the meaning isn't carried by color alone).
class Indicator {
  const Indicator(this.level, this.explanation);
  final IndicatorLevel level;
  final String explanation;
}

/// The three indicators shown on each search result.
class SalaryIndicators {
  const SalaryIndicators({
    required this.salary,
    required this.livingCost,
    required this.locationCost,
  });

  /// Pay range vs. the median salary in the data.
  final Indicator salary;

  /// Pay range adjusted for local prices vs. the median salary: does the
  /// salary go further or less far than a typical salary here?
  final Indicator livingCost;

  /// The location's cost of living vs. the national average (cheaper is
  /// better, so below average is green).
  final Indicator locationCost;

  /// National cost of living (BEA RPP) — the U.S. average is 100 by
  /// definition.
  static const double nationalCostOfLiving = 100;

  /// Locations within this many points of [nationalCostOfLiving] count as
  /// "in range" (yellow).
  static const double locationTolerance = 5;

  static SalaryIndicators evaluate(SalaryListing listing, double? medianSalary) {
    return SalaryIndicators(
      salary: _salary(listing, medianSalary),
      livingCost: _livingCost(listing, medianSalary),
      locationCost: _locationCost(listing),
    );
  }

  /// Red: whole range below the median. Yellow: the median falls inside the
  /// range. Green: whole range above the median.
  static IndicatorLevel _compareRange(double low, double high, double median) {
    if (high < median) return IndicatorLevel.low;
    if (low > median) return IndicatorLevel.high;
    return IndicatorLevel.mid;
  }

  static Indicator _salary(SalaryListing l, double? median) {
    if (median == null) {
      return const Indicator(IndicatorLevel.unknown, 'Median salary unavailable');
    }
    final m = _k(median);
    switch (_compareRange(l.minSalary.toDouble(), l.maxSalary.toDouble(), median)) {
      case IndicatorLevel.low:
        return Indicator(IndicatorLevel.low, 'Salary below the median ($m)');
      case IndicatorLevel.high:
        return Indicator(IndicatorLevel.high, 'Salary above the median ($m)');
      default:
        return Indicator(IndicatorLevel.mid, 'Salary range includes the median ($m)');
    }
  }

  /// The pay range in national-average dollars (pay × 100 ÷ local RPP),
  /// compared with the median salary.
  static Indicator _livingCost(SalaryListing l, double? median) {
    final rpp = l.costOfLiving;
    if (median == null || rpp == null || rpp <= 0) {
      return const Indicator(
        IndicatorLevel.unknown,
        'No cost of living data for this location',
      );
    }
    final low = l.minSalary * nationalCostOfLiving / rpp;
    final high = l.maxSalary * nationalCostOfLiving / rpp;
    final adjusted = '${_k(low)}–${_k(high)}';
    switch (_compareRange(low, high, median)) {
      case IndicatorLevel.low:
        return Indicator(
          IndicatorLevel.low,
          'After local cost of living, pay is worth $adjusted — below the '
          'median (${_k(median)})',
        );
      case IndicatorLevel.high:
        return Indicator(
          IndicatorLevel.high,
          'After local cost of living, pay is worth $adjusted — above the '
          'median (${_k(median)})',
        );
      default:
        return Indicator(
          IndicatorLevel.mid,
          'After local cost of living, pay is worth $adjusted — around the '
          'median (${_k(median)})',
        );
    }
  }

  /// Green: below the national average (by more than [locationTolerance]).
  /// Yellow: within the tolerance. Red: above it.
  static Indicator _locationCost(SalaryListing l) {
    final rpp = l.costOfLiving;
    if (rpp == null) {
      return const Indicator(
        IndicatorLevel.unknown,
        'No cost of living data for this location',
      );
    }
    final area = l.costOfLivingArea ?? 'This location';
    final value = rpp.toStringAsFixed(1);
    if (rpp > nationalCostOfLiving + locationTolerance) {
      return Indicator(
        IndicatorLevel.low,
        '$area: cost of living $value, above the national average (100)',
      );
    }
    if (rpp < nationalCostOfLiving - locationTolerance) {
      return Indicator(
        IndicatorLevel.high,
        '$area: cost of living $value, below the national average (100)',
      );
    }
    return Indicator(
      IndicatorLevel.mid,
      '$area: cost of living $value, near the national average (100)',
    );
  }

  static String _k(num value) => '\$${(value / 1000).round()}K';
}
