import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

typedef _Json = Map<String, dynamic>;

const _validVizTypes = {
  'array',
  'string',
  'number_line',
  'stack_queue',
  'hashmap',
  'grid',
  'tree',
  'graph',
  'heap',
  'dp_table',
  'intervals',
  'bits',
  'recursion_tree',
  'table',
  'timeline',
  'chart',
  'concept',
};

/// Verifies declarative explainer frames against Addendum v1.1 section 7.7 rules.
List<String> verifyExplainer(_Json doc) {
  final errors = <String>[];
  final viz = doc['viz'];
  if (viz is! String || !_validVizTypes.contains(viz)) {
    errors.add('Unknown or missing viz: $viz');
  }
  final frames = doc['frames'];
  if (frames is! List || frames.isEmpty) {
    errors.add('Frames must be a non-empty list.');
    return errors;
  }
  if (frames.length > 40) {
    errors.add('Too many frames: ${frames.length} (max 40).');
  }
  if (utf8.encode(jsonEncode(doc)).length > 30 * 1024) {
    errors.add('Explainer exceeds 30 KB limit.');
  }
  final input = doc['input'] is _Json ? doc['input'] as _Json : const <_Json>[];
  final arr = input is _Json ? input['array'] : null;
  int lastPatOps = -1;
  int lastBruteOps = -1;
  for (var i = 0; i < frames.length; i++) {
    final frame = frames[i];
    if (frame is! _Json) {
      errors.add('Frame $i is not an object.');
      continue;
    }
    final caption = frame['caption'];
    if (caption is! String || caption.trim().isEmpty) {
      errors.add('Frame $i missing caption.');
    } else if (caption.length > 140) {
      errors.add('Frame $i caption exceeds 140 chars.');
    }
    if (arr is List) {
      final hi = frame['highlight'];
      if (hi is List) {
        for (final h in hi) {
          if (h is _Json && h['idx'] is int) {
            final idx = h['idx'] as int;
            if (idx < 0 || idx >= arr.length) {
              errors.add('Frame $i index $idx out of bounds [0, ${arr.length - 1}].');
            }
          }
          if (h is _Json && h['range'] is List && (h['range'] as List).length == 2) {
            final r = h['range'] as List;
            final a = r[0], b = r[1];
            if (a is int && b is int && (a < 0 || b >= arr.length || a > b)) {
              errors.add('Frame $i range [$a, $b] out of bounds.');
            }
          }
        }
      }
    }
    final ops = frame['ops'];
    if (ops is _Json) {
      final p = ops['pattern'];
      final b = ops['brute'];
      if (p is int) {
        if (p < lastPatOps) errors.add('Frame $i pattern ops decreased.');
        lastPatOps = p;
      }
      if (b is int) {
        if (b < lastBruteOps) errors.add('Frame $i brute ops decreased.');
        lastBruteOps = b;
      }
    }
  }
  return errors;
}

/// Returns the best available animated simulation for any pattern or sub-pattern node.
_Json explainerForNode(_Json node, {_Json? parent}) {
  final id = node['id'] as String? ?? '';
  final direct = _traceGenerators[id];
  if (direct != null) return direct();

  // Pattern-level overview reuses its primary storyboard trace when available.
  final overviewId = _patternOverview[id];
  if (overviewId != null && _traceGenerators[overviewId] != null) {
    final base = Map<String, dynamic>.from(_traceGenerators[overviewId]!());
    base['id'] = id;
    base['title'] = node['short_title'] ?? node['name'] ?? base['title'];
    return base;
  }

  return _conceptRecognitionSim(node, parent: parent);
}

const _patternOverview = <String, String>{
  'ARR.SW': 'ARR.SW.1',
  'ARR.TP': 'ARR.TP.1',
  'ARR.PS': 'ARR.PS.2',
  'SRC.BS': 'SRC.BS.6',
  'ARR.MS': 'ARR.MS.1',
  'GRA.BF': 'GRA.BF.1',
  'DP.KN': 'DP.KN.1',
  'SRC.IV': 'SRC.IV.1',
  'DS.UF': 'DS.UF.1',
  'GRA.SP': 'GRA.SP.1',
  'SRC.GR': 'SRC.GR.2',
  'ARR.FS': 'ARR.FS.2',
  'DP.SQ': 'DP.SQ.1',
};

final _traceGenerators = <String, _Json Function()>{
  'ARR.TP.1': _arrTp1,
  'ARR.SW.1': _arrSw1,
  'ARR.SW.2': _arrSw2,
  'ARR.SW.3': _arrSw3,
  'ARR.SW.4': _arrSw4,
  'ARR.SW.5': _arrSw5,
  'ARR.SW.6': _arrSw6,
  'ARR.SW.7': _arrSw7,
  'ARR.SW.8': _arrSw8,
  'ARR.SW.9': _arrSw9,
  'ARR.SW.10': _arrSw10,
  'ARR.SW.T': _arrSwTrap,
  'ARR.PS.2': _arrPs2,
  'SRC.BS.1': _srcBs1,
  'SRC.BS.6': _srcBs6,
  'ARR.MS.1': _arrMs1,
  'GRA.BF.1': _graBf1,
  'DP.KN.1': _dpKn1,
  'SRC.IV.1': _srcIv1,
  'DS.UF.1': _dsUf1,
  'GRA.SP.1': _graSp1,
  'SRC.GR.2': _srcGr2,
  'ARR.FS.2': _arrFs2,
  'DP.SQ.1': _dpSq1,
};

_Json _arrTp1() => {
  'id': 'ARR.TP.1',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Opposite ends',
  'input': {'array': [1, 2, 4, 6, 8, 11], 'target': 10},
  'ops_labels': {'pattern': 'pointer checks', 'brute': 'pair checks'},
  'frames': [
    {'t': 0, 'caption': 'Start l=0, r=5: 1 + 11 = 12 > 10, so move r left.', 'pointers': {'l': 0, 'r': 5}, 'highlight': [{'idx': 0, 'style': 'active'}, {'idx': 5, 'style': 'leave'}], 'state': {'sum': 12, 'target': 10}, 'ops': {'pattern': 1, 'brute': 5}},
    {'t': 1, 'caption': 'Now l=0, r=4: 1 + 8 = 9 < 10, so move l right.', 'pointers': {'l': 0, 'r': 4}, 'highlight': [{'idx': 0, 'style': 'leave'}, {'idx': 4, 'style': 'active'}], 'state': {'sum': 9, 'target': 10}, 'ops': {'pattern': 2, 'brute': 8}},
    {'t': 2, 'caption': 'Found l=1, r=4: 2 + 8 = 10 matches target.', 'pointers': {'l': 1, 'r': 4}, 'highlight': [{'idx': 1, 'style': 'enter'}, {'idx': 4, 'style': 'enter'}], 'state': {'sum': 10, 'answer': '[1, 4]'}, 'ops': {'pattern': 3, 'brute': 8}},
  ],
  'predict': [
    {'before_frame': 1, 'question': 'Sum is 12 (> 10) on sorted array. Move?', 'choices': ['Move l right', 'Move r left'], 'answer': 1},
  ],
  'callout': {'text': 'Each move discards an entire row or column of pairs that cannot hit target.'},
  'reference_answer': '[1, 4]',
};

_Json _arrSw1() => {
  'id': 'ARR.SW.1',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Fixed size window',
  'input': {'array': [2, 1, 5, 1, 3, 2], 'k': 3},
  'ops_labels': {'pattern': 'window updates', 'brute': 'brute additions'},
  'frames': [
    {'t': 0, 'caption': 'Start: add the first 3 numbers (2+1+5 = 8).', 'highlight': [{'range': [0, 2], 'style': 'window'}], 'state': {'sum': 8, 'best': 8}, 'ops': {'pattern': 3, 'brute': 3}},
    {'t': 1, 'caption': 'Slide right: add 1, drop 2. Sum = 7.', 'highlight': [{'range': [1, 3], 'style': 'window'}, {'idx': 3, 'style': 'enter'}, {'idx': 0, 'style': 'leave'}], 'state': {'sum': 7, 'best': 8}, 'ops': {'pattern': 5, 'brute': 6}},
    {'t': 2, 'caption': 'Slide again: add 3, drop 1. Sum = 9, new best!', 'highlight': [{'range': [2, 4], 'style': 'window'}, {'idx': 4, 'style': 'enter'}, {'idx': 1, 'style': 'leave'}], 'state': {'sum': 9, 'best': 9}, 'ops': {'pattern': 7, 'brute': 9}},
    {'t': 3, 'caption': 'Last slide: add 2, drop 5. Answer is 9.', 'highlight': [{'range': [3, 5], 'style': 'window'}, {'idx': 5, 'style': 'enter'}, {'idx': 2, 'style': 'leave'}], 'state': {'sum': 6, 'best': 9}, 'ops': {'pattern': 9, 'brute': 12}},
  ],
  'predict': [
    {'before_frame': 2, 'question': 'What happens to the sum when we slide right?', 'choices': ['Recompute all 3 numbers', 'Add new, drop old'], 'answer': 1},
  ],
  'callout': {'text': 'Update only what enters and leaves instead of re-adding all K elements.'},
  'reference_answer': 9,
};

_Json _arrSw2() => {
  'id': 'ARR.SW.2',
  'source': 'trace_generator',
  'viz': 'string',
  'title': 'Variable window, longest valid',
  'input': {'text': 'abcabcbb'},
  'ops_labels': {'pattern': 'char moves', 'brute': 'substring checks'},
  'frames': [
    {'t': 0, 'caption': 'Grow to "abc": all unique, best length = 3.', 'highlight': [{'range': [0, 2], 'style': 'window'}], 'state': {'len': 3, 'best': 3}, 'ops': {'pattern': 3, 'brute': 6}},
    {'t': 1, 'caption': 'See "a" again: shrink from left until unique.', 'highlight': [{'range': [1, 3], 'style': 'window'}, {'idx': 3, 'style': 'enter'}, {'idx': 0, 'style': 'leave'}], 'state': {'len': 3, 'best': 3}, 'ops': {'pattern': 5, 'brute': 10}},
    {'t': 2, 'caption': 'Continue sliding; "b" repeats so shrink left.', 'highlight': [{'range': [2, 4], 'style': 'window'}, {'idx': 4, 'style': 'enter'}], 'state': {'len': 3, 'best': 3}, 'ops': {'pattern': 7, 'brute': 15}},
    {'t': 3, 'caption': 'End reached: longest unique window is 3.', 'highlight': [{'range': [5, 7], 'style': 'window'}], 'state': {'best': 3, 'answer': 3}, 'ops': {'pattern': 12, 'brute': 28}},
  ],
  'callout': {'text': 'Shrink with a while loop until the window rule holds again.'},
  'reference_answer': 3,
};

_Json _arrSw3() => {
  'id': 'ARR.SW.3',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Shortest window, sum >= 7',
  'input': {'array': [2, 3, 1, 2, 4, 3], 'target': 7},
  'ops_labels': {'pattern': 'pointer moves', 'brute': 'subarray checks'},
  'frames': [
    {'t': 0, 'caption': 'Expand r=3: sum 2+3+1+2 = 8 >= 7, length 4.', 'highlight': [{'range': [0, 3], 'style': 'window'}], 'state': {'sum': 8, 'best': 4}, 'ops': {'pattern': 4, 'brute': 10}},
    {'t': 1, 'caption': 'Shrink left: drop 2 -> sum 6 < 7, stop.', 'highlight': [{'range': [1, 3], 'style': 'window'}, {'idx': 0, 'style': 'leave'}], 'state': {'sum': 6, 'best': 4}, 'ops': {'pattern': 5, 'brute': 10}},
    {'t': 2, 'caption': 'Expand r=4 (+4 -> 10), shrink 3 -> sum 7, best 3.', 'highlight': [{'range': [2, 4], 'style': 'window'}, {'idx': 4, 'style': 'enter'}], 'state': {'sum': 7, 'best': 3}, 'ops': {'pattern': 7, 'brute': 15}},
    {'t': 3, 'caption': 'Expand r=5, shrink to [4, 3]: sum 7, best = 2!', 'highlight': [{'range': [4, 5], 'style': 'enter'}], 'state': {'sum': 7, 'best': 2, 'answer': 2}, 'ops': {'pattern': 10, 'brute': 21}},
  ],
  'predict': [
    {'before_frame': 1, 'question': 'Window sum is 8 (>= 7). Next step?', 'choices': ['Expand r right', 'Shrink l left and record len'], 'answer': 1},
  ],
  'callout': {'text': 'Shrink with a loop, not a single if. Negatives break this rule.'},
  'reference_answer': 2,
};

_Json _arrSw4() => {
  'id': 'ARR.SW.4',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Counting subarrays',
  'input': {'array': [10, 5, 2, 6], 'limit': 100},
  'ops_labels': {'pattern': 'window steps', 'brute': 'subarray checks'},
  'frames': [
    {'t': 0, 'caption': 'r=0: prod 10 < 100, add r-l+1 = 1 (total 1).', 'highlight': [{'range': [0, 0], 'style': 'window'}], 'state': {'prod': 10, 'total': 1}, 'ops': {'pattern': 1, 'brute': 1}},
    {'t': 1, 'caption': 'r=1: prod 50 < 100, add 2 windows (total 3).', 'highlight': [{'range': [0, 1], 'style': 'window'}], 'state': {'prod': 50, 'total': 3}, 'ops': {'pattern': 2, 'brute': 3}},
    {'t': 2, 'caption': 'r=2: prod 100 >= 100, drop 10 -> prod 10, add 2 (total 5).', 'highlight': [{'range': [1, 2], 'style': 'window'}, {'idx': 0, 'style': 'leave'}], 'state': {'prod': 10, 'total': 5}, 'ops': {'pattern': 4, 'brute': 6}},
    {'t': 3, 'caption': 'r=3: prod 60 < 100, add 3 -> total = 8.', 'highlight': [{'range': [1, 3], 'style': 'enter'}], 'state': {'prod': 60, 'total': 8}, 'ops': {'pattern': 5, 'brute': 10}},
  ],
  'callout': {'text': 'Valid windows ending at right index r always number (r - l + 1).'},
  'reference_answer': 8,
};

_Json _arrSw5() => {
  'id': 'ARR.SW.5',
  'source': 'trace_generator',
  'viz': 'string',
  'title': 'Need and have counters',
  'input': {'text': 'ADOBECODEBANC', 'need': 'ABC'},
  'ops_labels': {'pattern': 'map updates', 'brute': 'window scans'},
  'frames': [
    {'t': 0, 'caption': 'Grow to "ADOBEC": met 3 of 3 required chars (len 6).', 'highlight': [{'range': [0, 5], 'style': 'window'}], 'state': {'met': '3/3', 'best': 'ADOBEC'}, 'ops': {'pattern': 6, 'brute': 21}},
    {'t': 1, 'caption': 'Drop "A": met drops to 2/3, keep expanding right.', 'highlight': [{'range': [1, 5], 'style': 'window'}, {'idx': 0, 'style': 'leave'}], 'state': {'met': '2/3', 'best': 'ADOBEC'}, 'ops': {'pattern': 7, 'brute': 21}},
    {'t': 2, 'caption': 'Reach end at "BANC": met 3/3, shrink left to len 4!', 'highlight': [{'range': [9, 12], 'style': 'enter'}], 'state': {'met': '3/3', 'best': 'BANC'}, 'ops': {'pattern': 22, 'brute': 91}},
  ],
  'callout': {'text': 'Update the met-count only when a char hits or leaves its required count.'},
  'reference_answer': 'BANC',
};

_Json _arrSw6() => {
  'id': 'ARR.SW.6',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Monotonic deque window max',
  'input': {'array': [1, 3, -1, -3, 5, 3, 6, 7], 'k': 3},
  'ops_labels': {'pattern': 'deque ops', 'brute': 'k-window scans'},
  'frames': [
    {'t': 0, 'caption': 'Window [1,3,-1]: deque [3,-1] -> max 3.', 'highlight': [{'range': [0, 2], 'style': 'window'}], 'state': {'deque': '[3,-1]', 'out': '[3]'}, 'ops': {'pattern': 3, 'brute': 3}},
    {'t': 1, 'caption': 'Window [3,-1,-3]: deque [3,-1,-3] -> max 3.', 'highlight': [{'range': [1, 3], 'style': 'window'}], 'state': {'deque': '[3,-1,-3]', 'out': '[3,3]'}, 'ops': {'pattern': 4, 'brute': 6}},
    {'t': 2, 'caption': 'New 5 pops smaller items -> deque [5], max 5.', 'highlight': [{'range': [2, 4], 'style': 'window'}, {'idx': 4, 'style': 'enter'}], 'state': {'deque': '[5]', 'out': '[3,3,5]'}, 'ops': {'pattern': 8, 'brute': 9}},
    {'t': 3, 'caption': 'Final window [3,6,7] -> max 7. Output [3,3,5,5,6,7].', 'highlight': [{'range': [5, 7], 'style': 'enter'}], 'state': {'deque': '[7]', 'out': '[3,3,5,5,6,7]'}, 'ops': {'pattern': 14, 'brute': 18}},
  ],
  'callout': {'text': 'Store indices so expired positions pop from the front cleanly.'},
  'reference_answer': '[3,3,5,5,6,7]',
};

_Json _arrSw7() => {
  'id': 'ARR.SW.7',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Ordered window median',
  'input': {'array': [1, 3, -1, -3, 5, 3, 6, 7], 'k': 3},
  'ops_labels': {'pattern': 'ordered updates', 'brute': 'full sorts'},
  'frames': [
    {'t': 0, 'caption': 'Sorted [-1,1,3]: median is 1.', 'highlight': [{'range': [0, 2], 'style': 'window'}], 'state': {'sorted': '[-1,1,3]', 'med': 1}, 'ops': {'pattern': 3, 'brute': 6}},
    {'t': 1, 'caption': 'Sorted [-3,-1,3]: median is -1.', 'highlight': [{'range': [1, 3], 'style': 'window'}], 'state': {'sorted': '[-3,-1,3]', 'med': -1}, 'ops': {'pattern': 5, 'brute': 12}},
    {'t': 2, 'caption': 'Sorted [3,5,6]: median is 5. All: [1,-1,-1,3,5,6].', 'highlight': [{'range': [4, 6], 'style': 'enter'}], 'state': {'sorted': '[3,5,6]', 'med': 6}, 'ops': {'pattern': 13, 'brute': 36}},
  ],
  'callout': {'text': 'Maintain sorted order via two heaps or an ordered multiset.'},
  'reference_answer': '[1,-1,-1,3,5,6]',
};

_Json _arrSw8() => {
  'id': 'ARR.SW.8',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Circular window',
  'input': {'array': [1, 0, 0, 1, 0, 1, 1], 'k': 3},
  'ops_labels': {'pattern': 'mod slides', 'brute': 'wrap scans'},
  'frames': [
    {'t': 0, 'caption': 'Start [1,0,0]: 2 off lamps.', 'highlight': [{'range': [0, 2], 'style': 'window'}], 'state': {'off': 2, 'best': 2}, 'ops': {'pattern': 3, 'brute': 3}},
    {'t': 1, 'caption': 'Slide using i % N through array end.', 'highlight': [{'range': [4, 6], 'style': 'window'}], 'state': {'off': 1, 'best': 1}, 'ops': {'pattern': 11, 'brute': 15}},
    {'t': 2, 'caption': 'Wrap positions 5, 6, 0 -> [1,1,1], 0 off lamps!', 'highlight': [{'idx': 5, 'style': 'enter'}, {'idx': 6, 'style': 'enter'}, {'idx': 0, 'style': 'enter'}], 'state': {'off': 0, 'answer': 0}, 'ops': {'pattern': 13, 'brute': 18}},
  ],
  'callout': {'text': 'Index with modulo and count exactly N wrap windows.'},
  'reference_answer': 0,
};

_Json _arrSw9() => {
  'id': 'ARR.SW.9',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Multi-constraint window',
  'input': {'array': [10, 3, 2, 9, 1, 1, 1], 'max_spikes': 1, 'max_sum': 14},
  'ops_labels': {'pattern': 'pointer steps', 'brute': 'subarray checks'},
  'frames': [
    {'t': 0, 'caption': 'Start r=0 (10): spikes=1, sum=10 (valid, len 1).', 'highlight': [{'range': [0, 0], 'style': 'window'}], 'state': {'spikes': 1, 'sum': 10, 'best': 1}, 'ops': {'pattern': 1, 'brute': 1}},
    {'t': 1, 'caption': 'r=2 (2): sum=15 > 14, drop 10 -> [3,2], len 2.', 'highlight': [{'range': [1, 2], 'style': 'window'}, {'idx': 0, 'style': 'leave'}], 'state': {'spikes': 0, 'sum': 5, 'best': 2}, 'ops': {'pattern': 4, 'brute': 6}},
    {'t': 2, 'caption': 'r=6: drop 3 -> [2,9,1,1,1], sum=14, spikes=1, len 5!', 'highlight': [{'range': [2, 6], 'style': 'enter'}], 'state': {'spikes': 1, 'sum': 14, 'best': 5}, 'ops': {'pattern': 9, 'brute': 28}},
  ],
  'callout': {'text': 'Check every constraint inside the shrink loop, not just one.'},
  'reference_answer': 5,
};

_Json _arrSw10() => {
  'id': 'ARR.SW.10',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Frequency-tracking fixed window',
  'input': {'array': [1, 2, 1, 2, 3, 3], 'k': 4},
  'ops_labels': {'pattern': 'delta updates', 'brute': 'map rescans'},
  'frames': [
    {'t': 0, 'caption': 'Window [1,2,1,2]: two values appear twice -> pairs=2.', 'highlight': [{'range': [0, 3], 'style': 'window'}], 'state': {'pairs': 2, 'best': 2}, 'ops': {'pattern': 4, 'brute': 4}},
    {'t': 1, 'caption': 'Slide [2,1,2,3]: 1 drops from 2 to 1 -> pairs=1.', 'highlight': [{'range': [1, 4], 'style': 'window'}, {'idx': 0, 'style': 'leave'}, {'idx': 4, 'style': 'enter'}], 'state': {'pairs': 1, 'best': 2}, 'ops': {'pattern': 6, 'brute': 8}},
    {'t': 2, 'caption': 'Slide [1,2,3,3]: 3 hits 2, 2 drops -> pairs=1, best=2.', 'highlight': [{'range': [2, 5], 'style': 'window'}, {'idx': 5, 'style': 'enter'}], 'state': {'pairs': 1, 'best': 2}, 'ops': {'pattern': 8, 'brute': 12}},
  ],
  'callout': {'text': 'Check before/after count only for the entering and leaving item.'},
  'reference_answer': 2,
};

_Json _arrSwTrap() => {
  'id': 'ARR.SW.T',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Trap: negatives break window',
  'input': {'array': [84, -37, 32, 40, 95], 'target': 167},
  'ops_labels': {'pattern': 'deque prefix', 'brute': 'subarray checks'},
  'frames': [
    {'t': 0, 'caption': 'Naive window hits 214 at len 5; stops after dropping 84.', 'highlight': [{'range': [0, 4], 'style': 'leave'}], 'state': {'naive_len': 5, 'sum': 214}, 'ops': {'pattern': 5, 'brute': 15}},
    {'t': 1, 'caption': 'Negative -37 broke monotonicity! Shrinking misses [32,40,95].', 'highlight': [{'idx': 1, 'style': 'leave'}, {'range': [2, 4], 'style': 'enter'}], 'state': {'true_len': 3, 'sum': 167}, 'ops': {'pattern': 7, 'brute': 15}},
  ],
  'callout': {'text': 'When negatives exist, switch to prefix sums + monotonic deque.'},
  'reference_answer': 3,
};

_Json _arrPs2() => {
  'id': 'ARR.PS.2',
  'source': 'trace_generator',
  'viz': 'hashmap',
  'title': 'Prefix sums + hash map',
  'input': {'array': [3, 4, 7, 2, -3, 1, 4, 2], 'k': 7},
  'ops_labels': {'pattern': 'prefix lookups', 'brute': 'subarray checks'},
  'frames': [
    {'t': 0, 'caption': 'Seed map {0:1}. Prefix 3 -> need -4 (0).', 'highlight': [{'idx': 0, 'style': 'active'}], 'state': {'prefix': 3, 'count': 0, 'map': '{0:1, 3:1}'}, 'ops': {'pattern': 1, 'brute': 1}},
    {'t': 1, 'caption': 'Prefix 7 -> need 0 (found 1!). Count = 1.', 'highlight': [{'idx': 1, 'style': 'enter'}], 'state': {'prefix': 7, 'count': 1, 'map': '{0:1, 3:1, 7:1}'}, 'ops': {'pattern': 2, 'brute': 3}},
    {'t': 2, 'caption': 'Prefix 14 -> need 7 (found!). Count = 2.', 'highlight': [{'idx': 2, 'style': 'enter'}], 'state': {'prefix': 14, 'count': 2, 'map': '{..., 14:1}'}, 'ops': {'pattern': 3, 'brute': 6}},
    {'t': 3, 'caption': 'Negatives cancel; prefix 14 & 20 hit -> Count = 4!', 'highlight': [{'idx': 7, 'style': 'enter'}], 'state': {'prefix': 20, 'count': 4, 'map': '{..., 13:1, 14:2}'}, 'ops': {'pattern': 8, 'brute': 36}},
  ],
  'callout': {'text': 'Negatives are present, so a plain sliding window would miss answers.'},
  'reference_answer': 4,
};

_Json _srcBs1() => {
  'id': 'SRC.BS.1',
  'source': 'trace_generator',
  'viz': 'array',
  'title': 'Classic binary search',
  'input': {'array': [2, 5, 8, 12, 16, 23, 38, 56], 'target': 23},
  'ops_labels': {'pattern': 'mid checks', 'brute': 'linear checks'},
  'frames': [
    {'t': 0, 'caption': 'lo=0, hi=7, mid=3 (12 < 23) -> drop left half.', 'pointers': {'lo': 0, 'mid': 3, 'hi': 7}, 'highlight': [{'range': [0, 3], 'style': 'leave'}], 'state': {'mid_val': 12, 'target': 23}, 'ops': {'pattern': 1, 'brute': 4}},
    {'t': 1, 'caption': 'lo=4, hi=7, mid=5 (23 == 23) -> found at index 5!', 'pointers': {'lo': 4, 'mid': 5, 'hi': 7}, 'highlight': [{'idx': 5, 'style': 'enter'}], 'state': {'answer': 5}, 'ops': {'pattern': 2, 'brute': 6}},
  ],
  'callout': {'text': 'Halving drops half the remaining array on every single comparison.'},
  'reference_answer': 5,
};

_Json _srcBs6() => {
  'id': 'SRC.BS.6',
  'source': 'trace_generator',
  'viz': 'number_line',
  'title': 'Binary search on the answer',
  'input': {'piles': [3, 6, 7, 11], 'hours': 8, 'range': [1, 11]},
  'ops_labels': {'pattern': 'mid checks', 'brute': 'linear speeds'},
  'frames': [
    {'t': 0, 'caption': 'Try speed 6: hours=6 <= 8 (works). Search smaller.', 'pointers': {'lo': 1, 'mid': 6, 'hi': 11}, 'shade': {'feasible_from': 6}, 'state': {'hours': 6}, 'ops': {'pattern': 1, 'brute': 6}},
    {'t': 1, 'caption': 'Try speed 3: hours=10 > 8 (too slow). Search larger.', 'pointers': {'lo': 1, 'mid': 3, 'hi': 6}, 'state': {'hours': 10}, 'ops': {'pattern': 2, 'brute': 6}},
    {'t': 2, 'caption': 'Try speed 5: hours=8 <= 8 (works). Search smaller.', 'pointers': {'lo': 4, 'mid': 5, 'hi': 6}, 'state': {'hours': 8}, 'ops': {'pattern': 3, 'brute': 6}},
    {'t': 3, 'caption': 'Speed 4 works; range closes -> answer is 4!', 'pointers': {'lo': 4, 'mid': 4, 'hi': 4}, 'state': {'answer': 4}, 'ops': {'pattern': 4, 'brute': 6}},
  ],
  'predict': [
    {'before_frame': 1, 'question': 'Speed 6 finishes in 6h (<= 8h). Next search half?', 'choices': ['Smaller speeds (left)', 'Larger speeds (right)'], 'answer': 0},
  ],
  'callout': {'text': 'Speeds 1..3 fail and 4..11 work: monotone yes/no signals binary search.'},
  'reference_answer': 4,
};

_Json _arrMs1() => {
  'id': 'ARR.MS.1',
  'source': 'trace_generator',
  'viz': 'stack_queue',
  'title': 'Next greater element',
  'input': {'array': [73, 74, 75, 71, 69, 72, 76, 73]},
  'ops_labels': {'pattern': 'stack ops', 'brute': 'forward scans'},
  'frames': [
    {'t': 0, 'caption': '74 > 73 pops 0 (wait 1); 75 pops 1 (wait 1).', 'highlight': [{'idx': 1, 'style': 'enter'}, {'idx': 2, 'style': 'enter'}], 'state': {'stack': '[75]', 'ans': '[1,1,_,_,_,_,_,_]'}, 'ops': {'pattern': 4, 'brute': 3}},
    {'t': 1, 'caption': '71 and 69 are smaller, push both onto stack.', 'highlight': [{'idx': 3, 'style': 'active'}, {'idx': 4, 'style': 'active'}], 'state': {'stack': '[75,71,69]', 'ans': '[1,1,_,_,_,_,_,_]'}, 'ops': {'pattern': 6, 'brute': 12}},
    {'t': 2, 'caption': '72 pops 69 (1) and 71 (2). Push 72.', 'highlight': [{'idx': 5, 'style': 'enter'}], 'state': {'stack': '[75,72]', 'ans': '[1,1,_,2,1,_,_,_]'}, 'ops': {'pattern': 9, 'brute': 18}},
    {'t': 3, 'caption': '76 pops 72 (1) and 75 (4). Done: [1,1,4,2,1,1,0,0].', 'highlight': [{'idx': 6, 'style': 'enter'}], 'state': {'stack': '[76,73]', 'ans': '[1,1,4,2,1,1,0,0]'}, 'ops': {'pattern': 14, 'brute': 28}},
  ],
  'callout': {'text': 'Each index is pushed and popped once, so total work is linear.'},
  'reference_answer': '[1,1,4,2,1,1,0,0]',
};

_Json _graBf1() => {
  'id': 'GRA.BF.1',
  'source': 'trace_generator',
  'viz': 'grid',
  'title': 'BFS shortest path on grid',
  'input': {'rows': 3, 'cols': 4, 'walls': [[0, 2], [2, 1]]},
  'ops_labels': {'pattern': 'cell visits', 'brute': 'paths checked'},
  'frames': [
    {'t': 0, 'caption': 'Start at (0,0) with distance 0.', 'state': {'cells': [[0, -1, '#', -1], [-1, -1, -1, -1], [-1, '#', -1, -1]]}, 'ops': {'pattern': 1, 'brute': 1}},
    {'t': 1, 'caption': 'Ring 1: visit (0,1) and (1,0) at distance 1.', 'state': {'cells': [[0, 1, '#', -1], [1, -1, -1, -1], [-1, '#', -1, -1]]}, 'ops': {'pattern': 3, 'brute': 4}},
    {'t': 2, 'caption': 'Ring 2 & 3 expand around walls to (1,2) dist 3.', 'state': {'cells': [[0, 1, '#', -1], [1, 2, 3, -1], [2, '#', -1, -1]]}, 'ops': {'pattern': 6, 'brute': 12}},
    {'t': 3, 'caption': 'Reach (2,3) at distance 5 — shortest path!', 'state': {'cells': [[0, 1, '#', -1], [1, 2, 3, 4], [2, '#', 4, 5]]}, 'ops': {'pattern': 10, 'brute': 25}},
  ],
  'callout': {'text': 'Queue order equals distance order when every step costs 1.'},
  'reference_answer': 5,
};

_Json _dpKn1() => {
  'id': 'DP.KN.1',
  'source': 'trace_generator',
  'viz': 'dp_table',
  'title': '0/1 knapsack, 1D array',
  'input': {'weights': [1, 3, 4], 'values': [15, 20, 30], 'cap': 4},
  'ops_labels': {'pattern': 'table updates', 'brute': 'subsets'},
  'frames': [
    {'t': 0, 'caption': 'Item 1 (w=1, v=15): update cap 4 down to 1.', 'state': {'dp': [0, 15, 15, 15, 15]}, 'ops': {'pattern': 4, 'brute': 2}},
    {'t': 1, 'caption': 'Item 2 (w=3, v=20): cap 4 takes 15+20 = 35!', 'state': {'dp': [0, 15, 15, 20, 35]}, 'ops': {'pattern': 6, 'brute': 4}},
    {'t': 2, 'caption': 'Item 3 (w=4, v=30): 35 beats 30. Answer = 35.', 'state': {'dp': [0, 15, 15, 20, 35]}, 'ops': {'pattern': 7, 'brute': 8}},
  ],
  'callout': {'text': 'Iterate capacity downward so each item is used at most once.'},
  'reference_answer': 35,
};

_Json _srcIv1() => {
  'id': 'SRC.IV.1',
  'source': 'trace_generator',
  'viz': 'intervals',
  'title': 'Merge intervals',
  'input': {'intervals': [[1, 3], [8, 10], [2, 6], [15, 18]]},
  'ops_labels': {'pattern': 'merge checks', 'brute': 'pair checks'},
  'frames': [
    {'t': 0, 'caption': 'Sort by start: [1,3], [2,6], [8,10], [15,18].', 'state': {'items': ['[1,3]', '[2,6]', '[8,10]', '[15,18]']}, 'ops': {'pattern': 1, 'brute': 6}},
    {'t': 1, 'caption': '[2,6] overlaps [1,3] -> merge into [1,6].', 'state': {'items': ['[1,6]', '[8,10]', '[15,18]']}, 'ops': {'pattern': 2, 'brute': 6}},
    {'t': 2, 'caption': '[8,10] and [15,18] do not overlap. Done!', 'state': {'items': ['[1,6]', '[8,10]', '[15,18]']}, 'ops': {'pattern': 4, 'brute': 6}},
  ],
  'callout': {'text': 'Sorting by start puts every overlapping partner right next to each other.'},
  'reference_answer': '[[1,6],[8,10],[15,18]]',
};

_Json _dsUf1() => {
  'id': 'DS.UF.1',
  'source': 'trace_generator',
  'viz': 'graph',
  'title': 'Union-find',
  'input': {'nodes': [0, 1, 2, 3, 4, 5]},
  'ops_labels': {'pattern': 'union/find ops', 'brute': 'DFS checks'},
  'frames': [
    {'t': 0, 'caption': 'union(0,1): parent = [0,0,2,3,4,5].', 'state': {'parent': '[0,0,2,3,4,5]', 'comps': 5}, 'ops': {'pattern': 1, 'brute': 6}},
    {'t': 1, 'caption': 'union(2,3) & union(1,3): parent = [0,0,0,2,4,5].', 'state': {'parent': '[0,0,0,2,4,5]', 'comps': 3}, 'ops': {'pattern': 3, 'brute': 18}},
    {'t': 2, 'caption': 'find(3) compresses path -> parent = [0,0,0,0,4,5].', 'state': {'parent': '[0,0,0,0,4,5]', 'comps': 3}, 'ops': {'pattern': 4, 'brute': 24}},
  ],
  'callout': {'text': 'Path compression flattens chains so future finds stay nearly O(1).'},
  'reference_answer': 3,
};

_Json _graSp1() => {
  'id': 'GRA.SP.1',
  'source': 'trace_generator',
  'viz': 'graph',
  'title': 'Dijkstra shortest paths',
  'input': {'edges': 'A-B(4), A-C(1), C-B(2), B-D(1), C-D(5)'},
  'ops_labels': {'pattern': 'heap pops', 'brute': 'bellman relax'},
  'frames': [
    {'t': 0, 'caption': 'Pop A (0): relax B=4, C=1.', 'state': {'dist': 'A:0 B:4 C:1 D:∞', 'heap': '(1,C),(4,B)'}, 'ops': {'pattern': 1, 'brute': 5}},
    {'t': 1, 'caption': 'Pop C (1): improve B=3, set D=6.', 'state': {'dist': 'A:0 B:3 C:1 D:6', 'heap': '(3,B),(6,D)'}, 'ops': {'pattern': 2, 'brute': 10}},
    {'t': 2, 'caption': 'Pop B (3): improve D=4. Final: A0, C1, B3, D4.', 'state': {'dist': 'A:0 B:3 C:1 D:4', 'heap': '(4,D)'}, 'ops': {'pattern': 4, 'brute': 15}},
  ],
  'callout': {'text': 'Closest unsettled node is safe to lock only when edges are non-negative.'},
  'reference_answer': 'A:0,C:1,B:3,D:4',
};

_Json _srcGr2() => {
  'id': 'SRC.GR.2',
  'source': 'trace_generator',
  'viz': 'intervals',
  'title': 'Interval stabbing (hill posts)',
  'input': {'valleys': [1, 3, 5], 'intervals': [[0, 1], [2, 4], [4, 6]]},
  'ops_labels': {'pattern': 'post placements', 'brute': 'subset checks'},
  'frames': [
    {'t': 0, 'caption': 'Sort by right end; [0,1] gets rightmost valley 1.', 'state': {'items': ['[0,1]->1', '[2,4]', '[4,6]']}, 'ops': {'pattern': 1, 'brute': 2}},
    {'t': 1, 'caption': '[2,4] uncovered -> place post at valley 3.', 'state': {'items': ['[0,1]->1', '[2,4]->3', '[4,6]']}, 'ops': {'pattern': 2, 'brute': 4}},
    {'t': 2, 'caption': '[4,6] uncovered -> place post at valley 5. Total: 3.', 'state': {'items': ['[0,1]->1', '[2,4]->3', '[4,6]->5']}, 'ops': {'pattern': 3, 'brute': 8}},
  ],
  'callout': {'text': 'Always place the post as far right as allowed to cover future ranges.'},
  'reference_answer': 3,
};

_Json _arrFs2() => {
  'id': 'ARR.FS.2',
  'source': 'trace_generator',
  'viz': 'graph',
  'title': 'Fast and slow pointers',
  'input': {'list': '1->2->3->4->5->3'},
  'ops_labels': {'pattern': 'pointer steps', 'brute': 'set entries'},
  'frames': [
    {'t': 0, 'caption': 'Start both slow & fast at head 1.', 'state': {'slow': 1, 'fast': 1}, 'ops': {'pattern': 0, 'brute': 1}},
    {'t': 1, 'caption': 'Slow moves 1 step, fast moves 2 -> meet at 4!', 'state': {'slow': 4, 'fast': 4}, 'ops': {'pattern': 3, 'brute': 4}},
    {'t': 2, 'caption': 'Reset one to head 1; both move 1 -> meet at cycle start 3.', 'state': {'p1': 3, 'p2': 3}, 'ops': {'pattern': 5, 'brute': 6}},
  ],
  'callout': {'text': 'No extra hash set needed; constant memory detects the cycle start.'},
  'reference_answer': 3,
};

_Json _dpSq1() => {
  'id': 'DP.SQ.1',
  'source': 'trace_generator',
  'viz': 'dp_table',
  'title': 'LCS table',
  'input': {'a': 'ACBD', 'b': 'ABCD'},
  'ops_labels': {'pattern': 'table cells', 'brute': 'subseq checks'},
  'frames': [
    {'t': 0, 'caption': 'Row A vs ABCD -> [1, 1, 1, 1].', 'state': {'dp': [1, 1, 1, 1]}, 'ops': {'pattern': 4, 'brute': 4}},
    {'t': 1, 'caption': 'Row C vs ABCD -> match at C gives [1, 1, 2, 2].', 'state': {'dp': [1, 1, 2, 2]}, 'ops': {'pattern': 8, 'brute': 8}},
    {'t': 2, 'caption': 'Row B -> [1, 2, 2, 2]; Row D -> [1, 2, 2, 3]. Ans 3!', 'state': {'dp': [1, 2, 2, 3]}, 'ops': {'pattern': 16, 'brute': 16}},
  ],
  'callout': {'text': 'Match takes diagonal + 1; mismatch takes max(left, top).'},
  'reference_answer': 3,
};

_Json _conceptRecognitionSim(_Json node, {_Json? parent}) {
  final title = (node['short_title'] ?? node['name'] ?? 'Pattern') as String;
  final signals = ((node['signals'] as List?) ?? const [])
      .whereType<String>()
      .take(4)
      .toList();
  final clueText = signals.isEmpty
      ? 'Scan problem constraints and input shape.'
      : signals.join(' · ');
  final insight = (node['key_insight'] as String?)?.trim();
  final summary = (node['summary'] as String?)?.trim();
  final whenNot = (node['when_not_to_use'] as String?)?.trim();
  final brute = (node['brute_force'] as String?)?.trim();
  final viz = (node['viz'] as String?) ?? 'concept';

  String cap(String text) => text.length <= 140 ? text : '${text.substring(0, 137)}...';

  return {
    'id': node['id'] ?? '',
    'source': 'concept',
    'viz': _validVizTypes.contains(viz) ? viz : 'concept',
    'title': title,
    'ops_labels': {'pattern': 'recognition steps', 'brute': 'guesses'},
    'frames': [
      {
        't': 0,
        'caption': cap('Step 1 · Spot clues: $clueText'),
        'state': {'step': 'Clues', 'chips': signals.isEmpty ? [title] : signals},
        'ops': {'pattern': 1, 'brute': 3},
      },
      {
        't': 1,
        'caption': cap(brute != null && brute.isNotEmpty
            ? 'Step 2 · Naive first: $brute'
            : 'Step 2 · Write the plain brute force and spot repeated work.'),
        'state': {'step': 'Brute force', 'detail': summary ?? title},
        'ops': {'pattern': 2, 'brute': 6},
      },
      {
        't': 2,
        'caption': cap('Step 3 · Apply rule: ${insight ?? summary ?? title}'),
        'state': {'step': 'Core rule', 'detail': insight ?? summary ?? title},
        'ops': {'pattern': 3, 'brute': 12},
      },
      {
        't': 3,
        'caption': cap('Step 4 · Trap check: ${whenNot ?? "Verify edge cases and constraints."}'),
        'state': {'step': 'Trap check', 'detail': whenNot ?? 'Check constraints.'},
        'ops': {'pattern': 4, 'brute': 12},
      },
    ],
    if (signals.isNotEmpty)
      'predict': [
        {
          'before_frame': 2,
          'question': 'Which clue points to $title?',
          'choices': [signals.first, 'Unrelated random sort'],
          'answer': 0,
        },
      ],
    'callout': {'text': insight ?? summary ?? 'Follow clues -> brute force -> rule -> trap check.'},
  };
}

/// Interactive step-by-step animation player for patterns and sub-patterns.
class ExplainerPlayer extends StatefulWidget {
  const ExplainerPlayer({super.key, required this.doc});

  final _Json doc;

  @override
  State<ExplainerPlayer> createState() => _ExplainerPlayerState();
}

class _ExplainerPlayerState extends State<ExplainerPlayer> {
  int frameIdx = 0;
  bool playing = false;
  double speed = 1.0;
  Timer? _timer;
  int? _pickedChoice;
  bool _predictAnswered = false;

  List<_Json> get frames => (widget.doc['frames'] as List).cast<_Json>();
  List<_Json> get predicts =>
      ((widget.doc['predict'] as List?) ?? const []).cast<_Json>();

  _Json? _pendingPredictFor(int nextIdx) {
    if (_predictAnswered) return null;
    for (final p in predicts) {
      if (p['before_frame'] == nextIdx) return p;
    }
    return null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    if (playing) setState(() => playing = false);
  }

  void _togglePlay() {
    if (playing) {
      _stop();
      return;
    }
    if (frameIdx >= frames.length - 1) frameIdx = 0;
    setState(() => playing = true);
    final ms = (1600 / speed).round();
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (!mounted) return;
      if (frameIdx + 1 >= frames.length) {
        _stop();
        return;
      }
      if (_pendingPredictFor(frameIdx + 1) != null) {
        _stop();
        return;
      }
      setState(() => frameIdx++);
    });
  }

  void _step(int delta) {
    _stop();
    final target = (frameIdx + delta).clamp(0, frames.length - 1);
    setState(() => frameIdx = target);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final frame = frames[frameIdx];
    final isTrace = widget.doc['source'] == 'trace_generator';
    final ops = frame['ops'] as _Json?;
    final opsLabels = widget.doc['ops_labels'] as _Json?;
    final callout = (widget.doc['callout'] as _Json?)?['text'] as String?;
    final predict = frameIdx + 1 < frames.length
        ? _pendingPredictFor(frameIdx + 1)
        : null;
    final noAnim = MediaQuery.disableAnimationsOf(context);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.onSurface, width: 2),
        boxShadow: [
          BoxShadow(
            color: scheme.onSurface,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isTrace ? Icons.play_circle_outline : Icons.auto_awesome_outlined,
                  size: 18,
                  color: scheme.secondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isTrace ? 'Animated simulation' : 'Recognition simulation',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.secondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: scheme.onSurface, width: 1.5),
                  ),
                  child: Text(
                    isTrace ? 'Level A' : 'Level C',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: AnimatedSwitcher(
                duration: noAnim ? Duration.zero : const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey('${widget.doc['id']}:$frameIdx'),
                  child: _buildViz(context, widget.doc, frame),
                ),
              ),
            ),
            if (ops != null) ...[
              const SizedBox(height: 8),
              Text(
                '${opsLabels?['brute'] ?? 'Brute force'}: ${ops['brute'] ?? 0}  ·  ${opsLabels?['pattern'] ?? 'Pattern'}: ${ops['pattern'] ?? 0}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: noAnim ? Duration.zero : const Duration(milliseconds: 180),
              child: Text(
                frame['caption'] as String? ?? '',
                key: ValueKey('cap:$frameIdx'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (predict != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Predict next: ${predict['question']}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final (ci, choice)
                            in (predict['choices'] as List).indexed)
                          ChoiceChip(
                            label: Text(choice as String),
                            selected: _pickedChoice == ci,
                            onSelected: (_) {
                              setState(() {
                                _pickedChoice = ci;
                                if (ci == predict['answer']) {
                                  _predictAnswered = true;
                                  if (frameIdx + 1 < frames.length) frameIdx++;
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    if (_pickedChoice != null && _pickedChoice != predict['answer'])
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Not quite — try the other option.',
                          style: TextStyle(color: scheme.error, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  tooltip: 'Restart',
                  onPressed: () {
                    _stop();
                    setState(() {
                      frameIdx = 0;
                      _pickedChoice = null;
                      _predictAnswered = false;
                    });
                  },
                  icon: const Icon(Icons.replay, size: 20),
                ),
                IconButton(
                  tooltip: 'Step back',
                  onPressed: frameIdx > 0 ? () => _step(-1) : null,
                  icon: const Icon(Icons.skip_previous, size: 20),
                ),
                FilledButton(
                  onPressed: _togglePlay,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  ),
                  child: Icon(
                    playing ? Icons.pause : Icons.play_arrow,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Step forward',
                  onPressed: frameIdx + 1 < frames.length ? () => _step(1) : null,
                  icon: const Icon(Icons.skip_next, size: 20),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    final next = speed == 1.0 ? 2.0 : (speed == 2.0 ? 0.5 : 1.0);
                    setState(() => speed = next);
                    if (playing) {
                      _stop();
                      _togglePlay();
                    }
                  },
                  child: Text('${speed}x'),
                ),
              ],
            ),
            if (frames.length > 1)
              Slider(
                value: frameIdx.toDouble(),
                min: 0,
                max: (frames.length - 1).toDouble(),
                divisions: frames.length - 1,
                onChanged: (v) {
                  _stop();
                  setState(() => frameIdx = v.round());
                },
              ),
            if (callout != null && frameIdx == frames.length - 1) ...[
              const SizedBox(height: 6),
              Text(
                callout,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildViz(BuildContext context, _Json doc, _Json frame) {
    final scheme = Theme.of(context).colorScheme;
    final viz = doc['viz'] as String? ?? 'concept';
    final input = (doc['input'] as _Json?) ?? const {};
    final state = (frame['state'] as _Json?) ?? const {};

    // Array / String cells
    if ((viz == 'array' || viz == 'stack_queue' || viz == 'hashmap') &&
        input['array'] is List) {
      final arr = input['array'] as List;
      final hi = ((frame['highlight'] as List?) ?? const []).cast<_Json>();
      final ptrs = (frame['pointers'] as _Json?) ?? const {};
      Color cellBg(int i) {
        for (final h in hi) {
          if (h['idx'] == i) {
            if (h['style'] == 'enter') return scheme.primaryContainer;
            if (h['style'] == 'leave') return scheme.error.withValues(alpha: 0.16);
            return scheme.secondary.withValues(alpha: 0.18);
          }
          if (h['range'] is List) {
            final r = h['range'] as List;
            if (i >= (r[0] as int) && i <= (r[1] as int)) {
              return scheme.secondary.withValues(alpha: 0.12);
            }
          }
        }
        return scheme.surfaceContainerLow;
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < arr.length; i++)
                Column(
                  children: [
                    Container(
                      constraints: const BoxConstraints(minWidth: 38),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cellBg(i),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text(
                        '${arr[i]}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      [
                        '$i',
                        for (final e in ptrs.entries)
                          if (e.value == i) e.key,
                      ].join(' '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: scheme.secondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (state.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in state.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      '${e.key}: ${e.value}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    }

    // String cells
    if (viz == 'string' && input['text'] is String) {
      final text = input['text'] as String;
      final hi = ((frame['highlight'] as List?) ?? const []).cast<_Json>();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < text.length; i++)
                Builder(
                  builder: (_) {
                    var bg = scheme.surfaceContainerLow;
                    for (final h in hi) {
                      if (h['idx'] == i && h['style'] == 'leave') {
                        bg = scheme.error.withValues(alpha: 0.16);
                      } else if (h['idx'] == i && h['style'] == 'enter') {
                        bg = scheme.primaryContainer;
                      } else if (h['range'] is List) {
                        final r = h['range'] as List;
                        if (i >= (r[0] as int) && i <= (r[1] as int)) {
                          bg = scheme.secondary.withValues(alpha: 0.14);
                        }
                      }
                    }
                    return Container(
                      width: 26,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text(text[i], style: const TextStyle(fontWeight: FontWeight.w700)),
                    );
                  },
                ),
            ],
          ),
          if (state.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(state.entries.map((e) => '${e.key}: ${e.value}').join('  ·  '),
                style: Theme.of(context).textTheme.labelSmall),
          ],
        ],
      );
    }

    // Grid
    if (viz == 'grid' && state['cells'] is List) {
      final rows = state['cells'] as List;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final cell in (row as List))
                  Container(
                    width: 40,
                    height: 36,
                    margin: const EdgeInsets.all(2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cell == '#'
                          ? scheme.onSurface.withValues(alpha: 0.8)
                          : (cell == -1
                              ? scheme.surfaceContainerLow
                              : scheme.primaryContainer),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      cell == -1 ? '·' : '$cell',
                      style: TextStyle(
                        color: cell == '#' ? scheme.surface : scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    }

    // DP Table 1D
    if (viz == 'dp_table' && state['dp'] is List) {
      final dp = state['dp'] as List;
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < dp.length; i++)
            Column(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text('${dp[i]}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Text('[$i]', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
        ],
      );
    }

    // Number line
    if (viz == 'number_line' && input['range'] is List) {
      final range = input['range'] as List;
      final lo = range[0] as int;
      final hi = range[1] as int;
      final ptrs = (frame['pointers'] as _Json?) ?? const {};
      return Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (var v = lo; v <= hi; v++)
            Container(
              width: 28,
              padding: const EdgeInsets.symmetric(vertical: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ptrs['mid'] == v
                    ? scheme.primaryContainer
                    : (ptrs['lo'] != null &&
                            ptrs['hi'] != null &&
                            v >= (ptrs['lo'] as int) &&
                            v <= (ptrs['hi'] as int))
                        ? scheme.secondary.withValues(alpha: 0.14)
                        : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text('$v', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ],
      );
    }

    // Intervals
    if (viz == 'intervals' && state['items'] is List) {
      final items = state['items'] as List;
      return Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text('$item', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      );
    }

    // Default / Concept / Graph state badges
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state['step'] != null)
          Text(
            '${state['step']}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: scheme.secondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        const SizedBox(height: 6),
        if (state['chips'] is List)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final chip in state['chips'] as List)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('$chip', style: Theme.of(context).textTheme.labelSmall),
                ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final e in state.entries)
                if (e.key != 'step')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      e.key == 'detail' ? '${e.value}' : '${e.key}: ${e.value}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
            ],
          ),
      ],
    );
  }
}
