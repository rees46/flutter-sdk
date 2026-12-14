part of 'stories_response.dart';

// Interactive widgets of a slide (`docs/architecture/stories/widgets.md`, the web's
// `stories-widget`): the `widget` element of the free layout, the previous answer and the
// shares from the feed, the answer of the server. The first type is `vote`.

/// An option of a widget: a stable string id, a label and the slide of the campaign the
/// player opens after the answer instead of the next one ([gotoSlideId]).
class StoryWidgetOption {
  const StoryWidgetOption({
    required this.id,
    this.label = '',
    this.gotoSlideId,
  });

  final String id;
  final String label;

  /// Id of the slide to open after the answer; `null` — the next one.
  final String? gotoSlideId;

  static StoryWidgetOption? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    if (id is! String || id.isEmpty) return null;
    return StoryWidgetOption(
      id: id,
      label: _text(value['label']),
      gotoSlideId: _slideIdOf(value['goto_slide_id']),
    );
  }
}

/// The answer of the visitor as the server keeps it: chosen [optionIds], a [value], a
/// [text], the [score] the server counted.
class StoryWidgetAnswer {
  const StoryWidgetAnswer({
    this.optionIds = const <String>[],
    this.value,
    this.text,
    this.score,
  });

  final List<String> optionIds;
  final num? value;
  final String? text;
  final num? score;

  /// Something is answered: options, a text or a value.
  bool get isNotEmpty =>
      optionIds.isNotEmpty || (text ?? '').isNotEmpty || value != null;

  /// The answer as the feed sends it (`option_ids`, `value`, `text`, `score`).
  Map<String, Object> toJson() => <String, Object>{
    if (optionIds.isNotEmpty) 'option_ids': optionIds,
    'value': ?value,
    'text': ?text,
    'score': ?score,
  };

  /// The answer of [value]; not a map — `null`.
  static StoryWidgetAnswer? tryParse(Object? value) {
    if (value is! Map) return null;
    final ids = value['option_ids'];
    return StoryWidgetAnswer(
      optionIds: ids is List
          ? <String>[
              for (final id in ids)
                if (id != null) '$id',
            ]
          : const <String>[],
      value: _finite(value['value']),
      text: value['text'] is String ? value['text'] as String : null,
      score: _finite(value['score']),
    );
  }
}

/// Shares of the options among all answers (`results`).
class StoryWidgetResults {
  const StoryWidgetResults({
    this.total = 0,
    this.options = const <({String id, int count, double percent})>[],
  });

  final int total;
  final List<({String id, int count, double percent})> options;

  /// The share of the option [id] in whole percent, 0…100; not in the results — 0.
  int percentOf(String id) {
    for (final option in options) {
      if (option.id != id) continue;
      final percent = option.percent;
      return percent.isNaN ? 0 : percent.clamp(0, 100).round();
    }
    return 0;
  }

  /// The shares as the feed sends them; a percent that is not a number — 0.
  Map<String, Object> toJson() => <String, Object>{
    'total': total,
    'options': <Map<String, Object>>[
      for (final option in options)
        <String, Object>{
          'id': option.id,
          'count': option.count,
          'percent': option.percent.isFinite ? option.percent : 0,
        },
    ],
  };

  static StoryWidgetResults? tryParse(Object? value) {
    if (value is! Map) return null;
    final options = value['options'];
    return StoryWidgetResults(
      total: toIntOrNull(value['total']) ?? 0,
      options: <({String id, int count, double percent})>[
        if (options is List)
          for (final option in options)
            if (option is Map && option['id'] != null)
              (
                id: '${option['id']}',
                count: toIntOrNull(option['count']) ?? 0,
                percent: toDoubleOrNull(option['percent']) ?? 0,
              ),
      ],
    );
  }
}

/// `widget`: an interactive widget of a free layout slide (API v3), drawn by the renderer
/// of its [widgetType] (`vote` first); an unknown type is not drawn. Its height follows
/// the content: the frame has no `h`.
class StoryWidgetElement extends StoryElement {
  const StoryWidgetElement({
    required this.widgetType,
    required this.uniqid,
    this.question = '',
    this.allowReanswer = false,
    this.showResults = false,
    this.options = const <StoryWidgetOption>[],
    this.range = const <String, Object?>{},
    this.labels = const <String, String>{},
    this.settings = const <String, Object?>{},
    this.answer,
    this.results,
    this.animation,
  });

  /// The type: `vote`, … (`widget_type`).
  final String widgetType;

  /// Id of the widget (`uniqid`): the answers lie by it.
  final String uniqid;
  final String question;
  final bool allowReanswer;
  final bool showResults;
  final List<StoryWidgetOption> options;

  /// Fields of the future types, as the feed sends them.
  final Map<String, Object?> range;
  final Map<String, String> labels;
  final Map<String, Object?> settings;

  /// The previous answer of the visitor from the feed; `null` — none.
  final StoryWidgetAnswer? answer;

  /// Shares of the options from the feed: when [showResults] and the visitor answered.
  final StoryWidgetResults? results;

  /// How the widget appears on its slide; `null` — at once.
  final StoryElementAnimation? animation;

  /// The element of [json]; without `widget_type` or `uniqid` — `null`.
  static StoryWidgetElement? tryParse(Map<String, dynamic> json) {
    final type = json['widget_type'];
    final uniqid = json['uniqid'];
    if (type is! String || type.isEmpty) return null;
    if (uniqid is! String || uniqid.isEmpty) return null;
    final options = json['options'];
    final labels = json['labels'];
    return StoryWidgetElement(
      widgetType: type,
      uniqid: uniqid,
      question: _text(json['question']),
      allowReanswer: json['allow_reanswer'] == true,
      showResults: json['show_results'] == true,
      options: <StoryWidgetOption>[
        if (options is List)
          for (final option in options) ?StoryWidgetOption.tryParse(option),
      ],
      range: _objectMap(json['range']),
      labels: <String, String>{
        if (labels is Map)
          for (final entry in labels.entries)
            if (entry.value is String && (entry.value as String).isNotEmpty)
              '${entry.key}': entry.value as String,
      },
      settings: _objectMap(json['settings']),
      answer: StoryWidgetAnswer.tryParse(json['answer']),
      results: StoryWidgetResults.tryParse(json['results']),
      animation: StoryElementAnimation.fromJson(json),
    );
  }
}

/// What the server said to an answer (`payload` of `widget_answers`).
class StoryWidgetReply {
  const StoryWidgetReply({
    this.answer,
    this.score,
    this.widgetScore,
    this.results,
    this.gotoSlideId,
    this.previous = false,
  });

  final StoryWidgetAnswer? answer;

  /// Score of this answer.
  final num? score;

  /// Score of the visitor for the campaign (`widget_score`).
  final num? widgetScore;
  final StoryWidgetResults? results;

  /// Slide to open after the answer; `null` — as the option says.
  final String? gotoSlideId;

  /// The server keeps the previous answer and does not take a new one (`409`): the card
  /// shows it, no event goes out.
  final bool previous;

  static StoryWidgetReply fromPayload(
    Map<String, dynamic> payload, {
    bool previous = false,
  }) => StoryWidgetReply(
    answer: StoryWidgetAnswer.tryParse(payload['answer']),
    score: _finite(payload['score']),
    widgetScore: _finite(payload['widget_score']),
    results: StoryWidgetResults.tryParse(payload['results']),
    gotoSlideId: _slideIdOf(payload['goto_slide_id']),
    previous: previous,
  );
}

/// The answer of a widget shown on the slide: the one the server took in this process
/// (kept with the element until the feed is loaded again), the feed's, the one kept on
/// the device.
class StoryWidgetState {
  const StoryWidgetState({this.answer, this.results});

  final StoryWidgetAnswer? answer;
  final StoryWidgetResults? results;

  bool get answered => answer?.isNotEmpty ?? false;
}

// Answers taken in this process, by the element of the feed.
final Expando<StoryWidgetState> _widgetStates = Expando<StoryWidgetState>(
  'StoryWidgetElement.state',
);

/// Slide to open after the answer [reply] of [element]: the server's `goto_slide_id`,
/// without it — the transition of the first chosen option ([sent], if the reply has no
/// answer) that has one; none — `null`.
String? storyWidgetGotoOf(
  StoryWidgetElement element,
  StoryWidgetReply reply, [
  StoryWidgetAnswer? sent,
]) {
  final own = reply.gotoSlideId;
  if (own != null) return own;
  final answer = reply.answer != null && reply.answer!.isNotEmpty
      ? reply.answer
      : sent;
  final chosen = <String>{...?answer?.optionIds};
  for (final option in element.options) {
    if (chosen.contains(option.id) && option.gotoSlideId != null) {
      return option.gotoSlideId;
    }
  }
  return null;
}

/// The state of [element]: the answer taken in this process, else the feed's.
StoryWidgetState storyWidgetStateOf(StoryWidgetElement element) =>
    storyWidgetRemembered(element) ??
    StoryWidgetState(answer: element.answer, results: element.results);

/// The answer of [element] taken in this process; none — `null`.
StoryWidgetState? storyWidgetRemembered(StoryWidgetElement element) =>
    _widgetStates[element];

/// The saved answer [state] fits [element], as the web's `knownAnswer`: the options may
/// have changed since, and an answer with options none of which is in the widget is
/// dropped (`null`) — the form is shown again.
StoryWidgetState? storyWidgetKnownAnswer(
  StoryWidgetState? state,
  StoryWidgetElement element,
) {
  final ids = state?.answer?.optionIds ?? const <String>[];
  if (state == null || ids.isEmpty) return state;
  final known = <String>{for (final option in element.options) option.id};
  return ids.any(known.contains) ? state : null;
}

/// Keep the answer [state] of [element] until the feed is loaded again.
void storyWidgetRemember(StoryWidgetElement element, StoryWidgetState state) =>
    _widgetStates[element] = state;

// Local `widget_score` of a campaign after an answer.
final Expando<num> _widgetScores = Expando<num>('Story.widgetScore');

/// Set [score] of the visitor for [story] after an accepted answer.
void storyWidgetScoreRemember(Story story, num score) =>
    _widgetScores[story] = score;

// Id of a slide (a number in the feed) as the model keeps it; not positive — `null`.
String? _slideIdOf(Object? value) {
  if (value is num && value.isFinite && value > 0) {
    return value == value.roundToDouble() ? '${value.toInt()}' : null;
  }
  if (value is String && RegExp(r'^\d+$').hasMatch(value.trim())) {
    return value.trim() == '0' ? null : value.trim();
  }
  return null;
}

num? _finite(Object? value) => value is num && value.isFinite ? value : null;

Map<String, Object?> _objectMap(Object? value) => value is Map
    ? Map<String, Object?>.unmodifiable(<String, Object?>{
        for (final entry in value.entries) '${entry.key}': entry.value,
      })
    : const <String, Object?>{};
