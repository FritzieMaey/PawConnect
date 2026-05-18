import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../constants/colors.dart';
import '../services/pet_storage_service.dart';
import '../services/image_utils.dart';
import '../services/auth_service.dart';

class PetDocumentsPage extends StatefulWidget {
  final String petId;
  final String petName;
  final bool isOwner;

  const PetDocumentsPage({
    super.key,
    required this.petId,
    required this.petName,
    this.isOwner = false,
  });

  @override
  State<PetDocumentsPage> createState() => _PetDocumentsPageState();
}

class _PetDocumentsPageState extends State<PetDocumentsPage> {
  final PetStorageService _petStorage = PetStorageService();
  final AuthService _authService = AuthService();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, String>> _documents = [];
  bool _isLoading = true;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = await _authService.getCurrentUser();
    _currentUserId = user?.id;
    final pets = await _petStorage.getAllPets();
    final pet = pets.firstWhere(
      (p) => p['id'] == widget.petId,
      orElse: () => <String, dynamic>{},
    );
    if (pet.isNotEmpty) {
      _documents = _petStorage.getDocuments(pet);
    }
    setState(() => _isLoading = false);
  }

  Future<void> _addDocument() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 30,
      maxWidth: 800,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final nameController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Document Name'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: 'e.g. Vaccination Record',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, nameController.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    final encoded = await ImageUtils.encodeResizedBase64(bytes, maxWidth: 600);
    await _petStorage.addPetDocument(
      petId: widget.petId,
      ownerId: _currentUserId!,
      docName: result,
      docData: encoded,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Document added')));
      _load();
    }
  }

  Future<void> _removeDocument(int index) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Document'),
        content: Text('Remove "${_documents[index]['name']}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _petStorage.removePetDocument(
      petId: widget.petId,
      ownerId: _currentUserId!,
      docIndex: index,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Document removed')));
      _load();
    }
  }

  void _viewDocument(int index) {
    final doc = _documents[index];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doc['name'] ?? 'Document'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                height: 400,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _buildDocImage(doc['data'] ?? ''),
              ),
              const SizedBox(height: 12),
              Text(
                doc['name'] ?? '',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                'Ownership Document',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _buildDocImage(String data) {
    if (data.isEmpty) {
      return const Center(child: Icon(Icons.description, size: 48, color: Colors.grey));
    }
    try {
      final bytes = base64Decode(data);
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(bytes, fit: BoxFit.contain, width: double.infinity, height: double.infinity),
      );
    } catch (_) {
      return const Center(child: Icon(Icons.broken_image, size: 48, color: Colors.grey));
    }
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
        title: Text('${widget.petName}\'s Documents'),
        actions: [
          if (widget.isOwner)
            IconButton(
              icon: const Icon(Icons.add, color: Colors.white),
              tooltip: 'Add Document',
              onPressed: _addDocument,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _documents.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.description, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text('No documents yet', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                      if (widget.isOwner) ...[
                        const SizedBox(height: 8),
                        Text('Tap + to add ownership documents', style: TextStyle(fontSize: 13, color: Colors.grey[400])),
                      ],
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _documents.length,
                    itemBuilder: (context, index) {
                      final doc = _documents[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 50, height: 50,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.description, color: AppColors.primary, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _viewDocument(index),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(doc['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                    const SizedBox(height: 2),
                                    const Text('Ownership Document', style: TextStyle(color: Colors.grey, fontSize: 11)),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.visibility, color: AppColors.primary, size: 20),
                              onPressed: () => _viewDocument(index),
                            ),
                            if (widget.isOwner)
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                onPressed: () => _removeDocument(index),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}