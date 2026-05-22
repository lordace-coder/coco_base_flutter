/// Ready-made Flutter widgets for CocoBase.
///
/// Drop these into your widget tree and skip the boilerplate:
///
/// ```dart
/// import 'package:coco_base_flutter/widgets.dart';
/// ```
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:coco_base_flutter/coco_base_flutter.dart';

// ============================================================================
// CocobaseQuery — fetch once, rebuild on data
// ============================================================================

/// Fetches a list of documents once and rebuilds when data arrives.
///
/// ```dart
/// CocobaseQuery<Post>(
///   db: db,
///   collection: 'posts',
///   queryBuilder: QueryBuilder().orderByDesc('created_at').limit(20),
///   converter: Post.fromJson,
///   builder: (context, posts) => ListView(
///     children: posts.map((p) => PostCard(post: p)).toList(),
///   ),
/// )
/// ```
class CocobaseQuery<T> extends StatefulWidget {
  final Cocobase db;
  final String collection;
  final QueryBuilder? queryBuilder;
  final Map<String, dynamic>? filters;
  final T Function(Map<String, dynamic>)? converter;
  final Widget Function(BuildContext context, List<Document<T>> docs) builder;
  final Widget? loading;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;

  const CocobaseQuery({
    super.key,
    required this.db,
    required this.collection,
    required this.builder,
    this.queryBuilder,
    this.filters,
    this.converter,
    this.loading,
    this.errorBuilder,
  });

  @override
  State<CocobaseQuery<T>> createState() => _CocobaseQueryState<T>();
}

class _CocobaseQueryState<T> extends State<CocobaseQuery<T>> {
  late Future<List<Document<T>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<List<Document<T>>> _fetch() => widget.db.listDocuments<T>(
        widget.collection,
        queryBuilder: widget.queryBuilder,
        filters: widget.filters,
        converter: widget.converter,
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Document<T>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return widget.loading ??
              const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          final err = snap.error;
          if (widget.errorBuilder != null && err is CocobaseError) {
            return widget.errorBuilder!(context, err);
          }
          return Center(
            child: Text(
              err is CocobaseError ? err.suggestion : err.toString(),
              style: const TextStyle(color: Colors.red),
            ),
          );
        }
        return widget.builder(context, snap.data ?? []);
      },
    );
  }
}

// ============================================================================
// CocobaseLiveQuery — real-time, always up to date
// ============================================================================

/// Subscribes to a collection and rebuilds whenever data changes.
///
/// Uses [Cocobase.onSnapshot] under the hood — fires immediately with
/// current data then again on every create/update/delete.
///
/// ```dart
/// CocobaseLiveQuery<Message>(
///   db: db,
///   collection: 'messages',
///   queryBuilder: QueryBuilder().orderByDesc('created_at').limit(50),
///   converter: Message.fromJson,
///   builder: (context, messages) => MessageList(messages: messages),
/// )
/// ```
class CocobaseLiveQuery<T> extends StatefulWidget {
  final Cocobase db;
  final String collection;
  final QueryBuilder? queryBuilder;
  final Map<String, dynamic>? filters;
  final T Function(Map<String, dynamic>)? converter;
  final Widget Function(BuildContext context, List<Document<T>> docs) builder;
  final Widget? loading;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;

  const CocobaseLiveQuery({
    super.key,
    required this.db,
    required this.collection,
    required this.builder,
    this.queryBuilder,
    this.filters,
    this.converter,
    this.loading,
    this.errorBuilder,
  });

  @override
  State<CocobaseLiveQuery<T>> createState() => _CocobaseLiveQueryState<T>();
}

class _CocobaseLiveQueryState<T> extends State<CocobaseLiveQuery<T>> {
  List<Document<T>>? _docs;
  CocobaseError? _error;
  VoidCallback? _unsub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _unsub = widget.db.onSnapshot<T>(
      widget.collection,
      queryBuilder: widget.queryBuilder,
      filters: widget.filters,
      converter: widget.converter,
      onData: (docs) {
        if (mounted) setState(() { _docs = docs; _error = null; });
      },
      onError: (err) {
        if (mounted) setState(() => _error = err);
      },
    );
  }

  @override
  void dispose() {
    _unsub?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      if (widget.errorBuilder != null) {
        return widget.errorBuilder!(context, _error!);
      }
      return Center(
        child: Text(_error!.suggestion, style: const TextStyle(color: Colors.red)),
      );
    }
    if (_docs == null) {
      return widget.loading ?? const Center(child: CircularProgressIndicator());
    }
    return widget.builder(context, _docs!);
  }
}

// ============================================================================
// CocobaseDocument — fetch a single document by ID
// ============================================================================

/// Fetches and displays a single document by ID.
///
/// ```dart
/// CocobaseDocument<Post>(
///   db: db,
///   collection: 'posts',
///   docId: widget.postId,
///   converter: Post.fromJson,
///   builder: (context, post) => PostDetail(post: post),
/// )
/// ```
class CocobaseDocument<T> extends StatefulWidget {
  final Cocobase db;
  final String collection;
  final String docId;
  final T Function(Map<String, dynamic>)? converter;
  final List<String>? populate;
  final Widget Function(BuildContext context, Document<T> doc) builder;
  final Widget? loading;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;

  const CocobaseDocument({
    super.key,
    required this.db,
    required this.collection,
    required this.docId,
    required this.builder,
    this.converter,
    this.populate,
    this.loading,
    this.errorBuilder,
  });

  @override
  State<CocobaseDocument<T>> createState() => _CocobaseDocumentState<T>();
}

class _CocobaseDocumentState<T> extends State<CocobaseDocument<T>> {
  late Future<Document<T>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.db.getDocument<T>(
      widget.collection,
      widget.docId,
      populate: widget.populate,
      converter: widget.converter,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Document<T>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return widget.loading ??
              const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          final err = snap.error;
          if (widget.errorBuilder != null && err is CocobaseError) {
            return widget.errorBuilder!(context, err);
          }
          if (err is NotFoundError) {
            return const Center(child: Text('Not found'));
          }
          return Center(
            child: Text(
              err is CocobaseError ? err.suggestion : err.toString(),
              style: const TextStyle(color: Colors.red),
            ),
          );
        }
        return widget.builder(context, snap.data!);
      },
    );
  }
}

// ============================================================================
// CocobasePaginatedList — paginated list with load-more or numbered pages
// ============================================================================

/// A paginated list that loads documents page by page.
///
/// Supports two modes:
/// - **Load more** (default): appends to the list as the user scrolls
/// - **Numbered pages**: replaces the list on page change
///
/// ```dart
/// // Load more
/// CocobasePaginatedList<Post>(
///   db: db,
///   collection: 'posts',
///   pageSize: 20,
///   converter: Post.fromJson,
///   itemBuilder: (context, doc) => PostCard(post: doc),
/// )
///
/// // Numbered pages
/// CocobasePaginatedList<Post>(
///   db: db,
///   collection: 'posts',
///   mode: PaginationMode.numbered,
///   converter: Post.fromJson,
///   itemBuilder: (context, doc) => PostCard(post: doc),
/// )
/// ```
enum PaginationMode { loadMore, numbered }

class CocobasePaginatedList<T> extends StatefulWidget {
  final Cocobase db;
  final String collection;
  final QueryBuilder? queryBuilder;
  final Map<String, dynamic>? filters;
  final T Function(Map<String, dynamic>)? converter;
  final Widget Function(BuildContext context, Document<T> doc) itemBuilder;
  final int pageSize;
  final PaginationMode mode;
  final Widget? loading;
  final Widget? loadMoreButton;
  final Widget? emptyState;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;

  const CocobasePaginatedList({
    super.key,
    required this.db,
    required this.collection,
    required this.itemBuilder,
    this.queryBuilder,
    this.filters,
    this.converter,
    this.pageSize = 20,
    this.mode = PaginationMode.loadMore,
    this.loading,
    this.loadMoreButton,
    this.emptyState,
    this.errorBuilder,
  });

  @override
  State<CocobasePaginatedList<T>> createState() =>
      _CocobasePaginatedListState<T>();
}

class _CocobasePaginatedListState<T> extends State<CocobasePaginatedList<T>> {
  late Paginator<T> _pager;
  final List<Document<T>> _docs = [];
  bool _loading = true;
  bool _hasMore = true;
  CocobaseError? _error;
  int _currentPage = 0;
  bool _fetchingNext = false;

  @override
  void initState() {
    super.initState();
    _pager = widget.db.paginate<T>(
      widget.collection,
      queryBuilder: widget.queryBuilder,
      filters: widget.filters,
      converter: widget.converter,
      pageSize: widget.pageSize,
    );
    _loadFirst();
  }

  Future<void> _loadFirst() async {
    await _loadPage(0, append: false);
  }

  Future<void> _loadPage(int pageIndex, {bool append = true}) async {
    if (_fetchingNext) return;
    setState(() { _fetchingNext = true; _error = null; });
    try {
      final page = await _pager.goToPage(pageIndex);
      if (!mounted) return;
      setState(() {
        if (append) {
          _docs.addAll(page.data);
        } else {
          _docs
            ..clear()
            ..addAll(page.data);
        }
        _hasMore = page.hasMore;
        _currentPage = pageIndex;
        _loading = false;
        _fetchingNext = false;
      });
    } on CocobaseError catch (e) {
      if (!mounted) return;
      setState(() { _error = e; _loading = false; _fetchingNext = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return widget.loading ?? const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      if (widget.errorBuilder != null) return widget.errorBuilder!(context, _error!);
      return Center(
        child: Text(_error!.suggestion, style: const TextStyle(color: Colors.red)),
      );
    }

    if (_docs.isEmpty) {
      return widget.emptyState ??
          const Center(child: Text('No items found'));
    }

    if (widget.mode == PaginationMode.numbered) {
      return Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: _docs.length,
              itemBuilder: (ctx, i) => widget.itemBuilder(ctx, _docs[i]),
            ),
          ),
          _NumberedPageBar(
            currentPage: _currentPage,
            hasMore: _hasMore,
            loading: _fetchingNext,
            onPrev: _currentPage > 0
                ? () => _loadPage(_currentPage - 1, append: false)
                : null,
            onNext: _hasMore
                ? () => _loadPage(_currentPage + 1, append: false)
                : null,
          ),
        ],
      );
    }

    // Load more mode
    return ListView.builder(
      itemCount: _docs.length + (_hasMore ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == _docs.length) {
          return _fetchingNext
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              : Padding(
                  padding: const EdgeInsets.all(8),
                  child: widget.loadMoreButton ??
                      TextButton(
                        onPressed: () =>
                            _loadPage(_currentPage + 1, append: true),
                        child: const Text('Load more'),
                      ),
                );
        }
        return widget.itemBuilder(ctx, _docs[i]);
      },
    );
  }
}

class _NumberedPageBar extends StatelessWidget {
  final int currentPage;
  final bool hasMore;
  final bool loading;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const _NumberedPageBar({
    required this.currentPage,
    required this.hasMore,
    required this.loading,
    this.onPrev,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: loading ? null : onPrev,
          ),
          if (loading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Text('Page ${currentPage + 1}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: loading ? null : onNext,
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CocobaseAuthBuilder — rebuild on auth state changes
// ============================================================================

/// Rebuilds when the user's auth state changes.
///
/// The simplest way to gate UI on authentication:
///
/// ```dart
/// CocobaseAuthBuilder(
///   db: db,
///   authenticated: (context, user) => HomePage(user: user),
///   unauthenticated: (context) => LoginPage(),
///   loading: SplashScreen(),
/// )
/// ```
class CocobaseAuthBuilder extends StatefulWidget {
  final Cocobase db;
  final Widget Function(BuildContext context, AppUser? user) authenticated;
  final Widget Function(BuildContext context) unauthenticated;
  final Widget? loading;

  const CocobaseAuthBuilder({
    super.key,
    required this.db,
    required this.authenticated,
    required this.unauthenticated,
    this.loading,
  });

  @override
  State<CocobaseAuthBuilder> createState() => _CocobaseAuthBuilderState();
}

class _CocobaseAuthBuilderState extends State<CocobaseAuthBuilder> {
  bool _initializing = true;
  bool _isAuthenticated = false;
  AppUser? _user;
  VoidCallback? _unsub;

  @override
  void initState() {
    super.initState();
    _unsub = widget.db.auth.onAuthStateChange((user, token) {
      if (!mounted) return;
      setState(() {
        _isAuthenticated = token != null && token.isNotEmpty;
        _user = user;
        _initializing = false;
      });
    });
    widget.db.auth.initAuth().then((_) {
      if (mounted && _initializing) {
        setState(() => _initializing = false);
      }
    });
  }

  @override
  void dispose() {
    _unsub?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return widget.loading ?? const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_isAuthenticated) {
      return widget.authenticated(context, _user);
    }
    return widget.unauthenticated(context);
  }
}

// ============================================================================
// CocobaseErrorWidget — standard error display with retry
// ============================================================================

/// Standard error display with an optional retry button.
///
/// ```dart
/// CocobaseErrorWidget(
///   error: error,
///   onRetry: () => setState(() {}),
/// )
/// ```
class CocobaseErrorWidget extends StatelessWidget {
  final CocobaseError error;
  final VoidCallback? onRetry;
  final String? retryLabel;

  const CocobaseErrorWidget({
    super.key,
    required this.error,
    this.onRetry,
    this.retryLabel,
  });

  IconData get _icon {
    if (error is NotFoundError) return Icons.search_off;
    if (error is UnauthorizedError) return Icons.lock_outline;
    if (error is ForbiddenError) return Icons.block;
    if (error is RateLimitError) return Icons.timer_outlined;
    if (error is TimeoutError) return Icons.wifi_off;
    if (error is ServerError) return Icons.cloud_off;
    return Icons.error_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              error.suggestion,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onRetry,
                child: Text(retryLabel ?? 'Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// CocobaseInfiniteList — auto-load on scroll
// ============================================================================

/// A list that automatically loads the next page as the user scrolls
/// to the bottom. No buttons needed.
///
/// ```dart
/// CocobaseInfiniteList<Post>(
///   db: db,
///   collection: 'posts',
///   pageSize: 20,
///   converter: Post.fromJson,
///   itemBuilder: (context, doc, index) => PostCard(post: doc),
///   separatorBuilder: (context, index) => const Divider(),
/// )
/// ```
class CocobaseInfiniteList<T> extends StatefulWidget {
  final Cocobase db;
  final String collection;
  final QueryBuilder? queryBuilder;
  final Map<String, dynamic>? filters;
  final T Function(Map<String, dynamic>)? converter;
  final Widget Function(BuildContext context, Document<T> doc, int index)
      itemBuilder;
  final Widget Function(BuildContext context, int index)? separatorBuilder;
  final int pageSize;
  final Widget? loading;
  final Widget? emptyState;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;
  final ScrollController? scrollController;

  const CocobaseInfiniteList({
    super.key,
    required this.db,
    required this.collection,
    required this.itemBuilder,
    this.queryBuilder,
    this.filters,
    this.converter,
    this.separatorBuilder,
    this.pageSize = 20,
    this.loading,
    this.emptyState,
    this.errorBuilder,
    this.scrollController,
  });

  @override
  State<CocobaseInfiniteList<T>> createState() =>
      _CocobaseInfiniteListState<T>();
}

class _CocobaseInfiniteListState<T> extends State<CocobaseInfiniteList<T>> {
  late Paginator<T> _pager;
  late ScrollController _scroll;
  final List<Document<T>> _docs = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  CocobaseError? _error;

  @override
  void initState() {
    super.initState();
    _scroll = widget.scrollController ?? ScrollController();
    _scroll.addListener(_onScroll);
    _pager = widget.db.paginate<T>(
      widget.collection,
      queryBuilder: widget.queryBuilder,
      filters: widget.filters,
      converter: widget.converter,
      pageSize: widget.pageSize,
    );
    _loadNext();
  }

  void _onScroll() {
    if (_scroll.position.pixels >=
        _scroll.position.maxScrollExtent - 200) {
      _loadNext();
    }
  }

  Future<void> _loadNext() async {
    if (_loadingMore || !_hasMore) return;
    setState(() { _loadingMore = true; _error = null; });
    try {
      final page = await _pager.nextPage();
      if (!mounted) return;
      setState(() {
        _docs.addAll(page.data);
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on CocobaseError catch (e) {
      if (!mounted) return;
      setState(() { _error = e; _loading = false; _loadingMore = false; });
    }
  }

  @override
  void dispose() {
    if (widget.scrollController == null) _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return widget.loading ?? const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _docs.isEmpty) {
      if (widget.errorBuilder != null) return widget.errorBuilder!(context, _error!);
      return CocobaseErrorWidget(error: _error!, onRetry: () {
        _pager.reset();
        _loadNext();
      });
    }
    if (_docs.isEmpty) {
      return widget.emptyState ?? const Center(child: Text('No items found'));
    }

    final itemCount = _docs.length + (_loadingMore || _hasMore ? 1 : 0);

    if (widget.separatorBuilder != null) {
      return ListView.separated(
        controller: _scroll,
        itemCount: itemCount,
        separatorBuilder: widget.separatorBuilder!,
        itemBuilder: (ctx, i) {
          if (i >= _docs.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return widget.itemBuilder(ctx, _docs[i], i);
        },
      );
    }

    return ListView.builder(
      controller: _scroll,
      itemCount: itemCount,
      itemBuilder: (ctx, i) {
        if (i >= _docs.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return widget.itemBuilder(ctx, _docs[i], i);
      },
    );
  }
}

// ============================================================================
// CocobaseStreamBuilder — wrap any CocoBase Future in a typed builder
// ============================================================================

/// Generic typed async wrapper for any CocoBase call.
///
/// Useful for one-off fetches that don't fit the collection pattern.
///
/// ```dart
/// CocobaseFutureBuilder<int>(
///   future: db.countDocuments('posts'),
///   builder: (context, count) => Text('$count posts'),
/// )
/// ```
class CocobaseFutureBuilder<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(BuildContext context, T data) builder;
  final Widget? loading;
  final Widget Function(BuildContext context, CocobaseError error)? errorBuilder;

  const CocobaseFutureBuilder({
    super.key,
    required this.future,
    required this.builder,
    this.loading,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return loading ?? const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          final err = snap.error;
          if (errorBuilder != null && err is CocobaseError) {
            return errorBuilder!(context, err);
          }
          return Center(
            child: Text(
              err is CocobaseError ? err.suggestion : err.toString(),
              style: const TextStyle(color: Colors.red),
            ),
          );
        }
        return builder(context, snap.data as T);
      },
    );
  }
}

// ============================================================================
// CocobaseUserAvatar — display user avatar or fallback initials
// ============================================================================

/// Shows the user's avatar from their `data` map, or falls back to initials.
///
/// Looks for `data['avatar']`, `data['avatar_url']`, or `data['profile_image']`.
///
/// ```dart
/// CocobaseUserAvatar(user: db.auth.getUser()!, radius: 24)
/// ```
class CocobaseUserAvatar extends StatelessWidget {
  final AppUser user;
  final double radius;
  final Color? backgroundColor;
  final TextStyle? initialsStyle;

  const CocobaseUserAvatar({
    super.key,
    required this.user,
    this.radius = 20,
    this.backgroundColor,
    this.initialsStyle,
  });

  String? get _avatarUrl {
    final d = user.data;
    return d['avatar'] as String? ??
        d['avatar_url'] as String? ??
        d['profile_image'] as String?;
  }

  String get _initials {
    final name = (user.data['name'] as String?) ??
        (user.data['full_name'] as String?) ??
        (user.data['username'] as String?) ??
        user.email;
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = _avatarUrl;
    if (url != null && url.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(url),
        backgroundColor: backgroundColor ?? Theme.of(context).colorScheme.primaryContainer,
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        _initials,
        style: initialsStyle ??
            TextStyle(
              fontSize: radius * 0.7,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
      ),
    );
  }
}
