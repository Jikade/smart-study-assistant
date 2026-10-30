import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'learning.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.api});
  final Api api;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}
class _NotificationsScreenState extends State<NotificationsScreen> {
  int revision = 0;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Thông báo')), body: ListView(padding: const EdgeInsets.all(20), children: [AsyncView(key: ValueKey(revision), load: () => widget.api.get('/notifications'), builder: (data) { final list = rows(data); return list.isEmpty ? const EmptyState(title: 'Bạn đã xem hết thông báo', message: 'Các cập nhật mới sẽ xuất hiện tại đây.', icon: Icons.notifications_none) : Column(children: [for (final n in list) ItemTile(title: '${n['title']}', subtitle: '${n['message']}', icon: n['is_read'] == true ? Icons.drafts_outlined : Icons.mark_email_unread_outlined, onTap: () async {
    await showDialog<void>(context: context, builder: (c) => AlertDialog(title: Text('${n['title']}'), content: SingleChildScrollView(child: Text('${n['message']}')), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Đóng'))]));
    try { await widget.api.post('/notifications/${n['id']}/read'); if (mounted) setState(() => revision++); } catch (e) { if (context.mounted) toast(context, e); }
  })]); })]));
}
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.api});
  final Api api;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}
class _CommunityScreenState extends State<CommunityScreen> {
  int revision = 0;
  final Map<int, bool> _likedByPost = {};
  final Map<int, bool> _savedByPost = {};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cộng đồng')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Heading(
              'Cùng nhau học tốt hơn',
              subtitle: 'Bộ luyện tập được cộng đồng chia sẻ.',
            ),
            AsyncView(
              key: ValueKey(revision),
              load: () => widget.api.get('/community/posts'),
              builder: (data) {
                final posts = rows(data);
                if (posts.isEmpty) {
                  return const EmptyState(
                    title: 'Chưa có bài chia sẻ',
                    message:
                        'Mở một bộ quiz hoặc flashcard để chia sẻ lên cộng đồng.',
                    icon: Icons.people_outline,
                  );
                }

                return Column(
                  children: [
                    for (final post in posts)
                      _communityPost(context, post),
                  ],
                );
              },
            ),
          ],
        ),
      );

  Widget _communityPost(BuildContext context, Json post) {
    final postId = (post['post_id'] as num).toInt();
    final liked = _likedByPost[postId] ?? (post['liked_by_me'] == true);
    final saved = _savedByPost[postId] ?? (post['saved_by_me'] == true);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.people_outline, color: brand),
            const SizedBox(height: 14),
            Text(
              '${post['title'] ?? 'Bộ luyện tập'}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (post['description'] != null) ...[
              const SizedBox(height: 8),
              Text('${post['description']}'),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionButton(
                  label: liked ? 'Đã thích' : 'Thích',
                  icon: liked ? Icons.favorite : Icons.favorite_border,
                  iconColor: liked ? Colors.redAccent : null,
                  secondary: true,
                  action: () async {
                    final result = await widget.api
                        .post('/community/posts/$postId/like');
                    if (!mounted) return;
                    final nextLiked = result['liked'] == true;
                    setState(() => _likedByPost[postId] = nextLiked);
                    toast(context, nextLiked ? 'Đã thích' : 'Đã bỏ thích');
                  },
                ),
                ActionButton(
                  label: saved ? 'Đã lưu' : 'Lưu',
                  icon: saved ? Icons.bookmark : Icons.bookmark_border,
                  iconColor: saved ? brand : null,
                  secondary: true,
                  action: () async {
                    final result = await widget.api
                        .post('/community/posts/$postId/save');
                    if (!mounted) return;
                    final nextSaved = result['saved'] == true;
                    setState(() => _savedByPost[postId] = nextSaved);
                    toast(context, nextSaved ? 'Đã lưu' : 'Đã bỏ lưu');
                  },
                ),
                ActionButton(
                  label: 'Sao chép để học',
                  icon: Icons.copy_outlined,
                  action: () async {
                    final result = await widget.api
                        .post('/community/posts/$postId/fork');
                    final deck = result['resource_type'] == 'FLASHCARD_DECK';
                    final item = await widget.api.get(deck
                        ? '/flashcards/decks/${result['resource_id']}'
                        : '/quizzes/${result['resource_id']}');
                    if (context.mounted) {
                      await open(
                        context,
                        LearningDetail(
                          api: widget.api,
                          item: Map<String, dynamic>.from(item as Map),
                          deck: deck,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
