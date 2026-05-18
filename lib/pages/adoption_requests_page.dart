import 'package:flutter/material.dart';
import '../constants/colors.dart';
import '../services/adoption_request_service.dart';
import '../services/auth_service.dart';
import '../services/pet_storage_service.dart';
import 'chat_detail_page.dart';

class AdoptionRequestsPage extends StatefulWidget {
  const AdoptionRequestsPage({super.key});

  @override
  State<AdoptionRequestsPage> createState() => _AdoptionRequestsPageState();
}

class _AdoptionRequestsPageState extends State<AdoptionRequestsPage> {
  final AdoptionRequestService _adoptionService = AdoptionRequestService();
  final AuthService _authService = AuthService();
  final PetStorageService _petStorageService = PetStorageService();

  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _filteredRequests = [];
  bool _isLoading = true;
  String _selectedFilter = 'Pending';

  final List<String> _filters = ['Pending', 'Under Review', 'Approved', 'Rejected', 'All'];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    final user = await _authService.getCurrentUser();
    if (user != null) {
      final requests = await _adoptionService.getRequestsForOwner(user.id);
      requests.sort((a, b) {
        final dateA = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime.now();
        final dateB = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      setState(() {
        _requests = requests;
        _applyFilter();
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _applyFilter() {
    if (_selectedFilter == 'All') {
      _filteredRequests = List.from(_requests);
    } else {
      _filteredRequests = _requests.where((r) => r['status'] == _selectedFilter).toList();
    }
  }

  Future<void> _markUnderReview(String requestId) async {
    await _adoptionService.updateRequestStatus(requestId: requestId, status: 'Under Review');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked as Under Review')));
      _loadRequests();
    }
  }

  Future<void> _deleteCompletedRequest(String requestId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Request'),
        content: const Text('Remove this request from your list?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    await _adoptionService.deleteRequest(requestId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request deleted')));
      _loadRequests();
    }
  }

  Future<void> _approveRequest(Map<String, dynamic> request) async {
    final hasContract = request['agreedToContract'] == true;
    if (!hasContract) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adopter did not agree to the adoption contract'), backgroundColor: Colors.red),
      );
      return;
    }

    final noteController = TextEditingController();
    String? approveNote;

    final showContract = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Approve Adoption'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Adopter has agreed to the contract',
                            style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'PAWCONNECT ADOPTION AGREEMENT\n\n'
                    '1. CARE STANDARDS: The Adopter agrees to provide proper food, water, shelter, and veterinary care.\n\n'
                    '2. INDOOR LIVING: The pet will primarily live indoors as a companion.\n\n'
                    '3. VETERINARY CARE: Regular veterinary care including vaccinations.\n\n'
                    '4. NO RESALE: The adopter agrees NOT to sell or give away the pet.\n\n'
                    '5. RETURN POLICY: If unable to care for the pet, return to Owner or PawConnect.\n\n'
                    '6. HOME CHECK: Allows home visit if requested.\n\n'
                    '7. UPDATES: Provide periodic updates and photos.\n\n'
                    '8. COMPLIANCE: Comply with local laws regarding pet ownership.\n\n'
                    '9. BREACH: Owner may reclaim pet if terms are breached.',
                    style: TextStyle(fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text('Add a message to the adopter (optional):', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Welcome to the family! Take good care of [pet name]...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => approveNote = v.trim(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                approveNote = noteController.text.trim();
                Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Accept & Transfer Ownership', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (showContract != true) return;

    final currentUser = await _authService.getCurrentUser();
    if (currentUser == null) return;

    final transferResult = await _petStorageService.transferPetOwnership(
      petId: request['petId'],
      currentOwnerId: currentUser.id,
      newOwnerId: request['requesterId'],
      newOwnerName: request['requesterName'],
    );

    if (transferResult['success']) {
      await _adoptionService.updateRequestStatus(
        requestId: request['id'],
        status: 'Approved',
        ownerNote: approveNote?.isNotEmpty == true ? approveNote : null,
      );
      if (mounted) {
        await _showApprovalSuccessDialog(request);
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(transferResult['message'] ?? 'Transfer failed'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _rejectWithNote(String requestId) async {
    final noteController = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Provide a reason for rejection (optional):', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Looking for a different home environment...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, noteController.text.trim()),
            child: const Text('Reject', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (note == null || !mounted) return;
    final result = await _adoptionService.updateRequestStatus(
      requestId: requestId,
      status: 'Rejected',
      ownerNote: note.isNotEmpty ? note : null,
    );
    if (result['success'] && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request Rejected')));
      _loadRequests();
    }
  }

  String _formatDate(dynamic dateStr) {
    if (dateStr == null) return '';
    final dt = DateTime.tryParse(dateStr as String);
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _formatDateTime(dynamic dateStr) {
    if (dateStr == null) return '';
    final dt = DateTime.tryParse(dateStr as String);
    if (dt == null) return '';
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day}/${dt.month}/${dt.year} $hour:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }

  Future<void> _scheduleMeetGreet(Map<String, dynamic> request) async {
    final dateCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Schedule Meet & Greet'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Arrange a meeting with the adopter:', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () async {
                    final date = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 60)),
                    );
                    if (date != null) {
                      final time = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay.fromDateTime(selectedDate),
                      );
                      if (time != null) {
                        selectedDate = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                        setDialogState(() {
                          dateCtrl.text = '${date.day}/${date.month}/${date.year} ${time.format(ctx)}';
                        });
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 18),
                        const SizedBox(width: 8),
                        Text(dateCtrl.text.isEmpty ? 'Select date & time' : dateCtrl.text),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Location (e.g. Pet Cafe, Park)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.location_on),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Additional notes (optional)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.notes),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: dateCtrl.text.isEmpty || locationCtrl.text.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Schedule', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (result != true || !mounted) return;
    await _adoptionService.scheduleMeetGreet(
      requestId: request['id'],
      date: selectedDate.toIso8601String(),
      location: locationCtrl.text.trim(),
      notes: notesCtrl.text.trim().isNotEmpty ? notesCtrl.text.trim() : null,
    );
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Meet & greet scheduled!')));
    _loadRequests();
  }

  void _showTimeline(Map<String, dynamic> request) {
    final timeline = (request['timeline'] as List?) ?? [];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        minChildSize: 0.3,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.timeline, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text('Request Timeline', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: timeline.isEmpty
                  ? const Center(child: Text('No timeline events'))
                  : ListView.builder(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: timeline.length,
                      itemBuilder: (ctx, i) {
                        final event = timeline[i] as Map<String, dynamic>;
                        final isLast = i == timeline.length - 1;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Container(
                                  width: 16, height: 16,
                                  decoration: BoxDecoration(
                                    color: isLast ? AppColors.primary : Colors.grey,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                if (!isLast)
                                  Container(
                                    width: 2,
                                    height: 50,
                                    color: Colors.grey.shade300,
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(event['event'] ?? '', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: isLast ? AppColors.primary : AppColors.darkText)),
                                    const SizedBox(height: 2),
                                    Text(_formatDateTime(event['date']), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _compareApplicants() {
    final pending = _requests.where((r) => r['status'] == 'Pending').toList();
    if (pending.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least 2 pending requests to compare')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.compare_arrows, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text('Compare Applicants', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount: pending.length,
                itemBuilder: (ctx, i) {
                  final r = pending[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 32, height: 32,
                              decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                              child: Center(child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                            ),
                            const SizedBox(width: 8),
                            Text(r['requesterName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _compactRow('Experience', r['petExperience'] ?? 'Not specified'),
                        _compactRow('Household', r['householdType'] ?? 'N/A'),
                        _compactRow('Other Pets', r['otherPets'] ?? 'N/A'),
                        _compactRow('Residence', r['residenceType'] ?? 'N/A'),
                        _compactRow('Employment', r['employmentStatus'] ?? 'N/A'),
                        if (r['adoptionFee'] != null && (r['adoptionFee'] as String).isNotEmpty)
                          _compactRow('Fee Offer', '₱${r['adoptionFee']}'),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _compactRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

  Future<void> _showApprovalSuccessDialog(Map<String, dynamic> request) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70, height: 70,
                decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                child: const Icon(Icons.check, color: Colors.white, size: 40),
              ),
              const SizedBox(height: 20),
              const Text('Adoption Approved!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green)),
              const SizedBox(height: 16),
              // Adoption Certificate
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.orange.shade300, width: 2),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.orange.shade50,
                ),
                child: Column(
                  children: [
                    const Icon(Icons.auto_awesome, color: Colors.orange, size: 28),
                    const SizedBox(height: 8),
                    const Text('ADOPTION CERTIFICATE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.orange)),
                    const SizedBox(height: 12),
                    Text('This certifies that', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const SizedBox(height: 4),
                    Text('${request['requesterName'] ?? 'The Adopter'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('has adopted', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const SizedBox(height: 4),
                    Text('${request['petName'] ?? 'Pet Name'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    const SizedBox(height: 8),
                    Text('on ${_formatDate(DateTime.now().toIso8601String())}', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                      child: const Text(
                        'PawConnect - Connecting Hearts, One Paw at a Time',
                        style: TextStyle(fontSize: 9, color: Colors.grey, fontStyle: FontStyle.italic),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('${request['petName'] ?? 'Pet'} has been transferred to ${request['requesterName'] ?? 'the adopter'}.', style: const TextStyle(fontSize: 13), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                child: const Row(
                  children: [
                    Icon(Icons.info, color: Colors.blue, size: 16),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text('The adopter can now view ownership documents from the pet detail page.', style: TextStyle(fontSize: 11, color: Colors.blue)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (mounted) {
      _loadRequests();
    }
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color textColor;

    switch (status) {
      case 'Pending':
        bgColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        break;
      case 'Under Review':
        bgColor = Colors.blue.shade100;
        textColor = Colors.blue.shade800;
        break;
      case 'Approved':
        bgColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        break;
      default:
        bgColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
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
        title: const Text('Adoption Requests'),
        actions: [
          IconButton(
            icon: const Icon(Icons.compare_arrows),
            tooltip: 'Compare Applicants',
            onPressed: _compareApplicants,
          ),
          IconButton(
            icon: const Icon(Icons.timeline),
            tooltip: 'Auto-reject Expired (14 days)',
            onPressed: () async {
              final result = await _adoptionService.autoRejectExpired();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message'] ?? '')));
              _loadRequests();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _requests.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No adoption requests yet',
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Filter Chips
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: _filters.map((filter) {
                        final count = filter == 'All'
                            ? _requests.length
                            : _requests.where((r) => r['status'] == filter).length;
                        final isSelected = _selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text('$filter ($count)', style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : AppColors.darkText)),
                            selected: isSelected,
                            onSelected: (v) {
                              setState(() {
                                _selectedFilter = filter;
                                _applyFilter();
                              });
                            },
                            selectedColor: AppColors.primary,
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadRequests,
                    color: AppColors.primary,
                    child: _filteredRequests.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.inbox, size: 48, color: Colors.grey[300]),
                                const SizedBox(height: 8),
                                Text('No $_selectedFilter requests', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _filteredRequests.length,
                            itemBuilder: (context, index) {
                              final request = _filteredRequests[index];
                              final isPending = request['status'] == 'Pending';
                              final isUnderReview = request['status'] == 'Under Review';
                              final canDelete = request['status'] == 'Rejected' || request['status'] == 'Cancelled' || request['status'] == 'Approved';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header with Status
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    request['petName'] ?? 'Unknown Pet',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'From: ${request['requesterName'] ?? 'Unknown'}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDate(request['createdAt']),
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            _buildStatusBadge(request['status'] ?? 'Pending'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Requester Details
                        _buildDetailRow(
                          'Email',
                          request['requesterEmail'] ?? 'N/A',
                        ),
                        _buildDetailRow('Contact', request['contact'] ?? 'N/A'),
                        _buildDetailRow('Address', request['address'] ?? 'N/A'),
                        _buildDetailRow(
                          'Household Type',
                          request['householdType'] ?? 'N/A',
                        ),
                        _buildDetailRow(
                          'Other Pets',
                          request['otherPets'] != null && (request['otherPets'] as String).isNotEmpty
                              ? request['otherPets'] as String
                              : 'Not specified',
                        ),
                        _buildDetailRow(
                          'Residence',
                          request['residenceType'] != null && (request['residenceType'] as String).isNotEmpty
                              ? request['residenceType'] as String
                              : 'Not specified',
                        ),
                        _buildDetailRow(
                          'Employment',
                          request['employmentStatus'] != null && (request['employmentStatus'] as String).isNotEmpty
                              ? request['employmentStatus'] as String
                              : 'Not specified',
                        ),
                        const SizedBox(height: 12),
                        // Reason
                        if (request['reason'] != null &&
                            (request['reason'] as String).isNotEmpty) ...[
                          const Text(
                            'Why they want to adopt:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            request['reason'] ?? '',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.darkText,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Pet Experience
                        if (request['petExperience'] != null &&
                            (request['petExperience'] as String).isNotEmpty) ...[
                          const Text(
                            'Pet Experience:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            request['petExperience'] ?? '',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.darkText,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Reference
                        if (request['reference'] != null &&
                            (request['reference'] as String).isNotEmpty)
                          _buildDetailRow('Reference', request['reference'] as String),
                        // Owner Note
                        if (request['ownerNote'] != null && (request['ownerNote'] as String).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: request['status'] == 'Approved' ? Colors.green.shade50 : Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: request['status'] == 'Approved' ? Colors.green.shade200 : Colors.orange.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      request['status'] == 'Approved' ? Icons.thumb_up : Icons.info,
                                      size: 14,
                                      color: request['status'] == 'Approved' ? Colors.green : Colors.orange,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      request['status'] == 'Approved' ? 'Approval Note:' : 'Rejection Note:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11,
                                        color: request['status'] == 'Approved' ? Colors.green : Colors.orange,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  request['ownerNote'] as String,
                                  style: const TextStyle(fontSize: 12, color: AppColors.darkText),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Contract status
                        if (request['agreedToContract'] == true) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle, color: Colors.green, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  'Adoption Contract Accepted',
                                  style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Adoption Fee
                        if (request['adoptionFee'] != null && (request['adoptionFee'] as String).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.monetization_on, color: Colors.green, size: 14),
                                const SizedBox(width: 4),
                                Text('Adoption Fee: ₱${request['adoptionFee']}', style: const TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                        // Custom Answers
                        if (request['customAnswers'] != null) ...[
                          const SizedBox(height: 8),
                          ...(() {
                            final answers = request['customAnswers'] as List;
                            return answers.map((a) {
                              if (a is Map) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Q: ${a['question'] ?? ''}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey)),
                                      Text('A: ${a['answer'] ?? ''}', style: const TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            }).toList();
                          })(),
                        ],
                        // Meet & Greet Status
                        if (request['meetGreetStatus'] != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: request['meetGreetStatus'] == 'Completed'
                                  ? Colors.green.shade50
                                  : request['meetGreetStatus'] == 'Scheduled'
                                      ? Colors.blue.shade50
                                      : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  request['meetGreetStatus'] == 'Completed' ? Icons.check_circle :
                                  request['meetGreetStatus'] == 'Scheduled' ? Icons.schedule : Icons.cancel,
                                  size: 14,
                                  color: request['meetGreetStatus'] == 'Completed' ? Colors.green :
                                      request['meetGreetStatus'] == 'Scheduled' ? Colors.blue : Colors.grey,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Meet & Greet: ${request['meetGreetStatus']}',
                                  style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w600,
                                    color: request['meetGreetStatus'] == 'Completed' ? Colors.green :
                                        request['meetGreetStatus'] == 'Scheduled' ? Colors.blue : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Timeline & Meet & Greet Buttons
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _showTimeline(request),
                                icon: const Icon(Icons.timeline, size: 14),
                                label: const Text('Timeline', style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                            if (isPending) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _scheduleMeetGreet(request),
                                  icon: const Icon(Icons.event, size: 14),
                                  label: const Text('Meet & Greet', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    foregroundColor: Colors.blue,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        // Action Buttons
                        if (isPending || isUnderReview) ...[
                          const Divider(),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              if (isPending) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _markUnderReview(request['id']),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Colors.orange),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    child: const Text('Review', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600, fontSize: 12)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _rejectWithNote(request['id']),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Colors.red),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  child: const Text('Reject', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600, fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _approveRequest(request),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  child: const Text('Approve', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
                                ),
                              ),
                            ],
                          ),
                        ],
                        // Message Adopter Button
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ChatDetailPage(
                                        otherUserId: request['requesterId'] ?? '',
                                        ownerName: request['requesterName'] ?? 'Adopter',
                                        petName: request['petName'] ?? 'Pet',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.message, size: 14),
                                label: const Text('Message Adopter', style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  foregroundColor: AppColors.primary,
                                ),
                              ),
                            ),
                            if (canDelete) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _deleteCompletedRequest(request['id']),
                                  icon: const Icon(Icons.delete, size: 14, color: Colors.red),
                                  label: const Text('Delete', style: TextStyle(fontSize: 11, color: Colors.red)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
