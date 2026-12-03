import 'entities/user_profile.dart';

class ProfileCompletionItem {
  const ProfileCompletionItem({required this.label, required this.done});

  final String label;
  final bool done;
}

/// Completion checklist based on editable profile fields only.
abstract final class ProfileCompletion {
  static List<ProfileCompletionItem> items(MyProfile me) {
    final profile = me.profile;
    return [
      ProfileCompletionItem(
        label: 'Profile photo',
        done: profile.photoUrls.isNotEmpty,
      ),
      ProfileCompletionItem(
        label: 'Display name',
        done: profile.displayName.trim().isNotEmpty,
      ),
      ProfileCompletionItem(label: 'Age', done: profile.age >= 18),
      ProfileCompletionItem(
        label: 'Bio',
        done: profile.bio.trim().isNotEmpty,
      ),
      ProfileCompletionItem(
        label: 'City',
        done: profile.city.trim().isNotEmpty,
      ),
      ProfileCompletionItem(
        label: 'Interests',
        done: profile.interests.isNotEmpty,
      ),
      ProfileCompletionItem(
        label: 'Additional photos',
        done: profile.photoUrls.length >= 2,
      ),
      ProfileCompletionItem(
        label: 'Relationship goal',
        done: profile.relationshipGoal != null,
      ),
    ];
  }

  static int percent(MyProfile me) {
    final list = items(me);
    if (list.isEmpty) return 0;
    final done = list.where((item) => item.done).length;
    return ((done / list.length) * 100).round();
  }
}
