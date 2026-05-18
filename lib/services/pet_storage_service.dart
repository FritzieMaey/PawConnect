import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/pet.dart';

const String _defaultPetImage = 'assets/images/Gohan.jpg';

class PetStorageService {
  final CollectionReference _petsRef = FirebaseFirestore.instance.collection(
    'pets',
  );

  Future<List<Map<String, dynamic>>> getAllPets() async {
    final snapshot = await _petsRef.get();
    return snapshot.docs
        .map((doc) => doc.data() as Map<String, dynamic>)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getUserPets(String userId) async {
    final snapshot = await _petsRef.where('ownerId', isEqualTo: userId).get();
    return snapshot.docs
        .map((doc) => doc.data() as Map<String, dynamic>)
        .toList();
  }

  Future<Map<String, dynamic>> addPet({
    required String ownerId,
    required String ownerName,
    required String name,
    required String breed,
    required String category,
    String? age,
    String? gender,
    String? description,
    String? location,
    String image = _defaultPetImage,
  }) async {
    try {
      final doc = await _petsRef.add({
        'ownerId': ownerId,
        'ownerName': ownerName,
        'name': name,
        'breed': breed,
        'category': category,
        'age': age,
        'gender': gender,
        'description': description,
        'location': location,
        'image': image,
        'createdAt': DateTime.now(),
        'status': 'Available',
        'id': '',
      });
      await _petsRef.doc(doc.id).update({'id': doc.id});
      final petData = await _petsRef.doc(doc.id).get();
      return {
        'success': true,
        'message': 'Pet listed successfully',
        'pet': petData.data() as Map<String, dynamic>,
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to add pet: $e'};
    }
  }

  Future<Map<String, dynamic>> updatePet({
    required String petId,
    required String ownerId,
    String? name,
    String? breed,
    String? category,
    String? age,
    String? gender,
    String? description,
    String? status,
  }) async {
    try {
      final doc = await _petsRef.doc(petId).get();
      final data = doc.data() as Map<String, dynamic>?;
      if (!doc.exists || data?['ownerId'] != ownerId) {
        return {'success': false, 'message': 'Pet not found or unauthorized'};
      }
      final updates = <String, dynamic>{};
      if (name != null) updates['name'] = name;
      if (breed != null) updates['breed'] = breed;
      if (category != null) updates['category'] = category;
      if (age != null) updates['age'] = age;
      if (gender != null) updates['gender'] = gender;
      if (description != null) updates['description'] = description;
      if (status != null) updates['status'] = status;
      updates['updatedAt'] = DateTime.now().toIso8601String();
      await _petsRef.doc(petId).update(updates);
      return {'success': true, 'message': 'Pet updated successfully'};
    } catch (e) {
      return {'success': false, 'message': 'Update failed: $e'};
    }
  }

  Future<Map<String, dynamic>> transferPetOwnership({
    required String petId,
    required String currentOwnerId,
    required String newOwnerId,
    required String newOwnerName,
  }) async {
    try {
      final doc = await _petsRef.doc(petId).get();
      final data = doc.data() as Map<String, dynamic>?;
      if (!doc.exists || data?['ownerId'] != currentOwnerId) {
        return {'success': false, 'message': 'Pet not found or unauthorized'};
      }
      await _petsRef.doc(petId).update({
        'ownerId': newOwnerId,
        'ownerName': newOwnerName,
        'status': 'Adopted',
        'updatedAt': DateTime.now().toIso8601String(),
      });
      return {
        'success': true,
        'message': 'Pet ownership transferred successfully',
      };
    } catch (e) {
      return {'success': false, 'message': 'Transfer failed: $e'};
    }
  }

  Future<Map<String, dynamic>> deletePet({
    required String petId,
    required String ownerId,
  }) async {
    try {
      final doc = await _petsRef.doc(petId).get();
      final data = doc.data() as Map<String, dynamic>?;
      if (!doc.exists || data?['ownerId'] != ownerId) {
        return {'success': false, 'message': 'Pet not found or unauthorized'};
      }
      await _petsRef.doc(petId).delete();
      return {'success': true, 'message': 'Pet removed successfully'};
    } catch (e) {
      return {'success': false, 'message': 'Delete failed: $e'};
    }
  }

  Pet mapToPet(Map<String, dynamic> map) {
    return Pet(
      id: map['id'] is String ? map['id'] as String : null,
      ownerId: map['ownerId'] is String ? map['ownerId'] as String : null,
      name: map['name'] ?? '',
      breed: map['breed'] ?? '',
      age: map['age'],
      gender: map['gender'],
      image: map['image'] ?? _defaultPetImage,
      description: map['description'],
      category: map['category'],
      ownerName: map['ownerName'],
      location: map['location'],
      isAdopted: map['status'] == 'Adopted',
    );
  }
}
