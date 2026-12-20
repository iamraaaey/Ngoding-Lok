import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/curriculum/curriculum.dart';

/// Public proof that one curriculum module was completed. A visitor can verify
/// it without signing in or reading the student's private user document.
class ModuleCertificate {
  final String certificateId;
  final String uid;
  final String moduleId;
  final String moduleTitle;
  final String moduleDescription;
  final String trackLabel;
  final String learnerName;
  final int score;
  final DateTime issuedAt;

  const ModuleCertificate({
    required this.certificateId,
    required this.uid,
    required this.moduleId,
    required this.moduleTitle,
    required this.moduleDescription,
    required this.trackLabel,
    required this.learnerName,
    required this.score,
    required this.issuedAt,
  });

  /// What the module is called comes from the curriculum, not from the record,
  /// so a certificate cannot claim more than the module it was issued for. The
  /// stored text is only for modules that have left the curriculum since.
  factory ModuleCertificate.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final moduleId = data['moduleId'] as String? ?? '';
    final module = Curriculum.tryById(moduleId);
    return ModuleCertificate(
      certificateId: doc.id,
      uid: data['uid'] as String? ?? '',
      moduleId: moduleId,
      moduleTitle:
          module?.title ??
          data['moduleTitle'] as String? ??
          'Ngoding Lok Module',
      moduleDescription:
          module?.description ?? data['moduleDescription'] as String? ?? '',
      trackLabel:
          module?.track.label ??
          data['trackLabel'] as String? ??
          'Learning Track',
      learnerName: data['learnerName'] as String? ?? 'Ngoding Lok learner',
      score: (data['score'] as num?)?.toInt() ?? 0,
      issuedAt: (data['issuedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
