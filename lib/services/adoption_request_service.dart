import 'local_storage_service.dart';
import 'notification_service.dart';

class AdoptionRequestService {
  final LocalStorageService _storage = LocalStorageService();

  String _generateRequestId() {
    return 'req_${DateTime.now().millisecondsSinceEpoch}_${DateTime.now().microsecond}';
  }

  Future<List<Map<String, dynamic>>> getAllRequests() async {
    return await _storage.getAdoptionRequests();
  }

  Future<List<Map<String, dynamic>>> getRequestsForOwner(String ownerId) async {
    final requests = await _storage.getAdoptionRequests();
    return requests.where((r) => r['ownerId'] == ownerId).toList();
  }

  Future<List<Map<String, dynamic>>> getRequestsByUser(String userId) async {
    final requests = await _storage.getAdoptionRequests();
    return requests.where((r) => r['requesterId'] == userId).toList();
  }

  Future<Map<String, dynamic>> submitRequest({
    required String requesterId,
    required String requesterName,
    required String requesterEmail,
    required String ownerId,
    required String petId,
    required String petName,
    required String name,
    required String age,
    required String email,
    required String contact,
    required String address,
    required String householdType,
    required String bringHome,
    required String reason,
    String? otherPets,
    String? residenceType,
    String? petExperience,
    String? employmentStatus,
    String? reference,
    bool? agreedToContract,
    String? adoptionFee,
    List<Map<String, String>>? customAnswers,
  }) async {
    try {
      final requestId = _generateRequestId();
      final now = DateTime.now();

      final newRequest = {
        'id': requestId,
        'requesterId': requesterId,
        'requesterName': requesterName,
        'requesterEmail': requesterEmail,
        'ownerId': ownerId,
        'petId': petId,
        'petName': petName,
        'name': name,
        'age': age,
        'email': email,
        'contact': contact,
        'address': address,
        'householdType': householdType,
        'bringHome': bringHome,
        'reason': reason,
        'otherPets': otherPets ?? '',
        'residenceType': residenceType ?? '',
        'petExperience': petExperience ?? '',
        'employmentStatus': employmentStatus ?? '',
        'reference': reference ?? '',
        'agreedToContract': agreedToContract ?? false,
        'adoptionFee': adoptionFee ?? '',
        'customAnswers': customAnswers ?? [],
        'status': 'Pending',
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        'timeline': [
          {'event': 'Request Submitted', 'date': now.toIso8601String()},
        ],
        'meetGreetStatus': null,
        'meetGreetDate': null,
        'meetGreetLocation': null,
        'meetGreetNotes': null,
        'ownerNote': null,
      };

      final requests = await _storage.getAdoptionRequests();
      requests.add(newRequest);
      await _storage.saveAdoptionRequests(requests);

      NotificationService.showAdoptionNotification(
        petName: petName,
        adopterName: requesterName,
      );

      return {'success': true, 'message': 'Adoption request submitted'};
    } catch (e) {
      return {'success': false, 'message': 'Failed to submit request: $e'};
    }
  }

  Future<Map<String, dynamic>> updateRequestStatus({
    required String requestId,
    required String status,
    String? ownerNote,
  }) async {
    try {
      final requests = await _storage.getAdoptionRequests();
      final index = requests.indexWhere((r) => r['id'] == requestId);
      if (index == -1) {
        return {'success': false, 'message': 'Request not found'};
      }

      final now = DateTime.now();
      requests[index]['status'] = status;
      if (ownerNote != null) {
        requests[index]['ownerNote'] = ownerNote;
      }
      requests[index]['updatedAt'] = now.toIso8601String();
      final timeline = (requests[index]['timeline'] as List?) ?? [];
      final eventName = status == 'Approved' ? 'Adoption Approved! 🎉' : 'Status Changed to $status';
      timeline.add({'event': eventName, 'date': now.toIso8601String()});
      requests[index]['timeline'] = timeline;
      await _storage.saveAdoptionRequests(requests);
      return {'success': true, 'message': 'Request $status'};
    } catch (e) {
      return {'success': false, 'message': 'Update failed: $e'};
    }
  }

  Future<Map<String, dynamic>> cancelRequest(String requestId) async {
    try {
      final requests = await _storage.getAdoptionRequests();
      final index = requests.indexWhere((r) => r['id'] == requestId);
      if (index == -1) {
        return {'success': false, 'message': 'Request not found'};
      }
      final now = DateTime.now();
      requests[index]['status'] = 'Cancelled';
      requests[index]['updatedAt'] = now.toIso8601String();
      final timeline = (requests[index]['timeline'] as List?) ?? [];
      timeline.add({'event': 'Cancelled by Adopter', 'date': now.toIso8601String()});
      requests[index]['timeline'] = timeline;
      await _storage.saveAdoptionRequests(requests);
      return {'success': true, 'message': 'Request cancelled'};
    } catch (e) {
      return {'success': false, 'message': 'Cancel failed: $e'};
    }
  }

  Future<Map<String, dynamic>> scheduleMeetGreet({
    required String requestId,
    required String date,
    required String location,
    String? notes,
  }) async {
    try {
      final requests = await _storage.getAdoptionRequests();
      final index = requests.indexWhere((r) => r['id'] == requestId);
      if (index == -1) return {'success': false, 'message': 'Request not found'};

      requests[index]['meetGreetStatus'] = 'Scheduled';
      requests[index]['meetGreetDate'] = date;
      requests[index]['meetGreetLocation'] = location;
      requests[index]['meetGreetNotes'] = notes ?? '';
      final now = DateTime.now();
      final timeline = (requests[index]['timeline'] as List?) ?? [];
      timeline.add({'event': 'Meet & Greet Scheduled', 'date': now.toIso8601String()});
      requests[index]['timeline'] = timeline;
      requests[index]['updatedAt'] = now.toIso8601String();
      await _storage.saveAdoptionRequests(requests);
      return {'success': true, 'message': 'Meet & greet scheduled'};
    } catch (e) {
      return {'success': false, 'message': 'Schedule failed: $e'};
    }
  }

  Future<Map<String, dynamic>> confirmMeetGreet({
    required String requestId,
    required bool completed,
  }) async {
    try {
      final requests = await _storage.getAdoptionRequests();
      final index = requests.indexWhere((r) => r['id'] == requestId);
      if (index == -1) return {'success': false, 'message': 'Request not found'};

      final status = completed ? 'Completed' : 'Cancelled';
      requests[index]['meetGreetStatus'] = status;
      final now = DateTime.now();
      final timeline = (requests[index]['timeline'] as List?) ?? [];
      timeline.add({
        'event': completed ? 'Meet & Greet Completed' : 'Meet & Greet Cancelled',
        'date': now.toIso8601String(),
      });
      requests[index]['timeline'] = timeline;
      requests[index]['updatedAt'] = now.toIso8601String();
      await _storage.saveAdoptionRequests(requests);
      return {'success': true, 'message': completed ? 'Meet & greet completed' : 'Meet & greet cancelled'};
    } catch (e) {
      return {'success': false, 'message': 'Update failed: $e'};
    }
  }

  Future<Map<String, dynamic>> autoRejectExpired() async {
    try {
      final requests = await _storage.getAdoptionRequests();
      final now = DateTime.now();
      int rejected = 0;
      for (final request in requests) {
        if (request['status'] == 'Pending') {
          final createdAt = DateTime.tryParse(request['createdAt'] ?? '');
          if (createdAt != null && now.difference(createdAt).inDays >= 14) {
            request['status'] = 'Rejected';
            request['ownerNote'] = 'Auto-rejected: Request expired after 14 days';
            final timeline = (request['timeline'] as List?) ?? [];
            timeline.add({'event': 'Auto-rejected (expired)', 'date': now.toIso8601String()});
            request['timeline'] = timeline;
            rejected++;
          }
        }
      }
      if (rejected > 0) {
        await _storage.saveAdoptionRequests(requests);
      }
      return {'success': true, 'message': '$rejected expired requests rejected'};
    } catch (e) {
      return {'success': false, 'message': 'Auto-reject failed: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteRequest(String requestId) async {
    try {
      final requests = await _storage.getAdoptionRequests();
      requests.removeWhere((r) => r['id'] == requestId);
      await _storage.saveAdoptionRequests(requests);
      return {'success': true, 'message': 'Request deleted'};
    } catch (e) {
      return {'success': false, 'message': 'Delete failed: $e'};
    }
  }
}