import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/router/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/network/pagination.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../core/widgets/top_snack.dart';
import '../../auth/presentation/viewmodels/session_view_model.dart';
import '../../chat/data/message_requests_store.dart';
import '../../chat/presentation/open_chat.dart' show openChatWithMember;
import '../../chat/presentation/viewmodels/conversations_view_model.dart';
import '../../discovery/domain/entities/discovery_filter.dart';
import '../../discovery/presentation/viewmodels/discovery_view_model.dart';
import '../../discovery/presentation/widgets/profile_card.dart';
import '../../matches/presentation/viewmodels/matches_view_model.dart';
import '../../onboarding/data/services/photo_picker.dart';
import '../../platform/domain/platform_models.dart';
import '../../profile/domain/entities/login_activity.dart';
import '../../profile/domain/entities/user_profile.dart';
import '../../profile/domain/profile_completion.dart';
import '../../profile/presentation/viewmodels/my_profile_view_model.dart';

const reportReasons = <String, String>{
  'FAKE_PROFILE': 'Fake profile',
  'INAPPROPRIATE_PHOTOS': 'Inappropriate photos',
  'HARASSMENT': 'Harassment',
  'SPAM_OR_SCAM': 'Spam or scam',
  'UNDERAGE': 'Under 18',
  'OFFLINE_BEHAVIOUR': 'Offline behaviour',
  'OTHER': 'Something else',
};

class _SheetHeader extends StatelessWidget {
  const _SheetHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ],
    );
  }
}

void showFailure(BuildContext context, Object error) {
  final message = error is Failure ? error.message : 'Something went wrong.';
  showTopSnackBar(context, message);
}

Future<String?> pickReportReason(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('Why are you reporting this?')),
          for (final entry in reportReasons.entries)
            ListTile(
              title: Text(entry.value),
              onTap: () => Navigator.pop(context, entry.key),
            ),
        ],
      ),
    ),
  );
}

Future<void> blockMember(
  BuildContext context,
  WidgetRef ref,
  String userId,
  String name,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Block $name?'),
      content: const Text(
        'They will disappear from Discover, and any match with them will end.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(platformRepositoryProvider).blockUser(userId);
    ref
      ..invalidate(discoveryViewModelProvider)
      ..invalidate(matchesViewModelProvider)
      ..invalidate(conversationsViewModelProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name is blocked')),
      );
    }
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}

Future<void> reportMember(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  String? messageId,
}) async {
  final reason = await pickReportReason(context);
  if (reason == null || !context.mounted) return;
  try {
    final platform = ref.read(platformRepositoryProvider);
    if (messageId != null) {
      await platform.reportMessage(messageId: messageId, reason: reason);
    } else {
      await platform.reportUser(userId: userId, reason: reason);
    }
    ref
      ..invalidate(discoveryViewModelProvider)
      ..invalidate(matchesViewModelProvider)
      ..invalidate(conversationsViewModelProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report sent. They are also blocked.')),
      );
    }
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}

class MemberNameSearchSheet extends ConsumerStatefulWidget {
  const MemberNameSearchSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const MemberNameSearchSheet(),
    );
  }

  @override
  ConsumerState<MemberNameSearchSheet> createState() =>
      _MemberNameSearchSheetState();
}

/// Cached member directory for instant local search suggestions.
/// Kept alive and built from fast local sources only (no discovery wait).
final memberSearchCatalogProvider =
    FutureProvider<List<UserProfile>>((ref) async {
  ref.keepAlive();
  final seen = <String>{};
  final found = <UserProfile>[];
  void consider(UserProfile? profile) {
    if (profile == null || profile.id.isEmpty || !seen.add(profile.id)) return;
    found.add(profile);
  }

  final matchesFuture = ref
      .read(matchRepositoryProvider)
      .getMatches(page: const PageRequest(limit: 50));
  final chatsFuture = ref
      .read(chatRepositoryProvider)
      .getConversations(page: const PageRequest(limit: 50));
  final receivedFuture = ref
      .read(platformRepositoryProvider)
      .likesReceived()
      .catchError((_) => <LikedPerson>[]);
  final sentFuture = ref
      .read(platformRepositoryProvider)
      .likesSent()
      .catchError((_) => <LikedPerson>[]);

  final matches = await matchesFuture;
  final chats = await chatsFuture;
  final received = await receivedFuture;
  final sent = await sentFuture;

  for (final match in matches.items) {
    consider(match.otherUser);
  }
  for (final conversation in chats.items) {
    consider(conversation.otherUser);
  }
  for (final like in received) {
    consider(like.user);
  }
  for (final like in sent) {
    consider(like.user);
  }

  found.sort(
    (a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
  );
  return found;
});

class _MemberNameSearchSheetState extends ConsumerState<MemberNameSearchSheet> {
  final _controller = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _rank(UserProfile profile, String query) {
    final name = profile.displayName.toLowerCase();
    if (name == query) return 0;
    if (name.startsWith(query)) return 1;
    if (name.split(RegExp(r'\s+')).any((part) => part.startsWith(query))) {
      return 2;
    }
    if (name.contains(query)) return 3;
    return 4;
  }

  bool _matchesQuery(UserProfile profile, String query) {
    final name = profile.displayName.toLowerCase();
    return name.startsWith(query) ||
        name.contains(query) ||
        name.split(RegExp(r'\s+')).any((part) => part.startsWith(query));
  }

  List<UserProfile> _filter(List<UserProfile> catalog, String raw) {
    final query = raw.trim().toLowerCase();
    if (query.isEmpty) return const [];
    final hits = [
      for (final profile in catalog)
        if (_matchesQuery(profile, query)) profile,
    ]..sort((a, b) => _rank(a, query).compareTo(_rank(b, query)));
    return hits.take(40).toList();
  }

  Future<void> _openProfile(UserProfile profile) async {
    await ProfileDetailsSheet.show(
      context,
      profile,
      onMessage: () => openChatWithMember(ref, profile, tryLikeBack: true),
      onBlock: () =>
          blockMember(context, ref, profile.id, profile.displayName),
      onReport: () => reportMember(context, ref, userId: profile.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(memberSearchCatalogProvider);
    final results = catalog.maybeWhen(
      data: (items) => _filter(items, _query),
      orElse: () => const <UserProfile>[],
    );
    final loading = catalog.isLoading;
    final query = _query.trim();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            top: AppSpacing.md,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHeader('Search members'),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Type a name',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (loading)
                const LinearProgressIndicator(minHeight: 2)
              else
                const SizedBox(height: 2),
              if (catalog.hasError) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  catalog.error is Failure
                      ? (catalog.error! as Failure).message
                      : 'Could not load members.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (!loading &&
                  query.isNotEmpty &&
                  results.isEmpty &&
                  catalog.hasValue) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No members found for that name.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: query.isEmpty
                    ? Center(
                        child: Text(
                          loading
                              ? 'Loading members…'
                              : 'Type a name for instant suggestions.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final profile = results[index];
                          final meta = [
                            if (profile.age > 0) '${profile.age}',
                            if (profile.city.trim().isNotEmpty)
                              profile.city.trim(),
                          ].join(' · ');
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: ProfileAvatar(
                              name: profile.displayName,
                              url: profile.primaryPhotoUrl,
                              size: 44,
                            ),
                            title: Text(profile.displayName),
                            subtitle: meta.isEmpty ? null : Text(meta),
                            trailing: IconButton(
                              tooltip: 'Message',
                              onPressed: () => openChatWithMember(
                                ref,
                                profile,
                                tryLikeBack: true,
                              ),
                              icon: const Icon(Icons.chat_bubble_rounded),
                            ),
                            onTap: () => _openProfile(profile),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _saveDiscoveryPreferences(
  WidgetRef ref,
  DatingPreferences preferences,
) async {
  await ref.read(profileRepositoryProvider).updatePreferences(preferences);
  ref.read(discoveryFilterProvider.notifier).apply(
    DiscoveryFilter(
      minAge: preferences.minAge,
      maxAge: preferences.maxAge,
      maxDistanceKm: preferences.maxDistanceKm,
    ),
  );
  ref
    ..invalidate(myProfileViewModelProvider)
    ..invalidate(discoveryViewModelProvider);
}

class DiscoveryAgeSheet extends ConsumerStatefulWidget {
  const DiscoveryAgeSheet({super.key, required this.preferences});

  final DatingPreferences preferences;

  static Future<void> show(BuildContext context, DatingPreferences preferences) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DiscoveryAgeSheet(preferences: preferences),
    );
  }

  @override
  ConsumerState<DiscoveryAgeSheet> createState() => _DiscoveryAgeSheetState();
}

class _DiscoveryAgeSheetState extends ConsumerState<DiscoveryAgeSheet> {
  late final TextEditingController _min;
  late final TextEditingController _max;
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _min = TextEditingController(text: '${widget.preferences.minAge}');
    _max = TextEditingController(text: '${widget.preferences.maxAge}');
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final minAge = int.tryParse(_min.text.trim());
    final maxAge = int.tryParse(_max.text.trim());
    if (minAge == null || maxAge == null || minAge < 18 || maxAge > 99) {
      setState(() => _error = 'Enter ages between 18 and 99.');
      return;
    }
    if (minAge > maxAge) {
      setState(() => _error = 'Minimum age cannot be greater than maximum.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _saveDiscoveryPreferences(
        ref,
        DatingPreferences(
          minAge: minAge,
          maxAge: maxAge,
          maxDistanceKm: widget.preferences.maxDistanceKm,
          showMe: widget.preferences.showMe,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg + bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHeader('Age'),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: const InputDecoration(labelText: 'Min age'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: const InputDecoration(labelText: 'Max age'),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class DiscoveryDistanceSheet extends ConsumerStatefulWidget {
  const DiscoveryDistanceSheet({super.key, required this.preferences});

  final DatingPreferences preferences;

  static Future<void> show(BuildContext context, DatingPreferences preferences) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DiscoveryDistanceSheet(preferences: preferences),
    );
  }

  @override
  ConsumerState<DiscoveryDistanceSheet> createState() =>
      _DiscoveryDistanceSheetState();
}

class _DiscoveryDistanceSheetState
    extends ConsumerState<DiscoveryDistanceSheet> {
  late double _distance;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _distance = widget.preferences.maxDistanceKm
        .clamp(1, 160)
        .toDouble();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _saveDiscoveryPreferences(
        ref,
        DatingPreferences(
          minAge: widget.preferences.minAge,
          maxAge: widget.preferences.maxAge,
          maxDistanceKm: _distance.round(),
          showMe: widget.preferences.showMe,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHeader('Maximum distance'),
          const SizedBox(height: AppSpacing.md),
          Text('Distance ${_distance.round()} km'),
          Slider(
            value: _distance,
            min: 1,
            max: 160,
            divisions: 159,
            label: '${_distance.round()} km',
            onChanged: (value) => setState(() => _distance = value),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class DiscoveryInterestSheet extends ConsumerStatefulWidget {
  const DiscoveryInterestSheet({super.key, required this.preferences});

  final DatingPreferences preferences;

  static Future<void> show(BuildContext context, DatingPreferences preferences) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DiscoveryInterestSheet(preferences: preferences),
    );
  }

  @override
  ConsumerState<DiscoveryInterestSheet> createState() =>
      _DiscoveryInterestSheetState();
}

class _DiscoveryInterestSheetState
    extends ConsumerState<DiscoveryInterestSheet> {
  late ShowMe _showMe;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _showMe = widget.preferences.showMe;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _saveDiscoveryPreferences(
        ref,
        DatingPreferences(
          minAge: widget.preferences.minAge,
          maxAge: widget.preferences.maxAge,
          maxDistanceKm: widget.preferences.maxDistanceKm,
          showMe: _showMe,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHeader('Interested in'),
          const SizedBox(height: AppSpacing.md),
          SegmentedButton<ShowMe>(
            segments: const [
              ButtonSegment(value: ShowMe.women, label: Text('Women')),
              ButtonSegment(value: ShowMe.men, label: Text('Men')),
              ButtonSegment(value: ShowMe.everyone, label: Text('Everyone')),
            ],
            selected: {_showMe},
            onSelectionChanged: (value) =>
                setState(() => _showMe = value.first),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class ProfileCompletionSheet extends StatelessWidget {
  const ProfileCompletionSheet({super.key, required this.me});

  final MyProfile me;

  static Future<void> show(BuildContext context, MyProfile me) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProfileCompletionSheet(me: me),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = ProfileCompletion.items(me);
    final percent = ProfileCompletion.percent(me);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeader('Profile complete — $percent%'),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final item in items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                item.done ? Icons.check_circle : Icons.error_outline,
                color: item.done
                    ? const Color(0xFF2E7D32)
                    : theme.colorScheme.error,
              ),
              title: Text(
                item.label,
                style: TextStyle(
                  color: item.done ? null : theme.colorScheme.error,
                  fontWeight: item.done ? FontWeight.w500 : FontWeight.w700,
                ),
              ),
              trailing: Text(
                item.done ? 'Completed' : 'Pending',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: item.done
                      ? const Color(0xFF2E7D32)
                      : theme.colorScheme.error,
                ),
              ),
              onTap: item.done
                  ? null
                  : () {
                      Navigator.pop(context);
                      EditProfileSheet.show(context, me.profile);
                    },
            ),
        ],
      ),
    );
  }
}

class EditProfileSheet extends ConsumerStatefulWidget {
  const EditProfileSheet({super.key, required this.profile});

  final UserProfile profile;

  static Future<void> show(BuildContext context, UserProfile profile) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EditProfileSheet(profile: profile),
    );
  }

  @override
  ConsumerState<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<EditProfileSheet> {
  late final TextEditingController _name;
  late final TextEditingController _bio;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile.displayName);
    _bio = TextEditingController(text: widget.profile.bio);
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).updateMyProfile(
        ProfileUpdate(displayName: _name.text.trim(), bio: _bio.text.trim()),
      );
      ref.invalidate(myProfileViewModelProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg + bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHeader('Edit profile'),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _bio,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'About me'),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class LikesSheet extends ConsumerStatefulWidget {
  const LikesSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const LikesSheet(),
    );
  }

  @override
  ConsumerState<LikesSheet> createState() => _LikesSheetState();
}

class _LikesSheetState extends ConsumerState<LikesSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late Future<List<LikedPerson>> _received;
  late Future<List<LikedPerson>> _sent;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final platform = ref.read(platformRepositoryProvider);
    _received = platform.likesReceived();
    _sent = platform.likesSent();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Widget _list(
    ScrollController controller,
    Future<List<LikedPerson>> future, {
    required bool received,
  }) {
    return FutureBuilder<List<LikedPerson>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final count = error is Failure
              ? error.details
                    .map((detail) => detail.reason)
                    .where((reason) => reason.startsWith('COUNT_'))
                    .map((reason) => reason.substring('COUNT_'.length))
                    .firstOrNull
              : null;
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  count == null
                      ? (received ? 'Likes' : 'Sent')
                      : '$count ${count == '1' ? 'person likes' : 'people like'} you',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  error is Failure
                      ? (received
                            ? 'Premium shows who liked you. Open Settings to subscribe.'
                            : error.message)
                      : 'Could not load likes.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        final people = snapshot.data ?? const <LikedPerson>[];
        if (people.isEmpty) {
          return Center(
            child: Text(received ? 'No likes yet.' : 'No sent likes yet.'),
          );
        }
        if (received) {
          for (final person in people) {
            unawaited(
              ref
                  .read(messageRequestsProvider.notifier)
                  .upsertIncomingFromLike(person.user),
            );
          }
        }
        return ListView.builder(
          controller: controller,
          itemCount: people.length,
          itemBuilder: (context, index) {
            final person = people[index];
            final user = person.user;
            final meta = [
              if (user.age > 0) '${user.age}',
              if (user.city.trim().isNotEmpty) user.city.trim(),
              person.action,
            ].join(' · ');
            return ListTile(
              leading: ProfileAvatar(
                name: user.displayName,
                url: user.primaryPhotoUrl,
                size: 48,
              ),
              title: Text(user.displayName),
              subtitle: Text(meta),
              trailing: IconButton(
                tooltip: received ? 'Accept & message' : 'Message request',
                onPressed: () => openChatWithMember(
                  ref,
                  user,
                  tryLikeBack: received,
                ),
                icon: const Icon(Icons.chat_bubble_rounded),
              ),
              onTap: () async {
                await ProfileDetailsSheet.show(
                  context,
                  user,
                  onMessage: () => openChatWithMember(
                    ref,
                    user,
                    tryLikeBack: received,
                  ),
                  onBlock: () => blockMember(
                    context,
                    ref,
                    user.id,
                    user.displayName,
                  ),
                  onReport: () =>
                      reportMember(context, ref, userId: user.id),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (context, controller) => Column(
        children: [
          const SizedBox(height: AppSpacing.sm),
          Text('Likes', style: Theme.of(context).textTheme.titleLarge),
          TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'Received'),
              Tab(text: 'Sent'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _list(controller, _received, received: true),
                _list(controller, _sent, received: false),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LoginActivitySheet extends ConsumerStatefulWidget {
  const LoginActivitySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const LoginActivitySheet(),
    );
  }

  @override
  ConsumerState<LoginActivitySheet> createState() => _LoginActivitySheetState();
}

class _LoginActivitySheetState extends ConsumerState<LoginActivitySheet> {
  late final Future<List<LoginActivity>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(profileRepositoryProvider).loginActivity();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      builder: (context, controller) => FutureBuilder<List<LoginActivity>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                snapshot.error is Failure
                    ? (snapshot.error! as Failure).message
                    : 'Could not load login activity.',
              ),
            );
          }
          final items = snapshot.data ?? const <LoginActivity>[];
          if (items.isEmpty) {
            return const Center(child: Text('No login activity yet.'));
          }
          return ListView.builder(
            controller: controller,
            itemCount: items.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: _SheetHeader('Login activity'),
                );
              }
              final item = items[index - 1];
              return ListTile(
                title: Text(item.platform ?? 'Device'),
                subtitle: Text(
                  [
                    item.at.toLocal().toString(),
                    if (item.city != null) item.city!,
                    if (item.ip != null) item.ip!,
                  ].join(' · '),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class HelpSheet extends ConsumerStatefulWidget {
  const HelpSheet({super.key, this.openTicketId});

  final String? openTicketId;

  static Future<void> show(BuildContext context, {String? openTicketId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => HelpSheet(openTicketId: openTicketId),
    );
  }

  @override
  ConsumerState<HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends ConsumerState<HelpSheet> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  var _category = 'ACCOUNT';
  var _sending = false;
  late final Future<List<FaqItem>> _faqs;
  List<SupportTicketSummary> _tickets = const [];
  var _ticketsLoading = true;

  @override
  void initState() {
    super.initState();
    _faqs = ref.read(platformRepositoryProvider).faqs();
    _loadTickets();
    final openId = widget.openTicketId;
    if (openId != null && openId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openTicket(openId);
      });
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    setState(() => _ticketsLoading = true);
    try {
      final tickets = await ref.read(platformRepositoryProvider).supportTickets();
      if (!mounted) return;
      setState(() {
        _tickets = tickets;
        _ticketsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _ticketsLoading = false);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final ticket = await ref.read(platformRepositoryProvider).createTicket(
        category: _category,
        subject: _subject.text,
        message: _message.text,
      );
      if (!mounted) return;
      _subject.clear();
      _message.clear();
      showTopSnackBar(context, 'Ticket ${ticket.id} sent');
      await _loadTickets();
      if (mounted) await _openTicket(ticket.id);
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openTicket(String ticketId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TicketDetailSheet(ticketId: ticketId),
    );
    if (mounted) await _loadTickets();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const _SheetHeader('Help'),
          FutureBuilder(
            future: _faqs,
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <FaqItem>[];
              return Column(
                children: [
                  for (final faq in items)
                    ListTile(
                      title: Text(faq.question),
                      subtitle: Text(faq.answer),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text('My tickets', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (_ticketsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tickets.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.md),
              child: Text('No support tickets yet.'),
            )
          else
            for (final ticket in _tickets)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ticket.subject),
                subtitle: Text(
                  [
                    ticket.status,
                    if (ticket.lastMessagePreview != null &&
                        ticket.lastMessagePreview!.trim().isNotEmpty)
                      ticket.lastMessagePreview!,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text('${ticket.messageCount}'),
                onTap: () => _openTicket(ticket.id),
              ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Contact support',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<String>(
            initialValue: _category,
            items: const [
              DropdownMenuItem(value: 'ACCOUNT', child: Text('Account')),
              DropdownMenuItem(value: 'BILLING', child: Text('Billing')),
              DropdownMenuItem(value: 'SAFETY', child: Text('Safety')),
              DropdownMenuItem(value: 'BUG', child: Text('Bug')),
              DropdownMenuItem(value: 'OTHER', child: Text('Other')),
            ],
            onChanged: (value) =>
                setState(() => _category = value ?? _category),
          ),
          TextField(
            controller: _subject,
            decoration: const InputDecoration(labelText: 'Subject'),
          ),
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(_sending ? 'Sending…' : 'Send'),
          ),
        ],
      ),
    );
  }
}

class _TicketDetailSheet extends ConsumerStatefulWidget {
  const _TicketDetailSheet({required this.ticketId});

  final String ticketId;

  @override
  ConsumerState<_TicketDetailSheet> createState() => _TicketDetailSheetState();
}

class _TicketDetailSheetState extends ConsumerState<_TicketDetailSheet> {
  final _reply = TextEditingController();
  SupportTicket? _ticket;
  Object? _error;
  var _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ticket = await ref
          .read(platformRepositoryProvider)
          .supportTicket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _ticket = ticket;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _sendReply() async {
    final body = _reply.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final ticket = await ref
          .read(platformRepositoryProvider)
          .replyToTicket(ticketId: widget.ticketId, body: body);
      if (!mounted) return;
      _reply.clear();
      setState(() => _ticket = ticket);
      showTopSnackBar(context, 'Reply sent');
    } catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (context, controller) {
        if (_error != null) {
          return ListView(
            controller: controller,
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const _SheetHeader('Ticket'),
              Text(
                _error is Failure
                    ? (_error! as Failure).message
                    : 'Could not load ticket',
              ),
            ],
          );
        }
        if (ticket == null) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _SheetHeader('Ticket'),
                SizedBox(height: AppSpacing.lg),
                Center(child: CircularProgressIndicator()),
              ],
            ),
          );
        }
        return ListView(
          controller: controller,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _SheetHeader(ticket.subject),
            Text(
              '${ticket.status} · ${ticket.category}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final message in ticket.messages)
              Align(
                alignment: message.isMine
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.82,
                  ),
                  decoration: BoxDecoration(
                    color: message.isMine
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.isMine ? 'You' : 'Support',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(message.body),
                    ],
                  ),
                ),
              ),
            if (!ticket.isClosed) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _reply,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Reply'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: _sending ? null : _sendReply,
                child: Text(_sending ? 'Sending…' : 'Send reply'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class NotificationSettingsSheet extends ConsumerStatefulWidget {
  const NotificationSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const NotificationSettingsSheet(),
    );
  }

  @override
  ConsumerState<NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState
    extends ConsumerState<NotificationSettingsSheet> {
  NotificationPreferences? _prefs;
  List<InboxNotification> _inbox = const [];
  var _unread = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final platform = ref.read(platformRepositoryProvider);
      await platform.registerDevice();
      final prefs = await platform.notificationPreferences();
      final inbox = await platform.notifications();
      var unread = 0;
      try {
        unread = await platform.unreadNotificationCount();
      } catch (_) {
        unread = inbox.where((item) => !item.isRead).length;
      }
      if (mounted) {
        setState(() {
          _prefs = prefs;
          _inbox = inbox;
          _unread = unread;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _toggle(NotificationPreferences next) async {
    setState(() => _prefs = next);
    try {
      await ref
          .read(platformRepositoryProvider)
          .updateNotificationPreferences(next);
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await ref.read(platformRepositoryProvider).markAllNotificationsRead();
      await _load();
      if (mounted) showTopSnackBar(context, 'All notifications marked read');
    } catch (error) {
      if (mounted) showFailure(context, error);
    }
  }

  Future<void> _openInboxItem(InboxNotification item) async {
    try {
      if (!item.isRead) {
        await ref
            .read(platformRepositoryProvider)
            .markNotificationRead(item.id);
      }
    } catch (_) {}
    if (!mounted) return;

    final conversationId = item.conversationId;
    final destination = item.destination;
    final ticketId = item.ticketId;

    if (conversationId != null && conversationId.isNotEmpty) {
      Navigator.pop(context);
      ref.read(routerProvider).go(RoutePaths.conversation(conversationId));
      return;
    }
    if (destination == 'matches_received' || item.type == 'NEW_LIKE') {
      Navigator.pop(context);
      await LikesSheet.show(context);
      return;
    }
    if (destination == 'profile_verify' || item.type == 'VERIFICATION_RESULT') {
      Navigator.pop(context);
      ref.read(routerProvider).go(RoutePaths.me);
      return;
    }
    if ((ticketId != null && ticketId.isNotEmpty) ||
        item.kind == 'SUPPORT_REPLY') {
      Navigator.pop(context);
      await HelpSheet.show(context, openTicketId: ticketId);
      return;
    }
    if (item.type == 'NEW_MATCH') {
      Navigator.pop(context);
      ref.read(routerProvider).go(RoutePaths.matches);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (_error != null || prefs == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const _SheetHeader('Notifications'),
          const SizedBox(height: AppSpacing.lg),
          if (_error != null)
            Text(
              _error is Failure
                  ? (_error! as Failure).message
                  : 'Could not load',
            )
          else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const _SheetHeader('Notifications'),
        SwitchListTile(
          title: const Text('New matches'),
          value: prefs.newMatches,
          onChanged: (value) => _toggle(prefs.copyWith(newMatches: value)),
        ),
        SwitchListTile(
          title: const Text('Messages'),
          value: prefs.messages,
          onChanged: (value) => _toggle(prefs.copyWith(messages: value)),
        ),
        SwitchListTile(
          title: const Text('Likes'),
          value: prefs.likes,
          onChanged: (value) => _toggle(prefs.copyWith(likes: value)),
        ),
        SwitchListTile(
          title: const Text('Promotions'),
          value: prefs.promotions,
          onChanged: (value) => _toggle(prefs.copyWith(promotions: value)),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: Text(
                _unread > 0 ? 'Inbox ($_unread unread)' : 'Inbox',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (_unread > 0)
              TextButton(
                onPressed: _markAllRead,
                child: const Text('Mark all read'),
              ),
          ],
        ),
        if (_inbox.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text('No notifications yet.'),
          )
        else
          for (final item in _inbox)
            ListTile(
              title: Text(
                item.title.trim().isEmpty ? item.type : item.title,
              ),
              subtitle: Text(
                item.body.trim().isEmpty
                    ? (item.data['preview'] ?? 'Tap to open')
                    : item.body,
              ),
              trailing: item.isRead ? null : const Text('New'),
              onTap: () => _openInboxItem(item),
            ),
      ],
    );
  }
}

class SafetyCenterSheet extends StatelessWidget {
  const SafetyCenterSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const SafetyCenterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHeader('Safety Center'),
          Text(
            'Share only what feels right. Take your time. Stay in control with '
            'block and report tools whenever you need them.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _SafetyTip(
            icon: Icons.verified_user_outlined,
            title: 'Meet at your own pace',
            body: 'Keep early chats on Dating Cloud. Never share OTPs, bank '
                'details, or sensitive documents.',
          ),
          _SafetyTip(
            icon: Icons.visibility_off_outlined,
            title: 'Protect your privacy',
            body: 'Choose what appears on your profile. You can update photos, '
                'bio, and preferences anytime.',
          ),
          _SafetyTip(
            icon: Icons.report_outlined,
            title: 'Block and report',
            body: 'If someone makes you uncomfortable, block them and send a '
                'report from their profile or chat.',
          ),
          const SizedBox(height: AppSpacing.md),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.block),
            title: const Text('Blocked people'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(context);
              BlockedSheet.show(context);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.help_outline),
            title: const Text('Help & FAQs'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(context);
              HelpSheet.show(context);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.policy_outlined),
            title: const Text('Privacy policy'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(context);
              // ignore: use_build_context_synchronously
              GoRouter.of(context).push(RoutePaths.privacy);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _SafetyTip extends StatelessWidget {
  const _SafetyTip({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BlockedSheet extends ConsumerStatefulWidget {
  const BlockedSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => const BlockedSheet(),
    );
  }

  @override
  ConsumerState<BlockedSheet> createState() => _BlockedSheetState();
}

class _BlockedSheetState extends ConsumerState<BlockedSheet> {
  late Future<List<BlockedMember>> _blocks;

  @override
  void initState() {
    super.initState();
    _blocks = ref.read(platformRepositoryProvider).blocks();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _blocks,
      builder: (context, snapshot) {
        final people = snapshot.data ?? const <BlockedMember>[];
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _SheetHeader('Blocked people'),
                SizedBox(height: AppSpacing.lg),
                Center(child: CircularProgressIndicator()),
              ],
            ),
          );
        }
        if (people.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeader('Blocked people'),
                SizedBox(height: AppSpacing.lg),
                Center(child: Text('You have not blocked anyone.')),
              ],
            ),
          );
        }
        return ListView(
          children: [
            const _SheetHeader('Blocked people'),
            for (final person in people)
              ListTile(
                title: Text(person.displayName),
                trailing: TextButton(
                  onPressed: () async {
                    await ref
                        .read(platformRepositoryProvider)
                        .unblockUser(person.id);
                    ref.invalidate(discoveryViewModelProvider);
                    if (mounted) {
                      setState(() {
                        _blocks = ref.read(platformRepositoryProvider).blocks();
                      });
                    }
                  },
                  child: const Text('Unblock'),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
  // Capture before async gaps — Me / sheet may dispose after logout.
  final platform = ref.read(platformRepositoryProvider);
  final session = ref.read(sessionViewModelProvider.notifier);

  final reasonController = TextEditingController();
  final feedbackController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (dialogContext) {
      var canDelete = false;
      void refreshCanDelete(VoidCallback setLocal) {
        final ready =
            reasonController.text.trim().isNotEmpty ||
            feedbackController.text.trim().isNotEmpty;
        if (ready != canDelete) {
          canDelete = ready;
          setLocal();
        }
      }

      return StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Delete account?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Your profile is hidden now and permanently deleted after 14 days. '
                  'Signing in again during that period cancels the deletion.',
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: reasonController,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    hintText: 'Why are you leaving?',
                  ),
                  onChanged: (_) => refreshCanDelete(() => setLocal(() {})),
                ),
                TextField(
                  controller: feedbackController,
                  maxLength: 1000,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Feedback',
                    hintText: 'Optional details — reason or feedback is enough',
                  ),
                  onChanged: (_) => refreshCanDelete(() => setLocal(() {})),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: canDelete
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Delete account'),
            ),
          ],
        ),
      );
    },
  );
  final reason = reasonController.text;
  final feedback = feedbackController.text;
  reasonController.dispose();
  feedbackController.dispose();
  if (confirmed != true) return;

  try {
    final schedule = await platform.requestDeletion(
      reason: reason,
      feedback: feedback,
    );

    final local = schedule.scheduledFor.toLocal();
    final dateLabel =
        '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final subscriptionNote = schedule.activeStoreSubscription
        ? '\n\nYou still have an active App Store / Play Store subscription. '
            'Cancel it in the store, or it will keep renewing.'
        : '';
    final message =
        'Your account is scheduled for deletion on $dateLabel '
        '(14-day grace period).$subscriptionNote\n\n'
        'If you sign in again before that date, deletion is cancelled automatically.';

    // Clear session only after confirm dialog is fully gone. Showing the
    // success dialog on the signed-in tree, then tearing it down, trips
    // InheritedWidget "dependents.isEmpty" asserts.
    await session.clearLocalSession();
    await Future<void>.delayed(Duration.zero);
    await WidgetsBinding.instance.endOfFrame;

    final rootContext = rootNavigatorKey.currentContext;
    if (rootContext != null && rootContext.mounted) {
      await showDialog<void>(
        context: rootContext,
        useRootNavigator: true,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Account deletion scheduled'),
          content: Text(message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  } catch (error) {
    final rootContext = rootNavigatorKey.currentContext;
    if (rootContext != null && rootContext.mounted) {
      showFailure(rootContext, error);
    } else if (context.mounted) {
      showFailure(context, error);
    }
  }
}

Future<void> signOutEverywhere(WidgetRef ref) async {
  await ref.read(sessionViewModelProvider.notifier).signOut(allDevices: true);
}

Future<void> addProfilePhoto(BuildContext context, WidgetRef ref) async {
  try {
    final previous = ref.read(myProfileViewModelProvider).value;
    final image = await ref.read(photoPickerProvider).pickFromGallery();
    if (image == null) return;
    final uploaded = await ref.read(onboardingRepositoryProvider).uploadPhoto(image);
    await ref.read(profileRepositoryProvider).addPhoto(uploaded.mediaId);
    await evictProfilePhoto(previous?.profile.primaryPhotoUrl);
    for (final url in previous?.profile.photoUrls ?? const <String>[]) {
      await evictProfilePhoto(url);
    }
    ref
      ..invalidate(myProfileViewModelProvider)
      ..invalidate(discoveryViewModelProvider);
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}

/// Replace only the primary/avatar photo — does not grow "My photos".
Future<void> changeProfilePhoto(BuildContext context, WidgetRef ref) async {
  try {
    final previous = ref.read(myProfileViewModelProvider).value;
    final image = await ref.read(photoPickerProvider).pickFromGallery();
    if (image == null) return;
    final uploaded = await ref
        .read(onboardingRepositoryProvider)
        .uploadPhoto(image);
    final profileRepo = ref.read(profileRepositoryProvider);
    final ids = previous?.profile.photoIds ?? const <String>[];
    final oldPrimary = ids.isEmpty ? null : ids.first;

    if (oldPrimary == null) {
      await profileRepo.addPhoto(uploaded.mediaId);
    } else if (ids.length >= 6) {
      // Full gallery: free the primary slot, then put the new photo first.
      await profileRepo.removePhoto(oldPrimary);
      final updated = await profileRepo.addPhoto(uploaded.mediaId);
      final newId = updated.profile.photoIds.last;
      final ordered = [
        newId,
        for (final id in updated.profile.photoIds)
          if (id != newId) id,
      ];
      await profileRepo.reorderPhotos(ordered);
    } else {
      // Add briefly, move to primary, then drop the old primary → same count.
      final updated = await profileRepo.addPhoto(uploaded.mediaId);
      final newId = updated.profile.photoIds.last;
      await profileRepo.reorderPhotos([
        newId,
        for (final id in updated.profile.photoIds)
          if (id != newId) id,
      ]);
      await profileRepo.removePhoto(oldPrimary);
    }

    await evictProfilePhoto(previous?.profile.primaryPhotoUrl);
    for (final url in previous?.profile.photoUrls ?? const <String>[]) {
      await evictProfilePhoto(url);
    }
    ref
      ..invalidate(myProfileViewModelProvider)
      ..invalidate(discoveryViewModelProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated.')),
      );
    }
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}

Future<void> removeProfilePhoto(
  BuildContext context,
  WidgetRef ref,
  String photoId,
) async {
  try {
    final previous = ref.read(myProfileViewModelProvider).value;
    await ref.read(profileRepositoryProvider).removePhoto(photoId);
    await evictProfilePhoto(previous?.profile.primaryPhotoUrl);
    for (final url in previous?.profile.photoUrls ?? const <String>[]) {
      await evictProfilePhoto(url);
    }
    ref
      ..invalidate(myProfileViewModelProvider)
      ..invalidate(discoveryViewModelProvider);
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}

Future<void> submitSelfie(BuildContext context, WidgetRef ref) async {
  try {
    final image = await ref.read(photoPickerProvider).pickFromGallery();
    if (image == null) return;
    final uploaded = await ref
        .read(onboardingRepositoryProvider)
        .uploadPhoto(image, purpose: 'VERIFICATION_SELFIE');
    await ref.read(platformRepositoryProvider).submitVerification(uploaded.mediaId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selfie sent. Verification is pending.')),
      );
    }
  } catch (error) {
    if (context.mounted) showFailure(context, error);
  }
}
