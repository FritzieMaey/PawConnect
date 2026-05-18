import 'package:flutter/material.dart';
import '../constants/colors.dart';
import '../services/adoption_request_service.dart';
import '../services/auth_service.dart';

class MyAdoptionRequestsPage extends StatefulWidget {
  const MyAdoptionRequestsPage({super.key});

  @override
  State<MyAdoptionRequestsPage> createState() => _MyAdoptionRequestsPageState();
}

class _MyAdoptionRequestsPageState extends State<MyAdoptionRequestsPage> {
  final AdoptionRequestService _adoptionService = AdoptionRequestService();
  final AuthService _authService = AuthService();

  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    final user = await _authService.getCurrentUser();
    if (user != null) {
      final requests = await _adoptionService.getRequestsByUser(user.id);
      requests.sort((a, b) {
        final dateA = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime.now();
        final dateB = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      setState(() {
        _requests = requests;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  String _formatDateTime(dynamic dateStr) {
    if (dateStr == null) return '';
    final dt = DateTime.tryParse(dateStr as String);
    if (dt == null) return '';
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day}/${dt.month}/${dt.year} $hour:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }

  void _showTimeline(Map<String, dynamic> request) {
    final timeline = (request['timeline'] as List?) ?? [];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6, maxChildSize: 0.85, minChildSize: 0.3, expand: false,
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
                            Column(children: [
                              Container(width: 16, height: 16, decoration: BoxDecoration(color: isLast ? AppColors.primary : Colors.grey, shape: BoxShape.circle)),
                              if (!isLast) Container(width: 2, height: 50, color: Colors.grey.shade300),
                            ]),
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

  Future<void> _confirmMeetGreet(Map<String, dynamic> request) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Meet & Greet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Did the meet & greet take place?', style: TextStyle(fontSize: 14)),
            const SizedBox(height: 8),
            if (request['meetGreetDate'] != null) ...[
              Text('Date: ${_formatDateTime(request['meetGreetDate'])}', style: const TextStyle(fontSize: 13, color: Colors.grey)),
              if (request['meetGreetLocation'] != null)
                Text('Location: ${request['meetGreetLocation']}', style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Didn't Happen")),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Yes, Completed!', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == null || !mounted) return;
    await _adoptionService.confirmMeetGreet(requestId: request['id'], completed: confirm);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(confirm ? 'Meet & greet completed!' : 'Meet & greet marked as not happened')));
      _loadRequests();
    }
  }

  Future<void> _cancelRequest(String requestId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text('Are you sure you want to cancel this adoption request?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, Cancel', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    final result = await _adoptionService.cancelRequest(requestId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message'] ?? '')));
      _loadRequests();
    }
  }

  void _viewDetails(Map<String, dynamic> request) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (ctx, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const Icon(Icons.description, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text('Request Details', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),
              _detailRow('Pet', request['petName'] ?? 'N/A'),
              _detailRow('Status', request['status'] ?? 'N/A'),
              _detailRow('Submitted', _formatDate(request['createdAt'])),
              if (request['updatedAt'] != null) _detailRow('Last Updated', _formatDate(request['updatedAt'])),
              const SizedBox(height: 16),
              const Text('Your Information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              _detailRow('Name', request['name'] ?? 'N/A'),
              _detailRow('Email', request['email'] ?? 'N/A'),
              _detailRow('Contact', request['contact'] ?? 'N/A'),
              _detailRow('Address', request['address'] ?? 'N/A'),
              _detailRow('Household', request['householdType'] ?? 'N/A'),
              _detailRow('Other Pets', request['otherPets'] ?? 'N/A'),
              _detailRow('Residence', request['residenceType'] ?? 'N/A'),
              _detailRow('Employment', request['employmentStatus'] ?? 'N/A'),
              if ((request['reason'] ?? '') != '') ...[
                const SizedBox(height: 12),
                const Text('Why You Want to Adopt:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 4),
                Text(request['reason'] ?? '', style: const TextStyle(fontSize: 13)),
              ],
              if (request['ownerNote'] != null && (request['ownerNote'] as String).isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: request['status'] == 'Approved' ? Colors.green.shade50 : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: request['status'] == 'Approved' ? Colors.green.shade200 : Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request['status'] == 'Approved' ? 'Owner Message:' : 'Owner Note:',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: request['status'] == 'Approved' ? Colors.green : Colors.orange),
                      ),
                      const SizedBox(height: 4),
                      Text(request['ownerNote'] as String, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  String _formatDate(dynamic dateStr) {
    if (dateStr == null) return 'N/A';
    final dt = DateTime.tryParse(dateStr as String);
    if (dt == null) return 'N/A';
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 100, child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, color: AppColors.darkText))),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor, textColor;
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
      case 'Cancelled':
        bgColor = Colors.grey.shade100;
        textColor = Colors.grey.shade800;
        break;
      default:
        bgColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
        title: const Text('My Adoption Requests'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _requests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text('No adoption requests', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      Text('Submit a request from any pet\'s detail page', style: TextStyle(fontSize: 13, color: Colors.grey[400])),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadRequests,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _requests.length,
                    itemBuilder: (context, index) {
                      final request = _requests[index];
                      final isPending = request['status'] == 'Pending';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
                        ),
                        child: InkWell(
                          onTap: () => _viewDetails(request),
                          borderRadius: BorderRadius.circular(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(request['petName'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.darkText)),
                                        const SizedBox(height: 2),
                                        Text(_formatDate(request['createdAt']), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                  _buildStatusBadge(request['status'] ?? 'Pending'),
                                ],
                              ),
                              // Fee
                              if (request['adoptionFee'] != null && (request['adoptionFee'] as String).isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.monetization_on, color: Colors.green, size: 14),
                                    const SizedBox(width: 4),
                                    Text('Adoption Fee: ₱${request['adoptionFee']}', style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                              // Meet & Greet Status
                              if (request['meetGreetStatus'] != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(
                                      request['meetGreetStatus'] == 'Completed' ? Icons.check_circle :
                                      request['meetGreetStatus'] == 'Scheduled' ? Icons.schedule : Icons.cancel,
                                      size: 14, color: request['meetGreetStatus'] == 'Completed' ? Colors.green : Colors.blue,
                                    ),
                                    const SizedBox(width: 4),
                                    Text('Meet & Greet: ${request['meetGreetStatus']}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                                        color: request['meetGreetStatus'] == 'Completed' ? Colors.green : Colors.blue)),
                                  ],
                                ),
                              ],
                              if (request['ownerNote'] != null && (request['ownerNote'] as String).isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    request['ownerNote'] as String,
                                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _showTimeline(request),
                                      icon: const Icon(Icons.timeline, size: 14),
                                      label: const Text('Timeline', style: TextStyle(fontSize: 11)),
                                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                    ),
                                  ),
                                  if (request['meetGreetStatus'] == 'Scheduled') ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _confirmMeetGreet(request),
                                        icon: const Icon(Icons.event_available, size: 14, color: Colors.green),
                                        label: const Text('Confirm Meeting', style: TextStyle(fontSize: 11, color: Colors.green)),
                                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), side: const BorderSide(color: Colors.green)),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (isPending) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _cancelRequest(request['id']),
                                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                                    label: const Text('Cancel Request', style: TextStyle(color: Colors.red, fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Colors.red),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}