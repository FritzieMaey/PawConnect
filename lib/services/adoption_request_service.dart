import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_service.dart';

class AdoptionRequestService {
  final CollectionReference _requestsRef =
      FirebaseFirestore.instance.collection('adoption_requests');

  Future<List<Map<String, dynamic>>> getAllRequests() async {
    final snapshot = await _requestsRef.get();
    return snapshot.docs
        .map((doc) => doc.data() as Map<String, dynamic>)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getRequestsForOwner(String ownerId) async {
    final snapshot =
        await _requestsRef.where('ownerId', isEqualTo: ownerId).get();
    return snapshot.docs
        .map((doc) => doc.data() as Map<String, dynamic>)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getRequestsByUser(String userId) async {
    final snapshot =
        await _requestsRef.where('requesterId', isEqualTo: userId).get();
    return snapshot.docs
        .map((doc) => doc.data() as Map<String, dynamic>)
        .toList();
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
  }) async {
    try {
      final doc = await _requestsRef.add({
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
        'status': 'Pending',
        'createdAt': DateTime.now().toIso8601String(),
        'id': '',
      });
      await _requestsRef.doc(doc.id).update({'id': doc.id});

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
  }) async {
    try {
      await _requestsRef.doc(requestId).update({'status': status});
      return {'success': true, 'message': 'Request $status'};
    } catch (e) {
      return {'success': false, 'message': 'Update failed: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteRequest(String requestId) async {
    try {
      await _requestsRef.doc(requestId).delete();
      return {'success': true, 'message': 'Request deleted'};
    } catch (e) {
      return {'success': false, 'message': 'Delete failed: $e'};
    }
  }
}
