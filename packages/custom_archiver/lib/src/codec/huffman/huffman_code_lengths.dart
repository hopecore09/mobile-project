class HuffmanCodeLengths {
  static const int maxLength = 15;

  static List<int> fromFrequencies(
    List<int> frequencies, {
    int maxCodeLength = maxLength,
  }) {
    if (maxCodeLength < 1 || maxCodeLength > maxLength) {
      throw ArgumentError.value(
        maxCodeLength,
        'maxCodeLength',
        'must be in 1..$maxLength',
      );
    }
    final used = <int>[];
    for (var symbol = 0; symbol < frequencies.length; symbol++) {
      if (frequencies[symbol] < 0) {
        throw ArgumentError.value(
          frequencies[symbol],
          'frequencies[$symbol]',
          'must not be negative',
        );
      }
      if (frequencies[symbol] > 0) used.add(symbol);
    }
    if (used.length > (1 << maxCodeLength)) {
      throw ArgumentError.value(
        used.length,
        'frequencies',
        'cannot encode more than ${1 << maxCodeLength} symbols '
            'with max length $maxCodeLength',
      );
    }
    final lengths = List<int>.filled(frequencies.length, 0);
    if (used.isEmpty) return lengths;
    if (used.length == 1) {
      lengths[used.first] = 1;
      return lengths;
    }
    _assignHuffmanLengths(frequencies, used, lengths);
    _limitLengths(lengths, frequencies, maxCodeLength);
    return lengths;
  }

  static void _assignHuffmanLengths(
    List<int> frequencies,
    List<int> used,
    List<int> lengths,
  ) {
    final nodeCount = frequencies.length + used.length;
    final freq = List<int>.filled(nodeCount, 0);
    final left = List<int>.filled(nodeCount, -1);
    final right = List<int>.filled(nodeCount, -1);
    final heap = <int>[];
    for (final symbol in used) {
      freq[symbol] = frequencies[symbol];
      _heapPush(heap, freq, symbol);
    }
    var next = frequencies.length;
    while (heap.length > 1) {
      final a = _heapPop(heap, freq);
      final b = _heapPop(heap, freq);
      freq[next] = freq[a] + freq[b];
      left[next] = a;
      right[next] = b;
      _heapPush(heap, freq, next);
      next++;
    }
    _walk(heap.single, 0, left, right, lengths);
  }

  static void _walk(
    int node,
    int depth,
    List<int> left,
    List<int> right,
    List<int> lengths,
  ) {
    if (left[node] == -1) {
      lengths[node] = depth;
      return;
    }
    _walk(left[node], depth + 1, left, right, lengths);
    _walk(right[node], depth + 1, left, right, lengths);
  }

  static void _limitLengths(
    List<int> lengths,
    List<int> frequencies,
    int maxCodeLength,
  ) {
    final count = List<int>.filled(maxCodeLength + 1, 0);
    var needsLimit = false;
    for (final length in lengths) {
      if (length == 0) continue;
      if (length > maxCodeLength) {
        count[maxCodeLength]++;
        needsLimit = true;
      } else {
        count[length]++;
      }
    }
    if (!needsLimit) return;
    var kraft = 0;
    for (var length = 1; length <= maxCodeLength; length++) {
      kraft += count[length] << (maxCodeLength - length);
    }
    final full = 1 << maxCodeLength;
    while (kraft > full) {
      var length = maxCodeLength - 1;
      while (length > 0 && count[length] == 0) {
        length--;
      }
      if (length == 0) {
        throw StateError('Cannot limit Huffman lengths to $maxCodeLength');
      }
      count[length]--;
      count[length + 1] += 2;
      count[maxCodeLength]--;
      kraft--;
    }
    final symbols = [
      for (var symbol = 0; symbol < lengths.length; symbol++)
        if (lengths[symbol] > 0) symbol,
    ]..sort((a, b) {
        final byFrequency = frequencies[b].compareTo(frequencies[a]);
        return byFrequency != 0 ? byFrequency : a.compareTo(b);
      });
    var index = 0;
    for (var length = 1; length <= maxCodeLength; length++) {
      for (var i = 0; i < count[length]; i++) {
        lengths[symbols[index]] = length;
        index++;
      }
    }
  }

  static void _heapPush(List<int> heap, List<int> freq, int node) {
    heap.add(node);
    var i = heap.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (!_precedes(freq, heap[i], heap[parent])) break;
      final saved = heap[parent];
      heap[parent] = heap[i];
      heap[i] = saved;
      i = parent;
    }
  }

  static int _heapPop(List<int> heap, List<int> freq) {
    final root = heap.first;
    final last = heap.removeLast();
    if (heap.isEmpty) return root;
    heap[0] = last;
    var i = 0;
    while (true) {
      final left = i * 2 + 1;
      if (left >= heap.length) break;
      final right = left + 1;
      final child =
          right < heap.length && _precedes(freq, heap[right], heap[left])
              ? right
              : left;
      if (!_precedes(freq, heap[child], heap[i])) break;
      final saved = heap[i];
      heap[i] = heap[child];
      heap[child] = saved;
      i = child;
    }
    return root;
  }

  static bool _precedes(List<int> freq, int a, int b) {
    if (freq[a] != freq[b]) return freq[a] < freq[b];
    return a < b;
  }
}
