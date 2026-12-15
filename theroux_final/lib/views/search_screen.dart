import 'dart:async';

import 'package:flutter/material.dart';

import '../models/salary_listing.dart';
import '../presenters/data_query.dart';
import '../presenters/salary_indicators.dart';

/// Search the salary data by company, location, job title and salary range,
/// in any combination. Results update as the user types.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = DataQuery.instance;

  final _jobTitleController = TextEditingController();
  final _companyController = TextEditingController();
  final _locationController = TextEditingController();

  /// Full salary range in the data; the slider at its ends means "any".
  RangeValues? _salaryBounds;
  RangeValues? _salaryRange;
  SalarySort _sort = SalarySort.highestPay;

  List<SalaryListing> _results = const [];

  /// Median salary across all postings, for the salary indicators.
  double? _medianSalary;
  bool _loading = true;
  String? _error;

  Timer? _debounce;

  /// Ignores results from an older search that finishes after a newer one.
  int _searchId = 0;

  static const int _salaryStep = 10000;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _jobTitleController.dispose();
    _companyController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final median = await _query.medianSalary();
      if (mounted) setState(() => _medianSalary = median);
    } catch (_) {
      // Indicators that need the median show as grey without it.
    }
    try {
      final bounds = await _query.salaryBounds();
      if (!mounted) return;
      final range =
          RangeValues(bounds.min.toDouble(), bounds.max.toDouble());
      setState(() {
        _salaryBounds = range;
        _salaryRange = range;
      });
    } catch (_) {
      // Without bounds the slider is hidden; the other filters still work.
    }
    await _search();
  }

  bool get _salaryFiltered =>
      _salaryBounds != null &&
      _salaryRange != null &&
      (_salaryRange!.start > _salaryBounds!.start ||
          _salaryRange!.end < _salaryBounds!.end);

  SalarySearchCriteria get _criteria {
    final bounds = _salaryBounds;
    final range = _salaryRange;
    return SalarySearchCriteria(
      jobTitle: _jobTitleController.text,
      company: _companyController.text,
      location: _locationController.text,
      // An end of the slider left at its limit means "no limit".
      minSalary: (bounds != null && range != null && range.start > bounds.start)
          ? range.start.round()
          : null,
      maxSalary: (bounds != null && range != null && range.end < bounds.end)
          ? range.end.round()
          : null,
      sort: _sort,
    );
  }

  /// Waits for a short pause in typing before searching.
  void _searchSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final id = ++_searchId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _query.searchSalaries(_criteria);
      if (!mounted || id != _searchId) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _searchId) return;
      setState(() {
        _loading = false;
        _error = 'Search failed: $e';
      });
    }
  }

  void _clearAll() {
    _jobTitleController.clear();
    _companyController.clear();
    _locationController.clear();
    setState(() => _salaryRange = _salaryBounds);
    _search();
  }

  bool get _hasFilters => _criteria.hasFilters;

  static String _money(num value) {
    if (value >= 1000) return '\$${(value / 1000).round()}K';
    return '\$${value.round()}';
  }

  String get _salaryLabel {
    if (!_salaryFiltered) return 'Any salary';
    final range = _salaryRange!;
    final atMin = range.start <= _salaryBounds!.start;
    final atMax = range.end >= _salaryBounds!.end;
    if (atMin) return 'Up to ${_money(range.end)}';
    if (atMax) return '${_money(range.start)} and up';
    return '${_money(range.start)} – ${_money(range.end)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        actions: [
          IconButton(
            tooltip: 'What the icons mean',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => _IndicatorLegend(medianSalary: _medianSalary),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: _buildFilters(context)),
          SliverToBoxAdapter(child: _buildResultsHeader(context)),
          ..._buildResults(context),
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final bounds = _salaryBounds;
    final range = _salaryRange;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SearchField(
            controller: _jobTitleController,
            label: 'Job title',
            hint: 'e.g. backend, senior, data',
            icon: Icons.work_outline,
            onChanged: _searchSoon,
          ),
          const SizedBox(height: 12),
          _SearchField(
            controller: _companyController,
            label: 'Company',
            hint: 'e.g. Microsoft',
            icon: Icons.business_outlined,
            onChanged: _searchSoon,
          ),
          const SizedBox(height: 12),
          _SearchField(
            controller: _locationController,
            label: 'Location',
            hint: 'City, state code, "Austin, TX" or "Remote"',
            icon: Icons.place_outlined,
            onChanged: _searchSoon,
          ),
          if (bounds != null && range != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.attach_money),
                const SizedBox(width: 8),
                Text('Salary', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text(_salaryLabel),
              ],
            ),
            RangeSlider(
              values: range,
              min: bounds.start,
              max: bounds.end,
              divisions: ((bounds.end - bounds.start) / _salaryStep).round(),
              labels: RangeLabels(_money(range.start), _money(range.end)),
              onChanged: (values) => setState(() => _salaryRange = values),
              onChangeEnd: (_) => _search(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultsHeader(BuildContext context) {
    final count = _results.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _loading
                  ? 'Searching…'
                  : '$count ${count == 1 ? 'posting' : 'postings'}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (_hasFilters)
            TextButton(onPressed: _clearAll, child: const Text('Clear')),
          DropdownButton<SalarySort>(
            value: _sort,
            underline: const SizedBox.shrink(),
            items: [
              for (final sort in SalarySort.values)
                DropdownMenuItem(value: sort, child: Text(sort.label)),
            ],
            onChanged: (sort) {
              if (sort == null) return;
              setState(() => _sort = sort);
              _search();
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildResults(BuildContext context) {
    if (_error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text(_error!, textAlign: TextAlign.center)),
        ),
      ];
    }
    if (!_loading && _results.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.search_off, size: 48),
                const SizedBox(height: 12),
                const Text('No postings match these filters.'),
                if (_hasFilters)
                  TextButton(
                    onPressed: _clearAll,
                    child: const Text('Clear filters'),
                  ),
              ],
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        sliver: SliverList.builder(
          itemCount: _results.length,
          itemBuilder: (context, index) =>
              _ListingCard(
                listing: _results[index],
                money: _money,
                medianSalary: _medianSalary,
              ),
        ),
      ),
    ];
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear $label',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
        ),
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.money,
    required this.medianSalary,
  });

  final SalaryListing listing;
  final String Function(num) money;
  final double? medianSalary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final salary = listing.minSalary == listing.maxSalary
        ? money(listing.minSalary)
        : '${money(listing.minSalary)} – ${money(listing.maxSalary)}';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    listing.jobTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  salary,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(child: Text(listing.company)),
                if (listing.companyScore != null) ...[
                  const Icon(Icons.star, size: 16, color: Color(0xFFFFB300)),
                  const SizedBox(width: 2),
                  Text(listing.companyScore!.toStringAsFixed(1)),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    listing.location,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
                if (listing.datePosted != null)
                  Text(
                    'Posted ${listing.datePosted} ago',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _IndicatorRow(
              indicators: SalaryIndicators.evaluate(listing, medianSalary),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Color-coded indicators
// -----------------------------------------------------------------------------

const IconData _salaryIcon = Icons.attach_money;
const IconData _livingCostIcon = Icons.home_outlined;
const IconData _locationIcon = Icons.map_outlined;

Color _levelColor(IndicatorLevel level) {
  switch (level) {
    case IndicatorLevel.low:
      return const Color(0xFFC62828); // red
    case IndicatorLevel.mid:
      return const Color(0xFFF9A825); // yellow
    case IndicatorLevel.high:
      return const Color(0xFF2E7D32); // green
    case IndicatorLevel.unknown:
      return const Color(0xFF9E9E9E); // grey
  }
}

/// Dollar (salary), house (salary vs. cost of living) and map (location's
/// cost of living) icons for one posting.
class _IndicatorRow extends StatelessWidget {
  const _IndicatorRow({required this.indicators});

  final SalaryIndicators indicators;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _IndicatorBadge(
          icon: _salaryIcon,
          label: 'Salary',
          indicator: indicators.salary,
        ),
        const SizedBox(width: 8),
        _IndicatorBadge(
          icon: _livingCostIcon,
          label: 'Cost of living',
          indicator: indicators.livingCost,
        ),
        const SizedBox(width: 8),
        _IndicatorBadge(
          icon: _locationIcon,
          label: 'Location',
          indicator: indicators.locationCost,
        ),
      ],
    );
  }
}

class _IndicatorBadge extends StatelessWidget {
  const _IndicatorBadge({
    required this.icon,
    required this.label,
    required this.indicator,
  });

  final IconData icon;
  final String label;
  final Indicator indicator;

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(indicator.level);
    return Tooltip(
      message: indicator.explanation,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      child: Semantics(
        label: '$label: ${indicator.explanation}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.5),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}

/// Explains what each icon and color means.
class _IndicatorLegend extends StatelessWidget {
  const _IndicatorLegend({required this.medianSalary});

  final double? medianSalary;

  @override
  Widget build(BuildContext context) {
    final median = medianSalary == null
        ? 'the median salary'
        : 'the median salary (\$${(medianSalary! / 1000).round()}K)';
    final tolerance = SalaryIndicators.locationTolerance.round();

    Widget entry(IconData icon, String title, List<(IndicatorLevel, String)> rows) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 6),
            for (final (level, text) in rows)
              Padding(
                padding: const EdgeInsets.only(left: 32, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Icon(
                        Icons.circle,
                        size: 12,
                        color: _levelColor(level),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(text)),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return AlertDialog(
      title: const Text('What the icons mean'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            entry(_salaryIcon, 'Salary', [
              (IndicatorLevel.low, 'Whole pay range is below $median'),
              (IndicatorLevel.mid, 'Pay range includes $median'),
              (IndicatorLevel.high, 'Whole pay range is above $median'),
            ]),
            entry(_livingCostIcon, 'Salary vs. cost of living', [
              (IndicatorLevel.low,
                  'After adjusting for local prices, pay is below $median'),
              (IndicatorLevel.mid,
                  'After adjusting for local prices, pay is around $median'),
              (IndicatorLevel.high,
                  'After adjusting for local prices, pay is above $median'),
            ]),
            entry(_locationIcon, 'Location cost of living', [
              (IndicatorLevel.low,
                  'More than $tolerance points above the national average (100)'),
              (IndicatorLevel.mid,
                  'Within $tolerance points of the national average (100)'),
              (IndicatorLevel.high,
                  'More than $tolerance points below the national average (100)'),
            ]),
            Row(
              children: [
                Icon(Icons.circle, size: 12, color: _levelColor(IndicatorLevel.unknown)),
                const SizedBox(width: 8),
                const Expanded(child: Text('Grey: no data for this location')),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Tap an icon on a result for details. Cost of living: BEA '
              'Regional Price Parities, 2024.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
