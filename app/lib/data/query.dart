import 'dart:async';

/// An answer fetched from the server, shared by everyone who watches the same key:
/// one request however many screens and components
/// show it, and a new one for all of them after [refresh].
///
/// A new watcher gets the last answer at once. Without [keep] the answer goes when the
/// last watcher does — the next one fetches afresh, as a screen that is opened again
/// should; with it the answer stays for the next watcher, until [refresh].
///
/// A fetch that failed is told to the watchers at once, and tried again after the wait
/// [retryAfter] names for the error and the number of tries so far, as long as anyone
/// watches, until it gives up (`null`): an answer that comes later takes the failure's
/// place. The watchers do not wait through the tries — an image that could not come
/// spun for minutes instead of saying so.
class Query<K, V> {
  Query(this._fetch, {this.keep = false, this.retryAfter});

  final Future<V> Function(K key) _fetch;

  /// Whether an answer outlives its watchers.
  final bool keep;

  final Duration? Function(Object error, int tries)? retryAfter;

  final _entries = <K, _Entry<V>>{};

  Stream<V> watch(K key) {
    late final StreamController<V> controller;
    controller = StreamController<V>(
      onListen: () {
        final entry = _entries.putIfAbsent(key, _Entry.new);
        entry.watchers.add(controller);
        final last = entry.last;
        if (last != null) controller.add(last.value);
        // Already on its way, it reaches this watcher too.
        if ((last == null && !entry.loading) || entry.stale) _load(key, entry);
      },
      onCancel: () {
        final entry = _entries[key];
        if (entry == null) return;
        entry.watchers.remove(controller);
        if (entry.watchers.isEmpty) {
          // Nobody waits for it any more.
          entry.retry?.cancel();
          entry.retry = null;
          if (!keep) _entries.remove(key);
        }
      },
    );
    return controller.stream;
  }

  /// Fetches again — for [key], or every answer when it is left out. An answer nobody
  /// watches is fetched by its next watcher.
  void refresh([K? key]) {
    final keys = key == null ? [..._entries.keys] : [key];
    for (final k in keys) {
      final entry = _entries[k];
      if (entry == null) continue;
      if (entry.watchers.isEmpty) {
        entry.stale = true;
      } else {
        _load(k, entry);
      }
    }
  }

  /// Fetches again every watched answer whose last fetch failed — an item the server
  /// did not know yet, asked for before the sync had brought it there. One whose next
  /// try is already waiting ([retryAfter]) is left to it.
  ///
  /// [rounds]: how often one answer is fetched again this way while it keeps
  /// failing, each time with its tries anew; left out, as often as asked. Called
  /// after every sync, an image that never comes would otherwise be asked for again
  /// with every sync for as long as it is shown.
  ///
  /// [spread]: how long each one waits first. A pinboard whose pictures all failed
  /// would otherwise ask for every one of them in the same moment.
  ///
  /// [skip]: the answers not to fetch again, whose failure is known to stay.
  void refreshFailed({
    int? rounds,
    Duration Function()? spread,
    bool Function(K key)? skip,
  }) {
    for (final MapEntry(:key, :value) in [..._entries.entries]) {
      if (!value.failed ||
          value.watchers.isEmpty ||
          value.retry != null ||
          (skip?.call(key) ?? false)) {
        continue;
      }
      if (rounds != null && value.rounds >= rounds) continue;
      value
        ..rounds += 1
        ..tries = 0;
      final Duration wait = spread?.call() ?? .zero;
      // One under way may have been asked for before the server had it: it is
      // fetched once more after it ([_load]).
      if (value.loading || wait <= .zero) {
        unawaited(_load(key, value));
        continue;
      }
      // Waiting like a retry: cancelled with it when nobody watches any more, and not
      // started twice.
      value.retry = Timer(wait, () {
        value.retry = null;
        if (value.watchers.isNotEmpty) unawaited(_load(key, value));
      });
    }
  }

  /// Fetches [keys] again soon, each after its own wait drawn from [spread] — a
  /// pinboard's pictures would otherwise be asked for in the same moment —, with its
  /// tries anew. One already on its way is left to it; one nobody watches is
  /// fetched by its next watcher.
  ///
  /// Waiting like a retry: [refreshFailed] in the same moment leaves it alone,
  /// instead of asking for it a second time and using up one of its rounds.
  void refreshSoon(Iterable<K> keys, {Duration Function()? spread}) {
    for (final key in keys) {
      final entry = _entries[key];
      if (entry == null || entry.loading) continue;
      if (entry.watchers.isEmpty) {
        entry.stale = true;
        continue;
      }
      entry
        ..retry?.cancel()
        ..tries = 0
        ..retry = Timer(spread?.call() ?? .zero, () {
          entry.retry = null;
          if (entry.watchers.isNotEmpty) unawaited(_load(key, entry));
        });
    }
  }

  Future<void> _load(K key, _Entry<V> entry) async {
    entry.stale = false;
    if (entry.loading) {
      entry.again = true;
      return;
    }
    entry.loading = true;
    entry.retry?.cancel();
    entry.retry = null;
    try {
      final value = await _fetch(key);
      entry.last = (value: value);
      entry.failed = false;
      entry.tries = 0;
      entry.rounds = 0;
      for (final watcher in [...entry.watchers]) {
        watcher.add(value);
      }
    } on Object catch (error, stack) {
      entry.failed = true;
      for (final watcher in [...entry.watchers]) {
        watcher.addError(error, stack);
      }
      final wait = entry.watchers.isEmpty
          ? null
          : retryAfter?.call(error, ++entry.tries);
      if (wait != null) {
        entry.retry = Timer(wait, () {
          entry.retry = null;
          if (entry.watchers.isNotEmpty) unawaited(_load(key, entry));
        });
      } else {
        entry.tries = 0;
      }
    } finally {
      entry.loading = false;
    }
    if (entry.again) {
      entry.again = false;
      await _load(key, entry);
    }
  }
}

class _Entry<V> {
  final watchers = <StreamController<V>>[];
  ({V value})? last;
  bool loading = false;
  bool again = false;
  bool stale = false;
  bool failed = false;

  /// The failed fetches in a row, and the next try waiting.
  int tries = 0;
  Timer? retry;

  /// How often [Query.refreshFailed] has started the tries again since the last
  /// answer.
  int rounds = 0;
}
