import 'package:supabase_flutter/supabase_flutter.dart';

class MomentService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Please sign in to use Moments.');
    return id;
  }

  Future<List<Map<String, dynamic>>> loadPosts() async {
    final rows = await _client.from('moment_posts').select().order('created_at', ascending: false);
    if (rows.isEmpty) return <Map<String, dynamic>>[];
    final ids = rows.map((r) => r['id'] as String).toList();
    final likes = await _client.from('moment_post_likes').select('post_id,user_id').inFilter('post_id', ids);
    final comments = await _client.from('moment_post_comments').select('post_id').inFilter('post_id', ids);
    final likedIds = <String>{};
    final likeCounts = <String, int>{};
    final commentCounts = <String, int>{};
    for (final like in likes) {
      final id = like['post_id'] as String;
      likeCounts[id] = (likeCounts[id] ?? 0) + 1;
      if (like['user_id'] == _userId) likedIds.add(id);
    }
    for (final comment in comments) {
      final id = comment['post_id'] as String;
      commentCounts[id] = (commentCounts[id] ?? 0) + 1;
    }
    return Future.wait(rows.map((row) async {
      final id = row['id'] as String;
      String? audioUrl;\n      String? videoUrl;
      final audioPath = row['audio_path'] as String?;
      if (audioPath != null && audioPath.isNotEmpty) {
        try {
          audioUrl = await _client.storage.from('recordings').createSignedUrl(audioPath, 3600);
        } catch (_) {}
      }
      final videoPath = row['video_path'] as String?;\n      if (videoPath != null && videoPath.isNotEmpty) {\n        try { videoUrl = await _client.storage.from('recordings').createSignedUrl(videoPath, 3600); } catch (_) {}\n      }\n      return <String, dynamic>{
        ...row,
        'audio_url': audioUrl,\n        'video_url': videoUrl,
        'likes_count': likeCounts[id] ?? 0,
        'comments_count': commentCounts[id] ?? 0,
        'liked_by_me': likedIds.contains(id),
      };
    }));
  }

  Future<Set<String>> loadFollowingIds() async {
    final rows = await _client.from('singer_follows').select('following_id').eq('follower_id', _userId);
    return rows.map((r) => r['following_id'] as String).toSet();
  }

  Future<void> toggleFollow(String targetUserId, bool currentlyFollowing) async {
    if (targetUserId == _userId) return;
    if (currentlyFollowing) {
      await _client.from('singer_follows').delete().eq('follower_id', _userId).eq('following_id', targetUserId);
    } else {
      await _client.from('singer_follows').insert({'follower_id': _userId, 'following_id': targetUserId});
    }
  }

  Future<void> createPost(String caption, String authorName) async {
    final clean = caption.trim();
    if (clean.isEmpty || clean.length > 500) {
      throw const FormatException('Moment caption must be 1–500 characters.');
    }
    await _client.from('moment_posts').insert({
      'user_id': _userId,
      'author_name': authorName.trim().isEmpty ? 'Singer' : authorName.trim(),
      'caption': clean,
    });
  }

  Future<void> toggleLike(String postId, bool currentlyLiked) async {
    if (currentlyLiked) {
      await _client.from('moment_post_likes').delete()
          .eq('post_id', postId).eq('user_id', _userId);
    } else {
      await _client.from('moment_post_likes').insert({
        'post_id': postId,
        'user_id': _userId,
      });
    }
  }

  Future<List<Map<String, dynamic>>> loadComments(String postId) async {
    final rows = await _client.from('moment_post_comments')
        .select('author_name,body,created_at')
        .eq('post_id', postId)
        .order('created_at', ascending: true);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<void> addComment(String postId, String authorName, String body) async {
    final clean = body.trim();
    if (clean.isEmpty || clean.length > 300) {
      throw const FormatException('Comment must be 1–300 characters.');
    }
    await _client.from('moment_post_comments').insert({
      'post_id': postId,
      'user_id': _userId,
      'author_name': authorName.trim().isEmpty ? 'Singer' : authorName.trim(),
      'body': clean,
    });
  }
}
