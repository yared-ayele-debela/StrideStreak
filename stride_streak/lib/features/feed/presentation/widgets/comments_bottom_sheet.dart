import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import '../providers/feed_controller.dart';
import 'comment_tile.dart';

/// Opens [CommentsBottomSheet] with a smooth slide-up modal presentation.
Future<void> showCommentsBottomSheet(
  BuildContext context, {
  required String postId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CommentsBottomSheet(postId: postId),
  );
}

/// Draggable comments modal featuring nested replies, comment likes, optimistic
/// add/delete, and a composer pinned directly above the keyboard.
class CommentsBottomSheet extends ConsumerStatefulWidget {
  const CommentsBottomSheet({
    super.key,
    required this.postId,
  });

  final String postId;

  @override
  ConsumerState<CommentsBottomSheet> createState() =>
      _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends ConsumerState<CommentsBottomSheet> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  FeedComment? _replyingTo;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (mounted) {
        ref
            .read(feedControllerProvider.notifier)
            .loadCommentsForPost(widget.postId);
      }
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _startReply(FeedComment parent) {
    setState(() => _replyingTo = parent);
    _inputFocusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() => _replyingTo = null);
  }

  void _submitComment() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    ref.read(feedControllerProvider.notifier).addComment(
          postId: widget.postId,
          text: text,
          parentCommentId: _replyingTo?.id,
        );

    _inputController.clear();
    setState(() => _replyingTo = null);
  }

  void _deleteComment(FeedComment comment, {String? parentCommentId}) {
    final notifier = ref.read(feedControllerProvider.notifier);
    notifier.deleteComment(
      postId: widget.postId,
      commentId: comment.id,
      parentCommentId: parentCommentId,
    );

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('Comment deleted'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: context.appColors.gold,
          onPressed: () {
            notifier.restoreComment(
              postId: widget.postId,
              comment: comment,
              parentCommentId: parentCommentId,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final post = ref.watch(
      feedControllerProvider.select((s) => s.postById(widget.postId)),
    );
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    if (post == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.card + 4),
              ),
              border: Border(
                top: BorderSide(
                  color: colors.border,
                  width: AppSizes.borderWidthThick,
                ),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderLip,
                    borderRadius: AppRadius.fullBorderRadius,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.xs,
                    AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Comments (${post.totalCommentCount})',
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close comments',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(color: colors.border, height: 1),
                Expanded(
                  child: post.comments.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: AppSizes.iconXl,
                                  color: colors.textMuted,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'No comments yet',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  'Be the first to cheer on ${post.authorName}!',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          itemCount: post.comments.length,
                          itemBuilder: (context, index) {
                            final comment = post.comments[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                CommentTile(
                                  comment: comment,
                                  onToggleLike: () => ref
                                      .read(feedControllerProvider.notifier)
                                      .toggleCommentLike(
                                        postId: widget.postId,
                                        commentId: comment.id,
                                      ),
                                  onReply: () => _startReply(comment),
                                  onDelete: comment.isOwn
                                      ? () => _deleteComment(comment)
                                      : null,
                                ),
                                ...comment.replies.map(
                                  (reply) => CommentTile(
                                    comment: reply,
                                    isReply: true,
                                    onToggleLike: () => ref
                                        .read(feedControllerProvider.notifier)
                                        .toggleCommentLike(
                                          postId: widget.postId,
                                          commentId: reply.id,
                                          parentCommentId: comment.id,
                                        ),
                                    onDelete: reply.isOwn
                                        ? () => _deleteComment(
                                            reply,
                                            parentCommentId: comment.id,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                // Input composer pinned above the keyboard
                Container(
                  decoration: BoxDecoration(
                    color: colors.background,
                    border: Border(
                      top: BorderSide(
                        color: colors.border,
                        width: AppSizes.borderWidth,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.sm,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_replyingTo != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.reply_rounded,
                                    size: 16,
                                    color: colors.skyBlue,
                                  ),
                                  const SizedBox(width: AppSpacing.xxs),
                                  Expanded(
                                    child: Text(
                                      'Replying to ${_replyingTo!.authorName}',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.skyBlue,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _cancelReply,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: AppRadius.fullBorderRadius,
                                    border: Border.all(
                                      color: colors.border,
                                      width: AppSizes.borderWidth,
                                    ),
                                  ),
                                  child: TextField(
                                    controller: _inputController,
                                    focusNode: _inputFocusNode,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _submitComment(),
                                    onChanged: (_) => setState(() {}),
                                    style: textTheme.bodyLarge?.copyWith(
                                      fontSize: 15,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: _replyingTo != null
                                          ? 'Write a reply...'
                                          : 'Add a comment...',
                                      hintStyle: textTheme.bodyMedium?.copyWith(
                                        fontSize: 15,
                                      ),
                                      border: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md,
                                            vertical: AppSpacing.sm,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Semantics(
                                button: true,
                                label: 'Send comment',
                                child: IconButton.filled(
                                  tooltip: 'Send comment',
                                  onPressed:
                                      _inputController.text.trim().isEmpty
                                      ? null
                                      : _submitComment,
                                  style: IconButton.styleFrom(
                                    backgroundColor: colors.primary,
                                    disabledBackgroundColor:
                                        colors.disabledBackground,
                                    foregroundColor: colors.onBrand,
                                    disabledForegroundColor:
                                        colors.disabledForeground,
                                    minimumSize: const Size(44, 44),
                                  ),
                                  icon: const Icon(Icons.send_rounded, size: 20),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
