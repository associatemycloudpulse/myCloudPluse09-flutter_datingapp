import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/app_router.dart';
import '../../../app/router/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/widgets/top_snack.dart';
import '../../auth/presentation/viewmodels/session_view_model.dart';
import '../../discovery/domain/entities/discovery_filter.dart';
import '../../chat/presentation/viewmodels/conversations_view_model.dart';
import '../../discovery/presentation/viewmodels/discovery_view_model.dart';
import '../../matches/presentation/viewmodels/matches_view_model.dart';
import '../../onboarding/data/services/photo_picker.dart';
import '../../platform/domain/platform_models.dart';
import '../../profile/domain/entities/login_activity.dart';
import '../../profile/domain/entities/user_profile.dart';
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
  final height = MediaQuery.sizeOf(context).height;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(left: 12, right: 12, bottom: height - 120),
        dismissDirection: DismissDirection.up,
      ),
    );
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

class DiscoverySettingsSheet extends ConsumerStatefulWidget {
  const DiscoverySettingsSheet({super.key, required this.preferences});

  final DatingPreferences preferences;

  static Future<void> show(BuildContext context, DatingPreferences preferences) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DiscoverySettingsSheet(preferences: preferences),
    );
  }

  @override
  ConsumerState<DiscoverySettingsSheet> createState() =>
      _DiscoverySettingsSheetState();
}

class _DiscoverySettingsSheetState extends ConsumerState<DiscoverySettingsSheet> {
  late RangeValues _age;
  late double _distance;
  late ShowMe _showMe;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _age = RangeValues(
      widget.preferences.minAge.toDouble(),
      widget.preferences.maxAge.toDouble(),
    );
    _distance = widget.preferences.maxDistanceKm.toDouble();
    _showMe = widget.preferences.showMe;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final preferences = DatingPreferences(
      minAge: _age.start.round(),
      maxAge: _age.end.round(),
      maxDistanceKm: _distance.round(),
      showMe: _showMe,
    );
    try {
      await ref.read(profileRepositoryProvider).updatePreferences(preferences);
      ref.read(discoveryFilterProvider.notifier).apply(DiscoveryFilter(
        minAge: preferences.minAge,
        maxAge: preferences.maxAge,
        maxDistanceKm: preferences.maxDistanceKm,
      ));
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
    final theme = Theme.of(context);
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
          const _SheetHeader('Discovery'),
          const SizedBox(height: AppSpacing.md),
          Text('Age ${_age.start.round()}–${_age.end.round()}'),
          RangeSlider(
            values: _age,
            min: 18,
            max: 99,
            divisions: 81,
            onChanged: (value) => setState(() => _age = value),
          ),
          Text('Distance ${_distance.round()} km'),
          Slider(
            value: _distance,
            min: 1,
            max: 160,
            divisions: 159,
            onChanged: (value) => setState(() => _distance = value),
          ),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ShowMe>(
            segments: const [
              ButtonSegment(value: ShowMe.women, label: Text('Women')),
              ButtonSegment(value: ShowMe.men, label: Text('Men')),
              ButtonSegment(value: ShowMe.everyone, label: Text('Everyone')),
            ],
            selected: {_showMe},
            onSelectionChanged: (value) => setState(() => _showMe = value.first),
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
        return ListView.builder(
          controller: controller,
          itemCount: people.length,
          itemBuilder: (context, index) {
            final person = people[index];
            return ListTile(
              title: Text(person.user.displayName),
              subtitle: Text(
                '${person.user.age} · ${person.user.city} · ${person.action}',
              ),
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
    builder: (dialogContext) => AlertDialog(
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
                labelText: 'Reason (optional)',
              ),
            ),
            TextField(
              controller: feedbackController,
              maxLength: 1000,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Feedback (optional)',
              ),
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
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete'),
        ),
      ],
    ),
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
    final image = await ref.read(photoPickerProvider).pickFromGallery();
    if (image == null) return;
    final uploaded = await ref.read(onboardingRepositoryProvider).uploadPhoto(image);
    await ref.read(profileRepositoryProvider).addPhoto(uploaded.mediaId);
    ref.invalidate(myProfileViewModelProvider);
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
    await ref.read(profileRepositoryProvider).removePhoto(photoId);
    ref.invalidate(myProfileViewModelProvider);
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
