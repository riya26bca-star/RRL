import 'package:flutter/material.dart';

import '../models/electricity_reading.dart';
import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';
import '../utils/validators.dart';

/// Form screen for adding a new reading or editing an existing one.
class AddReadingScreen extends StatefulWidget {
  const AddReadingScreen({
    super.key,
    this.existingReading,
  });

  final ElectricityReading? existingReading;

  bool get isEditing => existingReading != null;

  @override
  State<AddReadingScreen> createState() => _AddReadingScreenState();
}

class _AddReadingScreenState extends State<AddReadingScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _valueController;
  late final TextEditingController _notesController;
  late DateTime _selectedDateTime;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReading;
    _valueController = TextEditingController(
      text: existing != null ? existing.meterValue.toString() : '',
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _selectedDateTime = existing?.recordedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _valueController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDateTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (pickedTime == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  void _saveReading() {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }
    final parsedValue = double.parse(_valueController.text.trim());
    final reading = ElectricityReading(
      id: widget.existingReading?.id,
      meterValue: parsedValue,
      recordedAt: _selectedDateTime,
      notes: _notesController.text.trim(),
    );
    Navigator.of(context).pop(reading);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditing ? 'Edit Reading' : 'Add Reading';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _valueController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Meter Reading (${AppConstants.unitLabel})',
                  hintText: 'e.g. 12450.5',
                  prefixIcon: Icon(Icons.electric_meter_outlined),
                ),
                validator: Validators.validateMeterValue,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(DateFormatter.formatDate(_selectedDateTime)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                      label: Text(TimeOfDay.fromDateTime(_selectedDateTime).format(context)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'e.g. Monthly check, AC usage high',
                  prefixIcon: Icon(Icons.notes_outlined),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saveReading,
                icon: const Icon(Icons.save_outlined),
                label: Text(widget.isEditing ? 'Save Changes' : 'Save Reading'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
