import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../core/vi.dart';
import '../widgets/common.dart';
import 'learning.dart';
import 'library.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.api});
  final Api api;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int revision = 0;

  /// Các thông báo vừa đọc, để tờ giấy đổi màu tại chỗ mà không phải tải lại.
  final Set<Object?> read = {};

  static const _icons = [
    ('BADGE|STREAK|XP|LEVEL', Icons.auto_awesome),
    ('DOC', Icons.description_outlined),
    ('QUIZ', Icons.quiz_outlined),
    ('FLASH|CARD|REVIEW', Icons.style_outlined),
    ('PLAN|STUDY|REMIND', Icons.calendar_month_outlined),
    ('EXPORT', Icons.file_download_outlined),
    ('COMMUNITY|POST', Icons.people_outline),
  ];

  bool _unread(Json n) => n['is_read'] != true && !read.contains(n['id']);

  String _group(Json n) {
    final at = DateTime.tryParse('${n['created_at']}')?.toLocal();
    final ago = at == null ? 99 : daysBetween(at, DateTime.now());
    return ago <= 0
        ? 'Hôm nay'
        : ago == 1
            ? 'Hôm qua'
            : ago < 7
                ? '7 ngày qua'
                : 'Trước đó';
  }

  Future<void> _show(Json n) async {
    final message = '${n['message'] ?? ''}'.trim();
    await showDialog<void>(
        context: context,
        builder: (dialog) {
          final c = StudyColors.of(dialog), text = Theme.of(dialog).textTheme;
          return AlertDialog(
              title: Text('${n['title']}'),
              content: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    if (message.isNotEmpty) ...[
                      Text(message),
                      const SizedBox(height: 12),
                    ],
                    Text(dateText(n['created_at'], time: true),
                        style: text.bodyMedium!.copyWith(color: c.inkSoft)),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Đóng'))
              ]);
        });
    if (!mounted || !_unread(n)) return;
    try {
      await widget.api.post('/notifications/${n['id']}/read');
      if (mounted) setState(() => read.add(n['id']));
    } catch (e) {
      if (!mounted) return;
      toast(context,
          serverMessage(e, const {404: 'Thông báo này không còn nữa.'}));
      if (e is ApiException && e.status == 404) setState(() => revision++);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
          children: [
            AsyncView(
                key: ValueKey(revision),
                load: () => widget.api.get('/notifications'),
                builder: (data) => _list(context, rows(data))),
          ]));

  Widget _list(BuildContext context, List<Json> list) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    if (list.isEmpty) {
      return const EmptyState(
          title: 'Không có thông báo',
          message:
              'Tin về tài liệu, lịch ôn và tài khoản của bạn sẽ hiện ở đây.',
          icon: Icons.notifications_none);
    }
    final unread = list.where(_unread).length;
    final groups = <String, List<Json>>{};
    for (final n in list) {
      (groups[_group(n)] ??= []).add(n);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          unread > 0
              ? 'Bạn có $unread thông báo chưa đọc.'
              : 'Bạn đã đọc hết thông báo.',
          style: text.bodyLarge!.copyWith(color: c.inkSoft)),
      for (final MapEntry(key: day, value: items) in groups.entries) ...[
        const SizedBox(height: 24),
        Text(day, style: text.headlineSmall),
        const SizedBox(height: 12),
        for (final n in items)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _note(context, n, day)),
      ],
    ]);
  }

  /// Chưa đọc là tờ note mật ong nổi trên bàn, đã đọc thì nằm phẳng.
  Widget _note(BuildContext context, Json n, String day) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final unread = _unread(n), type = '${n['type'] ?? ''}'.toUpperCase();
    final icon =
        _icons.where((e) => RegExp(e.$1).hasMatch(type)).firstOrNull?.$2 ??
            Icons.notifications_none;
    final ink = unread ? c.noteInk : c.ink,
        soft = unread ? c.noteAccent : c.inkSoft;
    final message = '${n['message'] ?? ''}'.trim();
    final full = dateText(n['created_at'], time: true);
    final when =
        day == 'Hôm nay' || day == 'Hôm qua' ? full.split(',').first : full;
    return Pressable(
        child: DecoratedBox(
            decoration: BoxDecoration(
                color: unread ? c.noteHoney : c.pageDeep,
                image: unread ? grainImage : null,
                borderRadius: StudyRadius.paper,
                boxShadow: unread ? c.paperShadow : null),
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    borderRadius: StudyRadius.paper,
                    onTap: () => _show(n),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Icon(icon, color: soft)),
                              const SizedBox(width: 14),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text('${n['title']}',
                                        style: text.titleMedium!
                                            .copyWith(color: ink)),
                                    if (message.isNotEmpty)
                                      Text(softName(message),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodyMedium!
                                              .copyWith(color: ink)),
                                    const SizedBox(height: 4),
                                    Text(unread ? '$when, chưa đọc' : when,
                                        style: text.bodyMedium!
                                            .copyWith(color: soft)),
                                  ])),
                            ]))))));
  }
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.api});
  final Api api;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  int revision = 0;

  /// Trạng thái và số lượt máy chủ trả về sau mỗi lần bấm: "like/12" → (true, 24).
  final Map<String, (bool, int)> reactions = {};

  static String _postError(Object e) => serverMessage(e, const {
        404: 'Bài chia sẻ này không còn nữa. Mở lại trang để cập nhật.',
      });

  (bool, int) _reaction(Json post, String kind) =>
      reactions['$kind/${post['post_id']}'] ??
      (
        post[kind == 'like' ? 'liked_by_me' : 'saved_by_me'] == true,
        (post['${kind}_count'] as num?)?.toInt() ?? 0
      );

  Future<void> _react(Json post, String kind) async {
    final id = (post['post_id'] as num).toInt();
    final before = _reaction(post, kind);
    final result = await widget.api.post('/community/posts/$id/$kind');
    if (!mounted) return;
    final on = result[kind == 'like' ? 'liked' : 'saved'] == true;
    final step = on == before.$1 ? 0 : (on ? 1 : -1);
    setState(() => reactions['$kind/$id'] =
        (on, (result['${kind}_count'] as num?)?.toInt() ?? before.$2 + step));
  }

  Future<void> _fork(Json post) async {
    final id = (post['post_id'] as num).toInt();
    final result = await widget.api.post('/community/posts/$id/fork');
    final deck = result['resource_type'] == 'FLASHCARD_DECK';
    final item = await widget.api.get(deck
        ? '/flashcards/decks/${result['resource_id']}'
        : '/quizzes/${result['resource_id']}');
    if (!mounted) return;
    toast(
        context,
        deck
            ? 'Đã sao chép. Bản của bạn nằm ở Luyện tập, phần Flashcard.'
            : 'Đã sao chép. Bản của bạn nằm ở Luyện tập, dưới dạng bản nháp.');
    await open(
        context,
        LearningDetail(
            api: widget.api,
            item: Map<String, dynamic>.from(item as Map),
            deck: deck));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Cộng đồng')),
      body: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
          children: [
            Text(
                'Quiz và bộ thẻ do các bạn học khác chia sẻ. Sao chép về để làm và sửa theo ý mình.',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge!
                    .copyWith(color: StudyColors.of(context).inkSoft)),
            const SizedBox(height: 28),
            AsyncView(
                key: ValueKey(revision),
                load: () => widget.api.get('/community/posts'),
                builder: (data) {
                  final posts = rows(data);
                  if (posts.isEmpty) {
                    return const EmptyState(
                        title: 'Bảng ghim còn trống',
                        message:
                            'Mở một quiz hoặc bộ thẻ của bạn để chia sẻ lên đây.',
                        icon: Icons.push_pin_outlined);
                  }
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final post in posts)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 26),
                              child: _card(context, post)),
                      ]);
                }),
          ]));

  /// Tờ giấy ghim trên bảng.
  Widget _card(BuildContext context, Json post) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    // API danh sách không trả resource_type, chỉ có quiz_id hoặc flashcard_deck_id
    final quiz = post['quiz_id'] != null, kind = quiz ? 'Quiz' : 'Bộ thẻ';
    final title = '${post['title'] ?? ''}'.trim();
    final note = '${post['description'] ?? ''}'.trim();
    final mine =
        post['owner_id'] != null && post['owner_id'] == widget.api.user?['id'];
    final owner = '${post['owner_name'] ?? ''}'.trim();
    final (liked, likes) = _reaction(post, 'like');
    final (saved, saves) = _reaction(post, 'save');
    Widget react(String kind, bool on, String off, String done, IconData icon,
            IconData full) =>
        Expanded(
            child: MergeSemantics(
                child: Semantics(
                    toggled: on,
                    child: ActionButton(
                        label: on ? done : off,
                        icon: on ? full : icon,
                        iconColor: on ? c.clay : null,
                        secondary: true,
                        errorText: _postError,
                        action: () => _react(post, kind)))));
    return Stack(clipBehavior: Clip.none, children: [
      Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(quiz ? Icons.quiz_outlined : Icons.style_outlined,
              size: 20, color: quiz ? c.link : c.sageDeep),
          const SizedBox(width: 8),
          Expanded(
              child: Text(kind,
                  style: text.titleSmall!
                      .copyWith(color: quiz ? c.link : c.sageDeep))),
          if (mine)
            DeleteButton(
                api: widget.api,
                path: '/community/posts/${post['post_id']}',
                noun: 'bài chia sẻ',
                effect:
                    'Quiz hoặc bộ thẻ vẫn còn trong thư viện của bạn và chuyển về riêng tư. Bản người khác đã sao chép không bị ảnh hưởng.',
                onDone: () => setState(() => revision++)),
        ]),
        const SizedBox(height: 8),
        Text(title.isEmpty ? '$kind không có tiêu đề' : title,
            style: text.headlineSmall),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(note, style: text.bodyLarge),
        ],
        const SizedBox(height: 8),
        Text(
            '${mine ? 'Bạn' : owner.isEmpty ? 'Thành viên Smart Study' : owner} chia sẻ ngày ${dateText(post['published_at'])}',
            style: text.bodyMedium!.copyWith(color: c.inkSoft)),
        Text('$likes lượt thích, $saves lượt lưu',
            style: text.bodyMedium!.copyWith(color: c.inkSoft)),
        const SizedBox(height: 16),
        Row(children: [
          react('like', liked, 'Thích', 'Đã thích', Icons.favorite_border,
              Icons.favorite),
          const SizedBox(width: 10),
          react('save', saved, 'Lưu', 'Đã lưu', Icons.bookmark_border,
              Icons.bookmark),
        ]),
        const SizedBox(height: 10),
        ActionButton(
            label: 'Sao chép để học',
            icon: Icons.copy_outlined,
            errorText: _postError,
            action: () => _fork(post)),
      ])),
      Positioned(
          top: -9,
          left: 0,
          right: 0,
          child: IgnorePointer(
              child: Center(
                  child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                              center: const Alignment(-.4, -.5),
                              colors: [
                                Color.lerp(quiz ? c.clay : c.sage,
                                    const Color(0xFFFFF3DC), .5)!,
                                quiz ? c.clay : c.sage
                              ]),
                          boxShadow: c.lift2))))),
    ]);
  }
}
