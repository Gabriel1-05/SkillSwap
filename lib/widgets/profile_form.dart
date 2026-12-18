import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/validators.dart';
import '../models/profile_details.dart';

class ProfileForm extends StatefulWidget {
  const ProfileForm({
    required this.initialProfile,
    required this.isSaving,
    required this.onSave,
    this.errorMessage,
    this.statusMessage,
    super.key,
  });

  final ProfileDetails initialProfile;
  final bool isSaving;
  final String? errorMessage;
  final String? statusMessage;
  final Future<bool> Function(ProfileDetails) onSave;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _universityController;
  late final TextEditingController _majorController;
  late final TextEditingController _yearController;
  late final Set<String> _teachSkillIds;
  late final Set<String> _learnSkillIds;
  late final Set<String> _availability;
  late String _learningMode;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialProfile.name);
    _universityController =
        TextEditingController(text: widget.initialProfile.university);
    _majorController = TextEditingController(text: widget.initialProfile.major);
    _yearController = TextEditingController(
      text: widget.initialProfile.year?.toString() ?? '',
    );
    _teachSkillIds =
        Set<String>.of(widget.initialProfile.teachSkillIds ?? const <String>[]);
    _learnSkillIds =
        Set<String>.of(widget.initialProfile.learnSkillIds ?? const <String>[]);
    _availability =
        Set<String>.of(widget.initialProfile.availability ?? const <String>[]);
    _learningMode = widget.initialProfile.learningMode ?? 'online';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _universityController.dispose();
    _majorController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_teachSkillIds.isEmpty ||
        _learnSkillIds.isEmpty ||
        _availability.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
          'Pilih minimal satu skill ajar, satu skill belajar, dan satu waktu tersedia.',
        ),
      ));
      return;
    }
    if (_teachSkillIds.intersection(_learnSkillIds).isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
          'Skill yang sama tidak boleh diajarkan dan dipelajari sekaligus.',
        ),
      ));
      return;
    }
    await widget.onSave(
      ProfileDetails(
        name: _nameController.text,
        university: _universityController.text,
        major: _majorController.text,
        year: int.parse(_yearController.text.trim()),
        teachSkillIds: _teachSkillIds.toList(growable: false),
        learnSkillIds: _learnSkillIds.toList(growable: false),
        availability: _availability.toList(growable: false),
        learningMode: _learningMode,
        rating: widget.initialProfile.rating,
        ratingCount: widget.initialProfile.ratingCount,
        totalSessions: widget.initialProfile.totalSessions,
      ),
    );
  }

  Widget _choiceGroup(
    String title,
    Map<String, String> options,
    Set<String> selected,
    Set<String> conflicting,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: options.entries.map((entry) {
              final isSelected = selected.contains(entry.key);
              final hasConflict = conflicting.contains(entry.key);
              return FilterChip(
                label: Text(entry.value),
                selected: isSelected,
                onSelected: widget.isSaving
                    ? null
                    : (value) => setState(() {
                          if (value) {
                            if (hasConflict) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Skill ini sudah dipilih di daftar yang lain.',
                                  ),
                                ),
                              );
                              return;
                            }
                            if (selected.length < 10) selected.add(entry.key);
                          } else {
                            selected.remove(entry.key);
                          }
                        }),
              );
            }).toList(),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
          children: [
            const Text(
              'Edit profil',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Nama, kampus, program studi, skill, dan jadwal dapat dilihat pengguna lain yang masuk untuk menampilkan rekomendasi.',
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              enabled: !widget.isSaving,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Nama lengkap',
                border: OutlineInputBorder(),
              ),
              validator: validateName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _universityController,
              enabled: !widget.isSaving,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Universitas',
                border: OutlineInputBorder(),
              ),
              validator: validateUniversity,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _majorController,
              enabled: !widget.isSaving,
              textInputAction: TextInputAction.done,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Program studi',
                border: OutlineInputBorder(),
              ),
              validator: validateMajor,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _yearController,
              enabled: !widget.isSaving,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(
                labelText: 'Tahun angkatan',
                hintText: 'Contoh: 2024',
                border: OutlineInputBorder(),
              ),
              validator: validateYear,
            ),
            const SizedBox(height: 18),
            _choiceGroup('Skill yang bisa diajarkan', supportedSkillLabels,
                _teachSkillIds, _learnSkillIds),
            const SizedBox(height: 14),
            _choiceGroup('Skill yang ingin dipelajari', supportedSkillLabels,
                _learnSkillIds, _teachSkillIds),
            const SizedBox(height: 14),
            _choiceGroup('Waktu yang tersedia', supportedAvailabilityLabels,
                _availability, const <String>{}),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _learningMode,
              decoration: const InputDecoration(
                labelText: 'Mode belajar',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'online', child: Text('Online')),
                DropdownMenuItem(value: 'offline', child: Text('Tatap muka')),
                DropdownMenuItem(value: 'flexible', child: Text('Fleksibel')),
              ],
              onChanged: widget.isSaving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _learningMode = value);
                    },
            ),
            if (widget.errorMessage != null) ...[
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  widget.errorMessage!,
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ),
            ],
            if (widget.statusMessage != null) ...[
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  widget.statusMessage!,
                  style: TextStyle(
                    color: AppColors.indigo,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: widget.isSaving ? null : _submit,
              icon: widget.isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                widget.isSaving ? 'Menyimpan profil...' : 'Simpan profil',
              ),
            ),
          ],
        ),
      );
}
