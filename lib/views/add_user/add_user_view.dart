import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_validators.dart';
import '../../viewmodels/user_viewmodel.dart';
import '../../widgets/custom_textfield.dart';

/// Screen for registering a new user, matching the Figma "Add A New User" modal design.
class AddUserView extends StatefulWidget {
  const AddUserView({super.key});

  @override
  State<AddUserView> createState() => _AddUserViewState();
}

class _AddUserViewState extends State<AddUserView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  DateTime? _selectedDob;
  File? _selectedImageFile;
  String? _imageError;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1024,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _selectedImageFile = File(picked.path);
        _imageError = null;
      });
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Could not pick image: $e', isError: true);
    }
  }

  Future<void> _pickDateOfBirth() async {
    final DateTime now = DateTime.now();
    final DateTime initialDate =
        _selectedDob ?? DateTime(now.year - 25, now.month, now.day);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(now) ? now : initialDate,
      firstDate: DateTime(1900),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryBlue,
              onPrimary: Colors.white,
              surface: AppColors.surface,
              onSurface: AppColors.primaryText,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;
    setState(() {
      _selectedDob = picked;
      _dobController.text = UserModel.formatDateOfBirth(picked);
    });
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();

    final bool formValid = _formKey.currentState?.validate() ?? false;
    if (_selectedImageFile == null) {
      setState(() {
        _imageError = 'Please select a profile image from gallery';
      });
    }
    if (!formValid || _selectedImageFile == null || _selectedDob == null) {
      return;
    }

    final UserViewModel userVm = context.read<UserViewModel>();
    final bool success = await userVm.addUser(
      name: _nameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      dateOfBirth: UserModel.formatDateOfBirth(_selectedDob!),
      profileImageFile: _selectedImageFile!,
    );

    if (!mounted) return;

    if (success) {
      _showSnackBar('User added successfully');
      Navigator.of(context).pop(true);
    } else if (userVm.errorMessage != null) {
      _showSnackBar(userVm.errorMessage!, isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final int? calculatedAge = _selectedDob != null
        ? UserModel.calculateAge(UserModel.formatDateOfBirth(_selectedDob!))
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkHeader,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Add A New User',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Consumer<UserViewModel>(
          builder: (context, userVm, _) {
            final bool isSaving = userVm.isAddingUser;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.cardShadow,
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Add A New User',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Center(
                            child: Column(
                              children: [
                                GestureDetector(
                                  onTap:
                                      isSaving ? null : _pickImageFromGallery,
                                  child: _ProfileAvatarPicker(
                                    imageFile: _selectedImageFile,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _selectedImageFile == null
                                      ? 'Tap to select profile image'
                                      : 'Tap to change image',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _imageError != null
                                        ? AppColors.error
                                        : AppColors.mutedText,
                                    fontWeight: _imageError != null
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                  ),
                                ),
                                if (_imageError != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    _imageError!,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          CustomTextField(
                            label: 'Name',
                            controller: _nameController,
                            hintText: 'Enter full name',
                            enabled: !isSaving,
                            validator: AppValidators.validateName,
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            label: 'Phone Number',
                            controller: _phoneController,
                            hintText: 'Enter phone number',
                            keyboardType: TextInputType.phone,
                            enabled: !isSaving,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9+\-\s\(\)]'),
                              ),
                            ],
                            validator: AppValidators.validatePhoneNumber,
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            label: 'Date of Birth',
                            controller: _dobController,
                            hintText: 'Select date of birth',
                            readOnly: true,
                            enabled: !isSaving,
                            onTap: isSaving ? null : _pickDateOfBirth,
                            validator: (_) =>
                                AppValidators.validateDateOfBirth(_selectedDob),
                            suffixIcon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                              color: AppColors.mutedText,
                            ),
                          ),
                          if (calculatedAge != null) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Calculated Age: $calculatedAge',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              SizedBox(
                                height: 40,
                                width: 100,
                                child: TextButton(
                                  onPressed: isSaving
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  style: TextButton.styleFrom(
                                    backgroundColor: AppColors.cancelButtonBg,
                                    foregroundColor: AppColors.cancelButtonText,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 40,
                                width: 104,
                                child: ElevatedButton(
                                  onPressed: isSaving ? null : _handleSave,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: isSaving
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Save',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Circular avatar picker matching the Figma blue gradient + bottom camera overlay.
class _ProfileAvatarPicker extends StatelessWidget {
  const _ProfileAvatarPicker({required this.imageFile});

  final File? imageFile;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: imageFile == null
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.avatarGradientStart,
                  AppColors.avatarGradientEnd,
                ],
              )
            : null,
        border: Border.all(
          color: AppColors.primaryBlue.withValues(alpha: 0.25),
          width: 2,
        ),
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageFile != null)
              Image.file(
                imageFile!,
                fit: BoxFit.cover,
              )
            else
              const Center(
                child: Icon(
                  Icons.person_rounded,
                  size: 56,
                  color: Color(0xFFE3F2FD),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: 28,
                color: Colors.black.withValues(alpha: 0.42),
                child: const Center(
                  child: Icon(
                    Icons.camera_alt_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
