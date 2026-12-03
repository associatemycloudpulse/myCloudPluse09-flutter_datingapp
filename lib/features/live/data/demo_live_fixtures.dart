import '../domain/entities/live_stream.dart';

/// Bundled 2–3s clips (from user's UHD downloads) for demo live cards.
abstract final class DemoLiveVideos {
  static const clipA = 'assets/demo_live/clip_a.mp4';
  static const clipB = 'assets/demo_live/clip_b.mp4';
  static const clipC = 'assets/demo_live/clip_c.mp4';
  static const clipD = 'assets/demo_live/clip_d.mp4';

  static const all = <String>[clipA, clipB, clipC, clipD];

  static String at(int index) => all[index % all.length];
}

/// Demo-only fixtures used when DATA_MODE=mock (or hybrid mock for live).
abstract final class DemoLiveFixtures {
  static final streams = <LiveStreamCard>[
    LiveStreamCard(
      id: 'demo_live_1',
      hostId: 'usr_001',
      hostName: 'Aria',
      title: 'Sunday coffee chat',
      viewerCount: 1284,
      category: 'Dating',
      hostPhotoUrl: 'mock://avatar/usr_001',
      thumbnailUrl: 'mock://avatar/usr_001',
      videoUrl: DemoLiveVideos.at(0),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_2',
      hostId: 'usr_002',
      hostName: 'Noah',
      title: 'Travel stories & Q&A',
      viewerCount: 856,
      category: 'Lifestyle',
      hostPhotoUrl: 'mock://avatar/usr_002',
      thumbnailUrl: 'mock://avatar/usr_002',
      videoUrl: DemoLiveVideos.at(1),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_3',
      hostId: 'usr_003',
      hostName: 'Maya',
      title: 'Music night ✨',
      viewerCount: 2401,
      category: 'Music',
      hostPhotoUrl: 'mock://avatar/usr_003',
      thumbnailUrl: 'mock://avatar/usr_003',
      videoUrl: DemoLiveVideos.at(2),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_4',
      hostId: 'usr_004',
      hostName: 'Leo',
      title: 'Gym tips for beginners',
      viewerCount: 432,
      category: 'Fitness',
      hostPhotoUrl: 'mock://avatar/usr_004',
      thumbnailUrl: 'mock://avatar/usr_004',
      videoUrl: DemoLiveVideos.at(3),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_5',
      hostId: 'usr_005',
      hostName: 'Zara',
      title: 'Ask me anything',
      viewerCount: 1670,
      category: 'Social',
      hostPhotoUrl: 'mock://avatar/usr_005',
      thumbnailUrl: 'mock://avatar/usr_005',
      videoUrl: DemoLiveVideos.at(0),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_6',
      hostId: 'usr_006',
      hostName: 'Elena',
      title: 'Date ideas for tonight',
      viewerCount: 982,
      category: 'Dating',
      hostPhotoUrl: 'mock://avatar/usr_006',
      thumbnailUrl: 'mock://avatar/usr_006',
      videoUrl: DemoLiveVideos.at(1),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_7',
      hostId: 'usr_007',
      hostName: 'Kai',
      title: 'Cooking with me 🍝',
      viewerCount: 1543,
      category: 'Lifestyle',
      hostPhotoUrl: 'mock://avatar/usr_007',
      thumbnailUrl: 'mock://avatar/usr_007',
      videoUrl: DemoLiveVideos.at(2),
      isDemo: true,
    ),
    LiveStreamCard(
      id: 'demo_live_8',
      hostId: 'usr_008',
      hostName: 'Sofia',
      title: 'Late-night vibes',
      viewerCount: 2105,
      category: 'Social',
      hostPhotoUrl: 'mock://avatar/usr_008',
      thumbnailUrl: 'mock://avatar/usr_008',
      videoUrl: DemoLiveVideos.at(3),
      isDemo: true,
    ),
  ];

  static List<LiveComment> seedComments(String streamId) => [
    LiveComment(
      id: '${streamId}_c1',
      userId: 'usr_sam',
      userName: 'Sam',
      text: 'Hey! Just joined 👋',
      sentAt: DateTime.now().toUtc().subtract(const Duration(minutes: 2)),
    ),
    LiveComment(
      id: '${streamId}_c2',
      userId: 'usr_priya',
      userName: 'Priya',
      text: 'Love this vibe',
      sentAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
    ),
    LiveComment(
      id: '${streamId}_c3',
      userId: 'usr_jordan',
      userName: 'Jordan',
      text: 'Where are you from?',
      sentAt: DateTime.now().toUtc().subtract(const Duration(seconds: 40)),
    ),
    LiveComment(
      id: '${streamId}_c4',
      userId: 'usr_alex',
      userName: 'Alex',
      text: 'This is so fun 🔥',
      sentAt: DateTime.now().toUtc().subtract(const Duration(seconds: 18)),
    ),
    LiveComment(
      id: '${streamId}_c5',
      userId: 'usr_mia',
      userName: 'Mia',
      text: 'Sending a gift!',
      sentAt: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
    ),
  ];

  static const fakeChatLines = <(String, String)>[
    ('Riya', 'Wow the video looks great'),
    ('Dev', 'Just liked ❤️'),
    ('Anika', 'How many viewers now?'),
    ('Omar', 'This stream is fire'),
    ('Nora', 'Hi from Delhi'),
    ('Jay', 'Gift incoming'),
    ('Aisha', 'Keep going!!'),
    ('Ken', 'Sound is perfect'),
  ];
}
