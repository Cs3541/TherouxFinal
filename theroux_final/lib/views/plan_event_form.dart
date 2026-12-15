import 'package:flutter/material.dart';

import '../models/plan_event.dart';
import '../presenters/data_query.dart';

/// Full-screen form for adding a plan item, or editing / deleting one.
///
/// Pops `true` when something was saved or deleted, so the caller can
/// reload.
class PlanEventForm extends StatefulWidget {
  const PlanEventForm({super.key, this.event, required this.initialDate});

  /// The item being edited, or null to add a new one.
  final PlanEvent? event;

  /// Date a new item starts on (usually the day selected on the calendar).
  final DateTime initialDate;

  @override
  State<PlanEventForm> createState() => _PlanEventFormState();
}

class _PlanEventFormState extends State<PlanEventForm> {
  final _formKey = GlobalKey<FormState>();
  final _repository = PlanEventRepository.instance;

  late PlanPurpose _purpose;
  late String _company;
  late String _jobTitle;
  late DateTime _date;
  late TimeOfDay _time;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;

  List<String> _companies = const [];
  List<String> _allTitles = const [];
  List<String> _titlesForCompany = const [];
  bool _saving = false;

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final start = event?.dateTime ??
        DateTime(
          widget.initialDate.year,
          widget.initialDate.month,
          widget.initialDate.day,
          9,
        );

    _purpose = event?.purpose ?? PlanPurpose.apply;
    _company = event?.company ?? '';
    _jobTitle = event?.jobTitle ?? '';
    _date = DateUtils.dateOnly(start);
    _time = TimeOfDay.fromDateTime(start);
    _locationController = TextEditingController(text: event?.location);
    _notesController = TextEditingController(text: event?.notes);

    _loadSuggestions();
  }

  @override
  void dispose() {
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadSuggestions() async {
    try {
      final query = DataQuery.instance;
      final companies = await query.companies();
      final titles = await query.jobTitles();
      final forCompany = await query.jobTitlesFor(_company);
      if (!mounted) return;
      setState(() {
        _companies = companies;
        _allTitles = titles;
        _titlesForCompany = forCompany;
      });
    } catch (_) {
      // Suggestions are a convenience; typing still works without them.
    }
  }

  Future<void> _companyChanged(String value) async {
    _company = value;
    final forCompany = await DataQuery.instance.jobTitlesFor(value);
    if (mounted) setState(() => _titlesForCompany = forCompany);
  }

  /// Companies containing the typed text, best matches (starts-with) first.
  Iterable<String> _companyOptions(TextEditingValue value) {
    final query = value.text.trim().toLowerCase();
    if (query.isEmpty) return const [];
    final starts = _companies.where((c) => c.toLowerCase().startsWith(query));
    final contains = _companies.where((c) {
      final lower = c.toLowerCase();
      return !lower.startsWith(query) && lower.contains(query);
    });
    return [...starts, ...contains].take(20);
  }

  /// With nothing typed: this company's titles. Otherwise: matching titles,
  /// this company's first.
  Iterable<String> _titleOptions(TextEditingValue value) {
    final query = value.text.trim().toLowerCase();
    if (query.isEmpty) return _titlesForCompany;
    final pool = [
      ..._titlesForCompany,
      ..._allTitles.where((t) => !_titlesForCompany.contains(t)),
    ];
    return pool.where((t) => t.toLowerCase().contains(query)).take(20);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  String? _nullIfBlank(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final event = PlanEvent(
      id: widget.event?.id,
      company: _company.trim(),
      jobTitle: _jobTitle.trim(),
      dateTime: DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      ),
      purpose: _purpose,
      location: _nullIfBlank(_locationController.text),
      notes: _nullIfBlank(_notesController.text),
    );

    try {
      if (_isEditing) {
        await _repository.update(event);
      } else {
        await _repository.insert(event);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Couldn\'t save this item: $e')),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this item?'),
        content: Text('$_company – $_jobTitle will be removed from your plan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _repository.delete(widget.event!.id!);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit plan item' : 'New plan item'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Purpose', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final purpose in PlanPurpose.values)
                    _PurposeChip(
                      purpose: purpose,
                      selected: purpose == _purpose,
                      onSelected: () => setState(() => _purpose = purpose),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Autocomplete<String>(
                initialValue: TextEditingValue(text: _company),
                optionsBuilder: _companyOptions,
                onSelected: _companyChanged,
                fieldViewBuilder: (context, controller, focusNode, _) =>
                    TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Company',
                    prefixIcon: Icon(Icons.business_outlined),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: _companyChanged,
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Enter a company name'
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              Autocomplete<String>(
                initialValue: TextEditingValue(text: _jobTitle),
                optionsBuilder: _titleOptions,
                onSelected: (value) => _jobTitle = value,
                fieldViewBuilder: (context, controller, focusNode, _) =>
                    TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Job title',
                    prefixIcon: Icon(Icons.work_outline),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => _jobTitle = value,
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Enter a job title'
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _PickerField(
                      label: 'Date',
                      icon: Icons.calendar_today_outlined,
                      value: localizations.formatMediumDate(_date),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PickerField(
                      label: 'Time',
                      icon: Icons.schedule,
                      value: localizations.formatTimeOfDay(_time),
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _locationController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Location (optional)',
                  hintText: 'Address, "Phone", "Zoom link"…',
                  prefixIcon: Icon(Icons.place_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check),
                label: Text(_isEditing ? 'Save changes' : 'Add to plan'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One purpose choice, shown in that purpose's color.
class _PurposeChip extends StatelessWidget {
  const _PurposeChip({
    required this.purpose,
    required this.selected,
    required this.onSelected,
  });

  final PlanPurpose purpose;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? purpose.onColor : purpose.color;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      avatar: Icon(purpose.icon, color: foreground, size: 18),
      label: Text(purpose.label),
      labelStyle: TextStyle(color: foreground, fontWeight: FontWeight.w600),
      selectedColor: purpose.color,
      backgroundColor: purpose.color.withValues(alpha: 0.08),
      side: BorderSide(color: purpose.color),
    );
  }
}

/// A read-only field that opens a picker when tapped.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
        ),
        child: Text(value),
      ),
    );
  }
}
