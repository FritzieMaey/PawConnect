import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../constants/colors.dart';
import '../services/pet_storage_service.dart';
import '../services/auth_service.dart';
import '../services/image_utils.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/custom_button.dart';

class AddPetPage extends StatefulWidget {
  const AddPetPage({super.key});

  @override
  State<AddPetPage> createState() => _AddPetPageState();
}

class _AddPetPageState extends State<AddPetPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _breedController = TextEditingController();
  final _ageController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _petStorageService = PetStorageService();
  final _authService = AuthService();
  final ImagePicker _imagePicker = ImagePicker();

  String _selectedCategory = 'Dog';
  String _selectedGender = 'Male';
  String? _selectedImageBase64;
  bool isLoading = false;
  final List<Map<String, String>> _documents = [];
  final List<String> _customQuestions = [];
  final TextEditingController _feeController = TextEditingController();
  final TextEditingController _questionController = TextEditingController();

  final List<String> _categories = ['Dog', 'Cat', 'Bird', 'Rabbit'];
  final List<String> _genders = ['Male', 'Female'];

  @override
  void dispose() {
    _nameController.dispose();
    _breedController.dispose();
    _ageController.dispose();
    _descriptionController.dispose();
    _feeController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _submitPet() async {
    if (_nameController.text.trim().isEmpty) {
      _showError('Pet name is required');
      return;
    }
    if (_breedController.text.trim().isEmpty) {
      _showError('Breed is required');
      return;
    }

    setState(() => isLoading = true);

    final currentUser = await _authService.getCurrentUser();
    if (currentUser == null) {
      setState(() => isLoading = false);
      _showError('You must be logged in to list a pet');
      return;
    }

    final result = await _petStorageService.addPet(
      ownerId: currentUser.id,
      ownerName: currentUser.name,
      name: _nameController.text.trim(),
      breed: _breedController.text.trim(),
      category: _selectedCategory,
      age: _ageController.text.trim().isEmpty
          ? null
          : _ageController.text.trim(),
      gender: _selectedGender,
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      image: _selectedImageBase64 ?? 'assets/images/Gohan.jpg',
      documents: _documents.isEmpty ? null : _documents,
      adoptionFee: _feeController.text.trim().isEmpty ? null : _feeController.text.trim(),
      customQuestions: _customQuestions.isEmpty ? null : _customQuestions,
    );

    if (!mounted) return;
    setState(() => isLoading = false);

    if (result['success']) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pet listed successfully!')),
        );
        Navigator.pop(context);
      }
    } else {
      _showError(result['message'] ?? 'Failed to list pet');
    }
  }

  Future<void> _pickDocument() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final encoded = await ImageUtils.encodeResizedBase64(bytes, maxWidth: 600);
    if (!mounted) return;
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Document Name'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: 'e.g. Vaccination Record, Proof of Ownership',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                setState(() {
                  _documents.add({
                    'name': nameController.text.trim(),
                    'data': encoded,
                  });
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _removeDocument(int index) {
    setState(() {
      _documents.removeAt(index);
    });
  }

  Future<void> _pickPetImage() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final encoded = await ImageUtils.encodeResizedBase64(bytes, maxWidth: 400);
    if (!mounted) return;
    setState(() {
      _selectedImageBase64 = encoded;
    });
  }

  Uint8List? _decodeImage(String imageBase64) {
    try {
      return base64Decode(imageBase64);
    } catch (_) {
      return null;
    }
  }

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('List Your Pet'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pet Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Pet Photo',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkText,
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _pickPetImage,
                child: Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _selectedImageBase64 == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: AppColors.primary,
                              size: 34,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Tap to upload pet image',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Builder(
                                builder: (_) {
                                  final bytes = _decodeImage(
                                    _selectedImageBase64!,
                                  );
                                  if (bytes == null) {
                                    return Container(
                                      color: Colors.grey[200],
                                      alignment: Alignment.center,
                                      child: const Icon(Icons.broken_image),
                                    );
                                  }
                                  return Image.memory(bytes, fit: BoxFit.cover);
                                },
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedImageBase64 = null;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _nameController,
                hintText: 'Pet Name *',
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _breedController,
                hintText: 'Breed *',
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _ageController,
                hintText: 'Age (e.g., 2 Years)',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategory,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: AppColors.primary,
                    ),
                    items: _categories.map((String category) {
                      return DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedCategory = newValue!;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Gender Dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedGender,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: AppColors.primary,
                    ),
                    items: _genders.map((String gender) {
                      return DropdownMenuItem<String>(
                        value: gender,
                        child: Text(gender),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedGender = newValue!;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Description (optional)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Adoption Details',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.darkText),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _feeController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'Adoption Fee (optional, e.g. 500)',
                  prefixText: '₱ ',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Questions for Applicants (optional)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.darkText),
              ),
              const SizedBox(height: 4),
              const Text(
                'Add questions you want potential adopters to answer',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              ..._customQuestions.asMap().entries.map((entry) {
                final i = entry.key;
                final q = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.help_outline, color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(q, style: const TextStyle(fontSize: 13))),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 16),
                        onPressed: () {
                          setState(() => _customQuestions.removeAt(i));
                        },
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _questionController,
                      decoration: InputDecoration(
                        hintText: 'e.g. How many hours will the pet be alone?',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(Icons.add_circle, color: AppColors.primary, size: 28),
                    onPressed: () {
                      final text = _questionController.text.trim();
                      if (text.isNotEmpty) {
                        setState(() {
                          _customQuestions.add(text);
                          _questionController.clear();
                        });
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Ownership Documents',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.darkText),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload proof of ownership, vaccination records, etc.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              ..._documents.asMap().entries.map((entry) {
                final i = entry.key;
                final doc = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.description, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(doc['name'] ?? '', style: const TextStyle(fontSize: 13)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 18),
                        onPressed: () => _removeDocument(i),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickDocument,
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text('Add Document'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 32),
              isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : CustomButton(
                      text: 'List Pet for Adoption',
                      onPressed: _submitPet,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
