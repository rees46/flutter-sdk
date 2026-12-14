part of 'personalization_story_poll.dart';

// Interactive widgets of a slide (DEV-4962, `widgets.md`, the web's `stories-widget`):
// the card of the `widget` element, drawn by the renderer of its `widget_type`. The card
// sends the answer, holds the slide while the visitor touches it and while the answer is
// being sent, shows the error and "Answer again". The look is the poll card's.

/// Sends the answer [params] of a widget; the reply of the server or an error.
typedef StoryWidgetSend =
    Future<StoryWidgetReply> Function(StoryWidgetAnswer params);

/// Renderer of a widget type: the form to answer and the answered state, rows of the
/// card with the gap before each.
abstract class _WidgetRenderer {
  const _WidgetRenderer();

  /// The element is complete enough to draw.
  bool accepts(StoryWidgetElement element) => true;

  List<(Widget, double)> form(_PersonalizationStoryWidgetState card);

  List<(Widget, double)> answered(_PersonalizationStoryWidgetState card);
}

/// Renderers by `widget_type`. A type is added by its subtask (DEV-4878–4888); a widget
/// of an unknown type is not drawn: the SDK may be older than the feed.
abstract final class StoryWidgetRenderers {
  static const Map<String, _WidgetRenderer> _renderers =
      <String, _WidgetRenderer>{'vote': _VoteRenderer()};

  /// The widget [element] is drawn: its type is known and the element is complete.
  static bool draws(StoryWidgetElement element) => _of(element) != null;

  static _WidgetRenderer? _of(StoryWidgetElement element) {
    final renderer = _renderers[element.widgetType];
    return renderer != null && renderer.accepts(element) ? renderer : null;
  }
}

/// Card of a `widget` element: see the file comment. [onAnswer] — the server took the
/// answer [params] (`null` — it returned the previous one with `409`, nothing is new).
///
/// The answer taken is kept on the device by the shop [shopId], the device [did], the
/// campaign [storyId] and the widget, as the web keeps it ([StoryPollStore]); a feed
/// without an answer shows the kept one. The feed's answer wins.
class PersonalizationStoryWidget extends StatefulWidget {
  const PersonalizationStoryWidget({
    super.key,
    required this.element,
    required this.send,
    this.storyId = '',
    this.slideId = '',
    this.shopId = '',
    this.did = '',
    this.texts = const StoryPollTexts(),
    this.live = true,
    this.onHold,
    this.onAnswer,
    this.store,
  });

  final StoryWidgetElement element;
  final StoryWidgetSend send;

  /// Where the answer is kept: the campaign and the slide.
  final String storyId;
  final String slideId;

  /// The shop and the device (`did`) of the kept answers; no device — not kept.
  final String shopId;
  final String did;

  /// The answers on the device; `null` — [StoryPollStore.instance].
  final StoryPollStore? store;

  /// Texts of the host; `labels` of the widget win.
  final StoryPollTexts texts;
  final bool live;
  final ValueChanged<bool>? onHold;
  final void Function(StoryWidgetReply reply, StoryWidgetAnswer? params)?
  onAnswer;

  @override
  State<PersonalizationStoryWidget> createState() =>
      _PersonalizationStoryWidgetState();
}

class _PersonalizationStoryWidgetState
    extends State<PersonalizationStoryWidget> {
  late StoryWidgetState _state = _initial();

  /// Something happened to the card: the kept answer that comes late is not shown.
  bool _touched = false;

  StoryPollStore get _store => widget.store ?? StoryPollStore.instance;

  StoryPollPlace get _place => (
    shopId: widget.shopId,
    did: widget.did,
    storyId: widget.storyId,
    slideId: widget.slideId,
  );

  /// The answer taken in this process, the feed's, the one kept on the device, none.
  StoryWidgetState _initial() {
    final element = widget.element;
    final taken = storyWidgetRemembered(element);
    if (taken != null || element.answer != null) {
      return storyWidgetStateOf(element);
    }
    final saved = _store.savedWidget(element, _place);
    if (saved == null && !_store.ready && widget.did.isNotEmpty) {
      // The device storage is not open yet: the kept answer comes later, if the card
      // is not touched by then.
      unawaited(
        _store.load().then((_) {
          if (!mounted || _touched || widget.element != element) return;
          if (storyWidgetRemembered(element) != null) return;
          final kept = _store.savedWidget(element, _place);
          if (kept != null) setState(() => _state = kept);
        }),
      );
    }
    return saved ??
        StoryWidgetState(answer: element.answer, results: element.results);
  }

  /// "Answer again": the form over an answered widget.
  bool _editing = false;
  bool _sending = false;
  bool _failed = false;

  /// The option tapped while its answer is being sent.
  String? _picked;

  final Set<int> _pointers = <int>{};
  bool _held = false;

  StoryWidgetElement get element => widget.element;

  bool get sending => _sending;

  /// Texts: `labels` of the widget, the host's, the defaults of the web.
  StoryPollTexts get texts {
    String pick(String key, String host, String fallback) =>
        element.labels[key] ?? (host.isNotEmpty ? host : fallback);
    return StoryPollTexts(
      reanswer: pick(
        'reanswer',
        widget.texts.reanswer,
        StoryPollTexts.defaultReanswer,
      ),
      error: pick('error', widget.texts.error, StoryPollTexts.defaultError),
      submit: pick('submit', widget.texts.submit, StoryPollTexts.defaultSubmit),
    );
  }

  /// The answer shown: the one being sent, else the one kept.
  Set<String> get selected => _picked != null
      ? <String>{_picked!}
      : <String>{...?_state.answer?.optionIds};

  StoryWidgetResults? get results => _state.results;

  @override
  void didUpdateWidget(PersonalizationStoryWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.element != widget.element) {
      _touched = false;
      _state = _initial();
      _editing = false;
    }
  }

  @override
  void dispose() {
    _pointers.forEach(StoryPollPointers.release);
    if (_held) widget.onHold?.call(false);
    super.dispose();
  }

  void _sync() {
    final hold = widget.live && (_pointers.isNotEmpty || _sending);
    if (hold == _held) return;
    _held = hold;
    widget.onHold?.call(hold);
  }

  void _down(PointerDownEvent event) {
    _touched = true;
    StoryPollPointers.claim(event.pointer);
    _pointers.add(event.pointer);
    _sync();
  }

  void _up(PointerEvent event) {
    StoryPollPointers.release(event.pointer);
    _pointers.remove(event.pointer);
    _sync();
  }

  /// Send the answer [params]; the tapped option [option] is lit meanwhile.
  Future<void> answer(StoryWidgetAnswer params, {String? option}) async {
    if (_sending || !widget.live) return;
    setState(() {
      _sending = true;
      _failed = false;
      _picked = option;
    });
    _sync();
    StoryWidgetReply reply;
    try {
      reply = await widget.send(params);
    } catch (error) {
      debugPrint('PersonalizationStoryWidget: ${element.uniqid} — $error');
      if (!mounted) return;
      setState(() {
        _sending = false;
        _failed = true;
        _picked = null;
      });
      _sync();
      return;
    }
    final answer = reply.answer != null && reply.answer!.isNotEmpty
        ? reply.answer!
        : params;
    final state = StoryWidgetState(answer: answer, results: reply.results);
    // The slide is built again from the same feed when it is shown again; a new feed
    // without the answer takes it from the device.
    storyWidgetRemember(element, state);
    _store.writeWidget(element, _place, state);
    if (mounted) {
      setState(() {
        _state = state;
        _sending = false;
        _editing = false;
        _picked = null;
      });
      _sync();
    }
    widget.onAnswer?.call(reply, reply.previous ? null : params);
  }

  void _reanswer() => setState(() {
    _editing = true;
    _failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final renderer = StoryWidgetRenderers._of(element);
    if (renderer == null) return const SizedBox.shrink();
    final answered = _state.answered && !_editing;
    final texts = this.texts;
    final rows = <(Widget, double)>[
      if (element.question.isNotEmpty)
        (
          Text(
            element.question,
            style: _style(
              theme,
              _Poll.question,
              height: _Poll.questionLine / _Poll.question.fontSize!,
            ),
          ),
          0,
        ),
      ...(answered ? renderer.answered(this) : renderer.form(this)),
      if (answered && element.allowReanswer)
        (
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Tap(
              onTap: widget.live ? _reanswer : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: _Poll.linkPadding,
                ),
                child: Text(
                  texts.reanswer,
                  style: _style(theme, _Poll.smallStrong).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: theme.colors.textDarkPrimary,
                  ),
                ),
              ),
            ),
          ),
          _Poll.noteGap,
        ),
      if (_failed)
        (
          Semantics(
            liveRegion: true,
            child: Text(
              texts.error,
              style: _style(theme, _Poll.note, color: _Poll.error),
            ),
          ),
          _Poll.noteGap,
        ),
    ];
    return KeyedSubtree(
      key: ValueKey<String>('story-widget-${element.uniqid}'),
      child: _pollShell(
        rows: rows,
        sending: _sending,
        onDown: _down,
        onUp: _up,
      ),
    );
  }
}

/// Vote (DEV-4882): a question and two or more options, one is chosen by a tap; after
/// the answer the chosen option is lit and, with `show_results`, the shares are shown.
class _VoteRenderer extends _WidgetRenderer {
  const _VoteRenderer();

  @override
  bool accepts(StoryWidgetElement element) => element.options.length >= 2;

  Widget _list(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final (index, child) in children.indexed) ...<Widget>[
        if (index > 0) const SizedBox(height: _Poll.rowsGap),
        child,
      ],
    ],
  );

  @override
  List<(Widget, double)> form(_PersonalizationStoryWidgetState card) {
    final theme = PersonalizationTheme.of(card.context);
    final selected = card.selected;
    return <(Widget, double)>[
      (
        _list(<Widget>[
          for (final (index, option) in card.element.options.indexed)
            _OptionRow(
              key: ValueKey<String>('story-widget-option-${option.id}'),
              theme: theme,
              letter: _letter(index),
              label: option.label,
              selected: selected.contains(option.id),
              onTap: card.sending
                  ? null
                  : () => card.answer(
                      StoryWidgetAnswer(optionIds: <String>[option.id]),
                      option: option.id,
                    ),
            ),
        ]),
        _Poll.gap,
      ),
    ];
  }

  @override
  List<(Widget, double)> answered(_PersonalizationStoryWidgetState card) {
    final theme = PersonalizationTheme.of(card.context);
    final selected = card.selected;
    final results = card.element.showResults ? card.results : null;
    return <(Widget, double)>[
      (
        _list(<Widget>[
          for (final (index, option) in card.element.options.indexed)
            _OptionRow(
              key: ValueKey<String>('story-widget-option-${option.id}'),
              theme: theme,
              letter: _letter(index),
              label: option.label,
              selected: selected.contains(option.id),
              answered: true,
              percent: results?.percentOf(option.id),
            ),
        ]),
        _Poll.gap,
      ),
    ];
  }
}
