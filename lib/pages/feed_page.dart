import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:social_hub/services/auth_service.dart';
import 'package:social_hub/services/future_builder.dart';
import 'package:social_hub/services/stream_builder.dart';
import 'package:social_hub/services/upload_cloudinary.dart';
import 'package:social_hub/theme/theme.dart';
import 'package:social_hub/utils/firestore_helpers.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _feedStream;
  Future<DocumentSnapshot<Map<String, dynamic>>>? _currentUserFuture;
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>>
  _publicUserCache = {};
  final Set<String> _likingPostIds = {};

  @override
  void initState() {
    super.initState();
    _feedStream = _firestore
        .collection('feedPosts')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _currentUserFuture = _getPublicUser(currentUser.uid);
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getPublicUser(String uid) {
    return _publicUserCache.putIfAbsent(
      uid,
      () => _firestore.collection('users_public').doc(uid).get(),
    );
  }

  void _showCreatePostSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CreatePostSheet(
        firestore: _firestore,
        getPublicUser: _getPublicUser,
      ),
    );
  }

  void _showCommentsSheet(DocumentSnapshot<Map<String, dynamic>> postDoc) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CommentsSheet(
        postDoc: postDoc,
        firestore: _firestore,
        getPublicUser: _getPublicUser,
      ),
    );
  }

  Future<void> _deletePost(DocumentReference postRef) async {
    final commentsSnapshot = await postRef.collection('comments').get();
    final commentRefs = commentsSnapshot.docs
        .map((doc) => doc.reference)
        .toList();

    const int maxBatchOps = 499;
    for (var i = 0; i < commentRefs.length; i += maxBatchOps) {
      final batch = _firestore.batch();
      final end = (i + maxBatchOps < commentRefs.length)
          ? i + maxBatchOps
          : commentRefs.length;
      for (var j = i; j < end; j++) {
        batch.delete(commentRefs[j]);
      }
      if (end == commentRefs.length) {
        batch.delete(postRef);
      }
      await batch.commit();
    }

    if (commentRefs.isEmpty) {
      final batch = _firestore.batch()..delete(postRef);
      await batch.commit();
    }
  }

  Future<void> _toggleLike(
    DocumentSnapshot<Map<String, dynamic>> postDoc,
    DocumentReference currentUserRef,
    bool isLiked,
    int rawLikesCount,
  ) async {
    if (_likingPostIds.contains(postDoc.id)) return;
    _likingPostIds.add(postDoc.id);
    try {
      if (isLiked && rawLikesCount <= 0) {
        // Avoid sending an invalid decrement on drifted documents (would
        // either become negative or violate nextCount == prevCount - 1).
        debugPrint(
          'Skipped like decrement on drifted post ${postDoc.id} '
          '(likesCount=$rawLikesCount)',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update like count right now.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      await postDoc.reference.update({
        'likedBy': isLiked
            ? FieldValue.arrayRemove([currentUserRef])
            : FieldValue.arrayUnion([currentUserRef]),
        'likesCount': FieldValue.increment(isLiked ? -1 : 1),
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      _likingPostIds.remove(postDoc.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: AppColors.surface,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Community Feed',
          style: GoogleFonts.poppins(
            color: AppColors.textMain,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(32),
            bottomRight: Radius.circular(32),
          ),
        ),
      ),
      body: FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        loading: const Center(child: CircularProgressIndicator()),
        stream: _feedStream,
        builder: (querySnapshot) {
          final posts = querySnapshot.docs;

          return ListView(
            padding: EdgeInsets.only(
              top: 16,
              bottom:
                  MediaQuery.of(context).padding.bottom +
                  kBottomNavigationBarHeight +
                  12,
              left: 16,
              right: 16,
            ),
            physics: const BouncingScrollPhysics(),
            children: [
              GestureDetector(
                onTap: _showCreatePostSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: softShadow,
                    color: AppColors.surface,
                  ),
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      if (_currentUserFuture == null)
                        const SafeAvatar(imageUrl: null, radius: 20)
                      else
                        FirestoreFutureBuilder<
                          DocumentSnapshot<Map<String, dynamic>>
                        >(
                          width: 40,
                          height: 40,
                          radius: 20,
                          future: _currentUserFuture!,
                          empty: const SafeAvatar(imageUrl: null, radius: 20),
                          builder: (userSnapshot) {
                            final userData = userSnapshot.data();
                            return SafeAvatar(
                              imageUrl: userData?['profileURL']?.toString(),
                              radius: 20,
                              fallbackText: userData?['displayName']
                                  ?.toString(),
                            );
                          },
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.appBg,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const Text(
                            'Share an update or milestone...',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.image_outlined,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
              ...posts.map(_buildPostCard),
            ],
          );
        },
        empty: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.feed, size: 64, color: AppColors.textMuted),
              const SizedBox(height: 16),
              const Text(
                'No posts yet',
                style: TextStyle(color: AppColors.textMuted, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text(
                'Be the first to share!',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _showCreatePostSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: const Text(
                  'Create Post',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
    }
  }

  Widget _buildPostCard(DocumentSnapshot<Map<String, dynamic>> postDoc) {
    final postData = postDoc.data() ?? {};
    final userRef = postData['userID'] as DocumentReference?;
    final likedByRefs =
        (postData['likedBy'] as List<dynamic>?)
            ?.whereType<DocumentReference>()
            .toList() ??
        <DocumentReference>[];
    final rawLikesCount = asInt(postData['likesCount']);
    final likesCount = rawLikesCount < 0 ? 0 : rawLikesCount;
    final createdAt = asDateTime(postData['createdAt']);
    final currentUser = AuthService().currentUser;
    final currentUserRef = currentUser != null
        ? _firestore.collection('users').doc(currentUser.uid)
        : null;
    final isLiked =
        currentUserRef != null &&
        likedByRefs.any((ref) => ref.path == currentUserRef.path);
    final isOwner =
        currentUserRef != null &&
        userRef != null &&
        userRef.path == currentUserRef.path;
    final postImageUrl = postData['imageURL']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: softShadow,
        color: AppColors.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
            child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: userRef != null ? _getPublicUser(userRef.id) : null,
              builder: (context, snapshot) {
                final userData = snapshot.data?.data() ?? {};
                final displayName =
                    userData['displayName']?.toString() ?? 'Unknown User';
                final occupation =
                    userData['occupation']?.toString() ?? 'Volunteer';
                final profileURL = userData['profileURL']?.toString();

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        SafeAvatar(
                          imageUrl: profileURL,
                          radius: 20,
                          fallbackText: displayName,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '$occupation • ${createdAt != null ? _getTimeAgo(createdAt) : 'Unknown time'}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    PopupMenuButton<String>(
                      color: AppColors.surface,
                      icon: const Icon(
                        Icons.more_horiz,
                        color: AppColors.textMuted,
                      ),
                      onSelected: (value) async {
                        if (value == 'copy') {
                          final contentMessage =
                              postData['contentMessage']?.toString() ?? '';
                          final shareText =
                              postImageUrl == null || postImageUrl.isEmpty
                              ? contentMessage
                              : '$contentMessage\n\n$postImageUrl';

                          await Clipboard.setData(
                            ClipboardData(text: shareText),
                          );

                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Post copied to clipboard.'),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                        }

                        if (value == 'delete') {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) {
                              return AlertDialog(
                                backgroundColor: AppColors.surface,
                                title: const Text('Delete Post'),
                                content: const Text(
                                  'Are you sure you want to delete this post?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              );
                            },
                          );

                          if (confirmed != true) return;

                          try {
                            await _deletePost(postDoc.reference);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Post deleted successfully.'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error deleting post: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem<String>(
                          value: 'copy',
                          child: Text('Copy text'),
                        ),
                        if (isOwner)
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              postData['contentMessage']?.toString() ?? '',
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textMain,
              ),
            ),
          ),
          if (postImageUrl != null && postImageUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SafeNetworkImage(
                imageUrl: postImageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 12),
          const Divider(color: AppColors.gray100, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () {
                    if (currentUserRef == null) return;
                    _toggleLike(
                      postDoc,
                      currentUserRef,
                      isLiked,
                      rawLikesCount,
                    );
                  },
                  child: _buildInteractionBtn(
                    isLiked ? Icons.thumb_up_alt : Icons.thumb_up_alt_outlined,
                    '$likesCount',
                    color: isLiked ? AppColors.primary : AppColors.textMuted,
                  ),
                ),
                GestureDetector(
                  onTap: () => _showCommentsSheet(postDoc),
                  child: FirestoreStreamBuilder<QuerySnapshot>(
                    width: 18,
                    height: 18,
                    radius: 1,
                    stream: postDoc.reference
                        .collection('comments')
                        .snapshots(),
                    builder: (querySnapshot) {
                      return _buildInteractionBtn(
                        Icons.chat_bubble_outline,
                        '${querySnapshot.docs.length}',
                      );
                    },
                    empty: _buildInteractionBtn(Icons.chat_bubble_outline, '0'),
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    final contentMessage =
                        postData['contentMessage']?.toString() ?? '';
                    final shareText =
                        postImageUrl == null || postImageUrl.isEmpty
                        ? contentMessage
                        : '$contentMessage\n\n$postImageUrl';

                    await Clipboard.setData(ClipboardData(text: shareText));

                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Post copied to clipboard.'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  },
                  child: _buildInteractionBtn(Icons.share_outlined, 'Share'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractionBtn(IconData icon, String text, {Color? color}) {
    final effectiveColor = color ?? AppColors.textMuted;
    return Row(
      children: [
        Icon(icon, color: effectiveColor, size: 18),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: effectiveColor, fontSize: 14)),
      ],
    );
  }
}

class _CreatePostSheet extends StatefulWidget {
  final FirebaseFirestore firestore;
  final Future<DocumentSnapshot<Map<String, dynamic>>> Function(String uid)
  getPublicUser;

  const _CreatePostSheet({
    required this.firestore,
    required this.getPublicUser,
  });

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final TextEditingController _postController = TextEditingController();
  Future<DocumentSnapshot<Map<String, dynamic>>>? _userFuture;
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  bool _isPosting = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _userFuture = widget.getPublicUser(currentUser.uid);
    }
  }

  @override
  void dispose() {
    _postController.dispose();
    super.dispose();
  }

  Future<void> _pickAndPreviewImage() async {
    final image = await pickImage();
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedImage = image;
      _selectedImageBytes = bytes;
    });
  }

  Future<void> _submitPost() async {
    final content = _postController.text.trim();
    if (content.isEmpty && _selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a message or add an image.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final currentUser = AuthService().currentUser;
    if (currentUser == null) return;

    setState(() => _isPosting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      String? uploadedImageUrl;
      if (_selectedImage != null) {
        setState(() => _isUploadingImage = true);
        uploadedImageUrl = await uploadToCloudinary(_selectedImage!);
        if (uploadedImageUrl == null) {
          throw Exception('Image upload failed. Please try again.');
        }
      }

      if (content.isEmpty &&
          (uploadedImageUrl == null || uploadedImageUrl.isEmpty)) {
        throw Exception('Please enter a message or add an image.');
      }

      await widget.firestore.collection('feedPosts').add({
        'contentMessage': content,
        'imageURL': uploadedImageUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'userID': widget.firestore.collection('users').doc(currentUser.uid),
        'likesCount': 0,
        'likedBy': <DocumentReference>[],
      });

      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Post created successfully!'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPosting = false;
          _isUploadingImage = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Create Feed Post',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_userFuture == null)
                  const SafeAvatar(imageUrl: null, radius: 20)
                else
                  FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 40,
                    height: 40,
                    radius: 20,
                    future: _userFuture!,
                    empty: const SafeAvatar(imageUrl: null, radius: 20),
                    builder: (userSnapshot) {
                      final userData = userSnapshot.data();
                      return SafeAvatar(
                        imageUrl: userData?['profileURL']?.toString(),
                        radius: 20,
                        fallbackText: userData?['displayName']?.toString(),
                      );
                    },
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _postController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'What do you want to share?',
                      border: InputBorder.none,
                      hintStyle: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_selectedImageBytes != null)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.hardEdge,
                child: Stack(
                  children: [
                    Image.memory(
                      _selectedImageBytes!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        icon: const Icon(Icons.cancel, color: Colors.white),
                        onPressed: _isPosting
                            ? null
                            : () => setState(() {
                                _selectedImage = null;
                                _selectedImageBytes = null;
                              }),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(color: AppColors.gray100),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _isPosting ? null : _pickAndPreviewImage,
                  icon: const Icon(
                    Icons.image_outlined,
                    color: AppColors.primary,
                  ),
                  label: const Text(
                    'Add Image',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: _isPosting ? null : _submitPost,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isPosting
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _isUploadingImage ? 'Uploading...' : 'Posting...',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : const Text(
                          'Post',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> postDoc;
  final FirebaseFirestore firestore;
  final Future<DocumentSnapshot<Map<String, dynamic>>> Function(String uid)
  getPublicUser;

  const _CommentsSheet({
    required this.postDoc,
    required this.firestore,
    required this.getPublicUser,
  });

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _commentController = TextEditingController();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _commentsStream;
  Future<DocumentSnapshot<Map<String, dynamic>>>? _currentUserFuture;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _commentsStream = widget.postDoc.reference
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots();
    final currentUser = AuthService().currentUser;
    if (currentUser != null) {
      _currentUserFuture = widget.getPublicUser(currentUser.uid);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSending) return;

    final currentUser = AuthService().currentUser;
    if (currentUser == null) return;

    setState(() => _isSending = true);
    try {
      await widget.postDoc.reference.collection('comments').add({
        'commentMessage': text,
        'createdAt': FieldValue.serverTimestamp(),
        'userID': widget.firestore.collection('users').doc(currentUser.uid),
      });

      if (!mounted) return;
      _commentController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Comments',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(color: AppColors.gray100),
            Expanded(
              child:
                  FirestoreStreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    loading: const Center(child: CircularProgressIndicator()),
                    stream: _commentsStream,
                    builder: (querySnapshot) {
                      final comments = querySnapshot.docs;

                      if (comments.isEmpty) {
                        return const Center(
                          child: Text(
                            'No comments yet. Be the first!',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        );
                      }

                      return ListView(
                        physics: const BouncingScrollPhysics(),
                        children: comments.map((commentDoc) {
                          final commentData = commentDoc.data();
                          final userRef =
                              commentData['userID'] as DocumentReference?;

                          return FutureBuilder<
                            DocumentSnapshot<Map<String, dynamic>>
                          >(
                            future: userRef != null
                                ? widget.getPublicUser(userRef.id)
                                : null,
                            builder: (context, userSnapshot) {
                              final userData = userSnapshot.data?.data() ?? {};
                              final userName =
                                  userData['displayName']?.toString() ??
                                  'Unknown User';
                              final userAvatar = userData['profileURL']
                                  ?.toString();

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SafeAvatar(
                                      imageUrl: userAvatar,
                                      radius: 16,
                                      fallbackText: userName,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppColors.appBg,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              userName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                                color: AppColors.textMain,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              commentData['commentMessage']
                                                      ?.toString() ??
                                                  '',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        }).toList(),
                      );
                    },
                    empty: const Center(
                      child: Text(
                        'No comments yet',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  ),
            ),
            const Divider(color: AppColors.gray100),
            Row(
              children: [
                if (_currentUserFuture == null)
                  const SafeAvatar(imageUrl: null, radius: 18)
                else
                  FirestoreFutureBuilder<
                    DocumentSnapshot<Map<String, dynamic>>
                  >(
                    width: 36,
                    height: 36,
                    radius: 18,
                    future: _currentUserFuture!,
                    empty: const SafeAvatar(imageUrl: null, radius: 18),
                    builder: (userSnapshot) {
                      final userData = userSnapshot.data();
                      return SafeAvatar(
                        imageUrl: userData?['profileURL']?.toString(),
                        radius: 18,
                        fallbackText: userData?['displayName']?.toString(),
                      );
                    },
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.appBg,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: TextField(
                      controller: _commentController,
                      decoration: const InputDecoration(
                        hintText: 'Add a comment...',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: _isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : const Icon(Icons.send, color: AppColors.primary),
                  onPressed: _isSending ? null : _submitComment,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
